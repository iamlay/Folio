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
            var enriched = liveText
            if let cgImage = image.cgImage {
                let orientation = cgImageOrientation(for: image.imageOrientation)
                let supplemental = await Task.detached(priority: .userInitiated) {
                    recoverPaperTicketSupplementalLines(
                        from: cgImage,
                        orientation: orientation,
                        primaryText: liveText
                    )
                }.value
                if !supplemental.isEmpty {
                    enriched += "\n" + supplemental.joined(separator: "\n")
                }
            }
            if let barcodeLine = detectedBarcodeLine,
               !enriched.contains(barcodeLine.replacingOccurrences(of: "取票条码: ", with: "")) {
                return "\(enriched)\n\(barcodeLine)"
            }
            return enriched
        }

        // 2. Fallback: Tiled VNRecognizeTextRequest (prevents tall screenshots from losing top/small text)
        guard let cgImage = image.cgImage else {
            throw FolioOCRError.invalidImage
        }
        let orientation = cgImageOrientation(for: image.imageOrientation)

        let baseRecognized = try await Task.detached(priority: .userInitiated) {
            try performTiledRecognition(on: cgImage, orientation: orientation)
        }.value

        var recognized = baseRecognized
        let supplemental = await Task.detached(priority: .userInitiated) {
            recoverPaperTicketSupplementalLines(
                from: cgImage,
                orientation: orientation,
                primaryText: baseRecognized
            )
        }.value
        if !supplemental.isEmpty {
            recognized += "\n" + supplemental.joined(separator: "\n")
        }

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

    // MARK: - Physical Paper Ticket Red-Ink Suppression Recovery

    /// Physical Chinese cinema tickets often use pre-printed red/pink grid lines and labels
    /// that physically overlap black thermal/dot-matrix ink (especially dates like `2018-03-04`
    /// sitting on horizontal borders or `售票时间:` labels). When primary OCR misses or garbles
    /// the showtime date on a red-template paper ticket, this supplemental pass suppresses
    /// red-dominant ink to recover clean black-ink dates/times and key ticket fields.
    private static func recoverPaperTicketSupplementalLines(
        from cgImage: CGImage,
        orientation: CGImagePropertyOrientation,
        primaryText: String
    ) -> [String] {
        guard shouldAttemptPaperTicketRecovery(primaryText: primaryText) else {
            return []
        }
        guard let cleanedCG = makeRedInkSuppressedImage(from: cgImage) else {
            return []
        }

        var observations: [VNRecognizedTextObservation] = []
        let request = VNRecognizeTextRequest { req, _ in
            observations = (req.results as? [VNRecognizedTextObservation]) ?? []
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
        request.minimumTextHeight = 0.005

        let handler = VNImageRequestHandler(cgImage: cleanedCG, orientation: orientation, options: [:])
        guard (try? handler.perform([request])) != nil else {
            return []
        }

        let rawTokens: [(box: CGRect, text: String)] = observations.compactMap { obs in
            guard let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return nil
            }
            return (obs.boundingBox, text)
        }
        let tokens = filterEdgeSlivers(from: rawTokens)
        guard !tokens.isEmpty else { return [] }

        var hints: [String] = []
        let normalizedPrimary = primaryText
            .replacingOccurrences(of: "：", with: ":")
            .replacingOccurrences(of: "　", with: " ")

        // 1. Recover clean (YYYY-MM-DD, HH:MM) showtime pair via spatial cell matching
        if let recovered = extractBestShowtimeHint(from: tokens) {
            if !normalizedPrimary.contains(recovered.value) {
                hints.append("\(recovered.label): \(recovered.value)")
            }
        }

        // 2. Recover occluded seat / hall / long numeric ticket code only if missing in primary OCR
        let joinedCleaned = tokens.map(\.text).joined(separator: "\n")
        if firstMatch(in: normalizedPrimary, pattern: #"\d{1,2}\s*排\s*\d{1,2}\s*[座号]"#) == nil,
           let seat = firstMatch(in: joinedCleaned, pattern: #"\d{1,2}\s*排\s*\d{1,2}\s*[座号]"#) {
            hints.append("座号: \(seat)")
        }
        if firstMatch(in: normalizedPrimary, pattern: #"(?:\d{1,2}|[一二三四五六七八九十两]{1,3})\s*号?[^\s\n]{0,8}厅"#) == nil,
           let hall = firstMatch(in: joinedCleaned, pattern: #"(?:\d{1,2}|[一二三四五六七八九十两]{1,3})\s*号?[^\s\n]{0,8}厅"#) {
            hints.append("影厅: \(hall)")
        }
        if firstMatch(in: normalizedPrimary, pattern: #"(?:票号|取票码|取票条码|序列号)[ \t]*[:：]?[ \t]*[A-Z0-9]{6,24}"#) == nil,
           let code = firstMatch(in: joinedCleaned, pattern: #"(?m)^(\d{12,20})$"#, group: 1) {
            hints.append("票号: \(code)")
        }

        return hints
    }

    private static func shouldAttemptPaperTicketRecovery(primaryText: String) -> Bool {
        let normalized = primaryText
            .replacingOccurrences(of: "：", with: ":")
            .replacingOccurrences(of: "　", with: " ")

        let digitalOnlyMarkers = [
            "票根纪念册", "评价影片", "电子纪念票", "实付款", "已放映", "待放映",
            "订单详情", "经停站", "历时", "发车时间"
        ]
        if digitalOnlyMarkers.contains(where: { normalized.contains($0) }) {
            return false
        }

        let paperTicketCues = [
            "片名", "座号", "票类", "售票时间", "售票时", "出票时间",
            "工号", "KIOSK", "对号入座", "影票联", "副券", "手续费", "服务费", "票号"
        ]
        let hasPaperCue = paperTicketCues.contains { normalized.localizedCaseInsensitiveContains($0) }

        let hasMovieCue = normalized.contains("影城")
            || normalized.contains("影院")
            || normalized.contains("电影院")
            || normalized.contains("影厅")
            || firstMatch(in: normalized, pattern: #"\d{1,2}\s*排\s*\d{1,2}\s*[座号]"#) != nil
            || firstMatch(in: normalized, pattern: #"(?:\d{1,2}|[一二三四五六七八九十两]{1,3})\s*号?[^\n]{0,8}厅"#) != nil

        guard hasPaperCue || hasMovieCue else {
            return false
        }

        let nonSaleText = normalized
            .components(separatedBy: .newlines)
            .filter { line in
                !line.contains("售票") && !line.contains("出票") && !line.contains("打印时间") && !line.contains("下单时间")
            }
            .joined(separator: "\n")

        let hasCleanFullDateTime = firstMatch(
            in: nonSaleText,
            pattern: #"20\d{2}[年\-/\.]\d{1,2}[月\-/\.]\d{1,2}日?\s*\d{1,2}:\d{2}"#
        ) != nil
        let hasCleanYMD = firstMatch(
            in: nonSaleText,
            pattern: #"20\d{2}[年\-/\.]\d{1,2}[月\-/\.]\d{1,2}"#
        ) != nil
        let hasGarbledDate = firstMatch(
            in: normalized,
            pattern: #"(?<!\d)(?!20\d{2})\d{1,3}[-/\.]\d{2}[-/\.]\d{2}(?!\d)"#
        ) != nil

        return !hasCleanFullDateTime || !hasCleanYMD || hasGarbledDate
    }

    private static func makeRedInkSuppressedImage(from cgImage: CGImage) -> CGImage? {
        let origW = cgImage.width
        let origH = cgImage.height
        guard origW > 0, origH > 0 else { return nil }

        let maxDim: CGFloat = 1800
        let scale = min(1.0, maxDim / CGFloat(max(origW, origH)))
        let w = max(1, Int(round(CGFloat(origW) * scale)))
        let h = max(1, Int(round(CGFloat(origH) * scale)))

        let bytesPerRow = w * 4
        var raw = [UInt8](repeating: 0, count: h * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &raw,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

        var redCount = 0
        for i in stride(from: 0, to: raw.count, by: 4) {
            let r = Int(raw[i])
            let g = Int(raw[i + 1])
            let b = Int(raw[i + 2])
            let redExcess = r - max(g, b)

            if redExcess >= 24 && r >= 80 {
                redCount += 1
                let lifted = UInt8(min(255, max(235, r + 50)))
                raw[i] = lifted
                raw[i + 1] = lifted
                raw[i + 2] = lifted
            } else {
                let lum = (r * 30 + g * 59 + b * 11) / 100
                let stretched: Int
                if lum < 130 {
                    stretched = max(0, (lum - 20) * 255 / 150)
                } else {
                    stretched = min(255, 225 + (lum - 130) * 30 / 125)
                }
                let v = UInt8(stretched)
                raw[i] = v
                raw[i + 1] = v
                raw[i + 2] = v
            }
        }

        let redRatio = Double(redCount) / Double(w * h)
        guard redRatio >= 0.012 else {
            return nil
        }
        return ctx.makeImage()
    }

    private static func filterEdgeSlivers(from tokens: [(box: CGRect, text: String)]) -> [(box: CGRect, text: String)] {
        let centralCount = tokens.filter { $0.box.minX >= 0.12 && $0.box.maxX <= 0.88 }.count
        guard centralCount >= 4 else { return tokens }

        return tokens.filter { item in
            let isRightSliver = item.box.minX >= 0.89 && item.box.maxX >= 0.96 && item.text.count <= 4
            let isLeftSliver = item.box.maxX <= 0.11 && item.box.minX <= 0.04 && item.text.count <= 4
            return !isRightSliver && !isLeftSliver
        }
    }

    private static func extractBestShowtimeHint(
        from tokens: [(box: CGRect, text: String)]
    ) -> (label: String, value: String)? {
        struct DateToken {
            let box: CGRect
            let y: Int
            let m: Int
            let d: Int
            var formatted: String { String(format: "%04d-%02d-%02d", y, m, d) }
        }
        struct TimeToken {
            let box: CGRect
            let h: Int
            let min: Int
            var formatted: String { String(format: "%02d:%02d", h, min) }
        }
        struct PairCandidate {
            let dateStr: String
            let timeStr: String
            let midY: CGFloat
            let date: Date
        }

        let calendar = Calendar.current
        var dateTokens: [DateToken] = []
        var timeTokens: [TimeToken] = []
        var pairs: [PairCandidate] = []

        for item in tokens {
            let normalized = item.text.replacingOccurrences(of: "：", with: ":")
            var foundDate: DateToken? = nil
            var foundTime: TimeToken? = nil

            if let ymd = firstMatch(in: normalized, pattern: #"(?<!\d)(20\d{2})[-/\.](\d{1,2})[-/\.](\d{1,2})(?!\d)"#) {
                let nums = ymd.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
                if nums.count == 3, (1...12).contains(nums[1]), (1...31).contains(nums[2]) {
                    foundDate = DateToken(box: item.box, y: nums[0], m: nums[1], d: nums[2])
                }
            }
            if let hm = firstMatch(in: normalized, pattern: #"(?<!\d)([01]?\d|2[0-3]):([0-5]\d)(?!\d)"#) {
                let nums = hm.split(separator: ":").compactMap { Int($0) }
                if nums.count == 2 {
                    foundTime = TimeToken(box: item.box, h: nums[0], min: nums[1])
                }
            }

            if let d = foundDate, let t = foundTime {
                var dc = DateComponents()
                dc.year = d.y; dc.month = d.m; dc.day = d.d; dc.hour = t.h; dc.minute = t.min
                if let dt = calendar.date(from: dc) {
                    pairs.append(PairCandidate(dateStr: d.formatted, timeStr: t.formatted, midY: item.box.midY, date: dt))
                }
            } else {
                if let d = foundDate { dateTokens.append(d) }
                if let t = foundTime { timeTokens.append(t) }
            }
        }

        // Pair spatially adjacent date and time tokens belonging to the same ticket cell
        for d in dateTokens {
            var bestTime: (token: TimeToken, score: CGFloat)? = nil
            for t in timeTokens {
                let dx = abs(d.box.midX - t.box.midX)
                let dy = abs(d.box.midY - t.box.midY)
                let horizGap = max(0, max(d.box.minX - t.box.maxX, t.box.minX - d.box.maxX))

                let isStackedCell = dx <= 0.18 && dy <= 0.08
                let isSameRowCell = dy <= 0.03 && horizGap <= 0.14
                guard isStackedCell || isSameRowCell else { continue }

                let score = dx + dy * 2.0
                if bestTime == nil || score < bestTime!.score {
                    bestTime = (t, score)
                }
            }
            if let matched = bestTime?.token {
                var dc = DateComponents()
                dc.year = d.y; dc.month = d.m; dc.day = d.d; dc.hour = matched.h; dc.minute = matched.min
                if let dt = calendar.date(from: dc) {
                    pairs.append(PairCandidate(
                        dateStr: d.formatted,
                        timeStr: matched.formatted,
                        midY: (d.box.midY + matched.box.midY) * 0.5,
                        date: dt
                    ))
                }
            }
        }

        if !pairs.isEmpty {
            // On paper tickets, showtime is >= sale time (when within 60 days) and sits higher on the ticket.
            // Prefer the red-ink-suppressed spatial/chronological ordering over potentially red-occluded primary text.
            let best: PairCandidate
            if pairs.count >= 2,
               let minDt = pairs.map(\.date).min(),
               let maxDt = pairs.map(\.date).max(),
               maxDt.timeIntervalSince(minDt) <= 60 * 86400 {
                best = pairs.sorted { lhs, rhs in
                    if lhs.date != rhs.date {
                        return lhs.date > rhs.date
                    }
                    return lhs.midY > rhs.midY
                }.first!
            } else {
                best = pairs.sorted { $0.midY > $1.midY }.first!
            }
            return ("日期时间", "\(best.dateStr) \(best.timeStr)")
        }

        if let topDate = dateTokens.sorted(by: { $0.box.midY > $1.box.midY }).first {
            return ("日期", topDate.formatted)
        }
        return nil
    }

    private static func firstMatch(in text: String, pattern: String, group: Int = 0) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              group < match.numberOfRanges,
              let swiftRange = Range(match.range(at: group), in: text) else {
            return nil
        }
        return String(text[swiftRange])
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
