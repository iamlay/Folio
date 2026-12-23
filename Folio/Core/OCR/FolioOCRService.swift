import Foundation
import UIKit
import Vision
import VisionKit

enum FolioOCRError: LocalizedError {
    case invalidImage
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "无法读取所选图片，请换一张清晰截图重试。"
        case .noTextFound:
            return "未在图片中识别到文字，请尝试更清晰或亮度更高的截图。"
        }
    }
}

enum FolioOCRService {
    /// Completely offline on-device OCR.
    /// Uses Apple's VisionKit ImageAnalyzer (the exact Live Text engine) first on supported devices,
    /// with a tiled VNRecognizeTextRequest fallback for simulators or unsupported hardware.
    static func recognizeText(from imageData: Data) async throws -> String {
        guard let image = UIImage(data: imageData) else {
            throw FolioOCRError.invalidImage
        }

        // 1. Primary: Apple VisionKit ImageAnalyzer (Live Text engine) + Barcode extraction
        let detectedBarcodeLine: String? = {
            guard let cgImage = image.cgImage else { return nil }
            let orientation = cgImageOrientation(for: image.imageOrientation)
            let codes = detectTicketBarcodes(on: cgImage, orientation: orientation)
            guard let first = codes.first else { return nil }
            return "取票条码: \(first)"
        }()

        if let liveText = await recognizeWithLiveText(image: image), !liveText.isEmpty {
            if let barcodeLine = detectedBarcodeLine,
               !liveText.contains(barcodeLine.replacingOccurrences(of: "取票条码: ", with: "")) {
                return "\(liveText)\n\(barcodeLine)"
            }
            return liveText
        }

        // 2. Fallback: Tiled VNRecognizeTextRequest (prevents tall screenshots from losing top/small text)
        guard let cgImage = image.cgImage else {
            throw FolioOCRError.invalidImage
        }
        let orientation = cgImageOrientation(for: image.imageOrientation)

        let recognized = try await Task.detached(priority: .userInitiated) {
            try performTiledRecognition(on: cgImage, orientation: orientation)
        }.value

        if let barcodeLine = detectedBarcodeLine,
           !recognized.contains(barcodeLine.replacingOccurrences(of: "取票条码: ", with: "")) {
            return "\(recognized)\n\(barcodeLine)"
        }
        return recognized
    }

    @MainActor
    private static func recognizeWithLiveText(image: UIImage) async -> String? {
        guard ImageAnalyzer.isSupported else { return nil }
        let analyzer = ImageAnalyzer()
        let configuration = ImageAnalyzer.Configuration([.text])
        do {
            let analysis = try await analyzer.analyze(image, configuration: configuration)
            let transcript = analysis.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            return transcript.isEmpty ? nil : transcript
        } catch {
            return nil
        }
    }

    private static func performTiledRecognition(
        on cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> String {
        let width = cgImage.width
        let height = cgImage.height

        // For tall screenshots (e.g., iPhone 12306 order detail), split into overlapping top & bottom tiles
        // so Vision doesn't downscale away header lines like 订单号 / 07:43 / V4336 / 阳谷 / 聊城.
        if Double(height) > Double(width) * 1.45 && orientation == .up {
            let topHeight = Int(Double(height) * 0.56)
            let bottomStart = Int(Double(height) * 0.44)
            let bottomHeight = height - bottomStart

            var combinedLines: [String] = []
            if let topTile = cgImage.cropping(to: CGRect(x: 0, y: 0, width: width, height: topHeight)) {
                combinedLines.append(contentsOf: (try? recognizeSingleTile(on: topTile, orientation: .up)) ?? [])
            }
            if let bottomTile = cgImage.cropping(to: CGRect(x: 0, y: bottomStart, width: width, height: bottomHeight)) {
                let bottomLines = (try? recognizeSingleTile(on: bottomTile, orientation: .up)) ?? []
                // Deduplicate ONLY the seam overlap between the tail of topTile and the head of bottomTile
                // so repeated lines across different order cards (e.g. same cinema name) are preserved.
                let dedupedTail = mergeTileOverlap(topLines: combinedLines, bottomLines: bottomLines)
                combinedLines = dedupedTail
            }

            let joined = combinedLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                return joined
            }
        }

        let lines = try recognizeSingleTile(on: cgImage, orientation: orientation)
        let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !joined.isEmpty else {
            throw FolioOCRError.noTextFound
        }
        return joined
    }

    private static func recognizeSingleTile(
        on cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> [String] {
        var observations: [VNRecognizedTextObservation] = []

        let request = VNRecognizeTextRequest { request, _ in
            observations = (request.results as? [VNRecognizedTextObservation]) ?? []
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
        request.minimumTextHeight = 0.005

        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: orientation,
            options: [:]
        )
        try handler.perform([request])

        let tokens = observations.compactMap { obs -> (box: CGRect, text: String)? in
            guard let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return nil
            }
            return (obs.boundingBox, text)
        }
        .sorted { $0.box.midY > $1.box.midY }

        var rows: [[(box: CGRect, text: String)]] = []
        for item in tokens {
            if let lastIndex = rows.indices.last,
               let ref = rows[lastIndex].first {
                let adaptiveThreshold = max(0.006, min(0.018, min(item.box.height, ref.box.height) * 0.55))
                if abs(item.box.midY - ref.box.midY) <= adaptiveThreshold {
                    rows[lastIndex].append(item)
                    continue
                }
            }
            rows.append([item])
        }

        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }
                .map(\.text)
                .joined(separator: " ")
        }
    }

    /// Merges two overlapping vertical OCR tiles by matching only the seam overlap
    /// near the bottom of `topLines` and the top of `bottomLines`, preserving repeated
    /// headers (such as the same cinema name appearing on multiple order cards).
    private static func mergeTileOverlap(topLines: [String], bottomLines: [String]) -> [String] {
        guard !topLines.isEmpty, !bottomLines.isEmpty else {
            return topLines + bottomLines
        }

        // Look for the longest suffix/prefix match within the ~12% overlap zone (at most 8 lines)
        let maxOverlap = min(8, min(topLines.count, bottomLines.count))
        for k in stride(from: maxOverlap, through: 1, by: -1) {
            let topSuffix = Array(topLines.suffix(k))
            let bottomPrefix = Array(bottomLines.prefix(k))
            if topSuffix == bottomPrefix {
                return topLines + Array(bottomLines.dropFirst(k))
            }
        }

        // Fuzzy seam fallback: drop leading lines of bottomTile that appear in the last 4 lines of topTile
        let tailWindow = Set(topLines.suffix(4))
        var dropCount = 0
        for line in bottomLines.prefix(4) {
            if tailWindow.contains(line) {
                dropCount += 1
            } else {
                break
            }
        }
        return topLines + Array(bottomLines.dropFirst(dropCount))
    }

    private static func detectTicketBarcodes(
        on cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) -> [String] {
        let request = VNDetectBarcodesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        let results = request.results ?? []
        return results.compactMap { obs in
            guard let payload = obs.payloadStringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  payload.count >= 6,
                  payload.count <= 32,
                  !payload.lowercased().hasPrefix("http") else {
                return nil
            }
            return payload
        }
    }

    private static func cgImageOrientation(for uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
