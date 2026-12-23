import SwiftUI
import UIKit

enum PrintLayoutMode: String, CaseIterable, Identifiable {
    case single
    case a4Grid

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .single: return L10n.tr("单张 1:1")
        case .a4Grid: return L10n.tr("A4 拼版 (最多8张/页)")
        }
    }
}

struct PrintableTicketItem: Identifiable {
    let id: UUID
    let card: FolioCard
}

@MainActor
enum TicketPrintEngine {
    /// PostScript point conversion: 1 mm = 72 / 25.4 pt
    static let ptPerMM: CGFloat = 72.0 / 25.4

    /// Classic physical ticket / card ratio (86 x 54 mm)
    static let cardSizeMM = CGSize(width: 86, height: 54)
    static let cardSizePT = CGSize(width: 86 * ptPerMM, height: 54 * ptPerMM)

    /// Standard ISO A4 (210 x 297 mm)
    static let a4SizePT = CGSize(width: 210 * ptPerMM, height: 297 * ptPerMM)

    /// Renders a high-DPI UIImage of a Train or Movie Ticket front face for crisp PDF embedding.
    static func renderTicketImage(card: FolioCard) -> UIImage? {
        let renderWidth: CGFloat = 430
        let renderHeight: CGFloat = renderWidth * (cardSizeMM.height / cardSizeMM.width)

        let renderedView: AnyView?
        switch card.payload {
        case .trainTicket(let payload):
            renderedView = AnyView(
                TrainTicketFrontView(card: card, payload: payload, tiltX: 0, tiltY: 0)
                    .frame(width: renderWidth, height: renderHeight)
                    .environment(\.colorScheme, .light)
            )
        case .movieTicket(let payload):
            renderedView = AnyView(
                MovieTicketFrontView(card: card, payload: payload, tiltX: 0, tiltY: 0)
                    .frame(width: renderWidth, height: renderHeight)
                    .environment(\.colorScheme, .light)
            )
        case .giftCard:
            renderedView = nil
        }

        guard let view = renderedView else { return nil }
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3.0 // ~300+ DPI at 86mm printed width
        return renderer.uiImage
    }

    /// Generates a real multi-page A4 PDF (single centered or 2×4 imposition grid) at exact 86×54mm physical scale.
    static func generatePDF(
        items: [PrintableTicketItem],
        mode: PrintLayoutMode,
        showCutGuides: Bool
    ) -> Data {
        let pageRect = CGRect(origin: .zero, size: a4SizePT)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: "Foliot",
            kCGPDFContextTitle as String: "Foliot 电子客票纪念卡打印"
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        let renderedImages: [UIImage?] = items.map { renderTicketImage(card: $0.card) }

        return renderer.pdfData { pdfContext in
            switch mode {
            case .single:
                for (index, item) in items.enumerated() {
                    pdfContext.beginPage()
                    drawPageHeader(in: pdfContext.cgContext, pageRect: pageRect, title: "Foliot · 1:1 纪念票据打印（86 × 54 mm）")

                    let x = (pageRect.width - cardSizePT.width) / 2
                    let y = (pageRect.height - cardSizePT.height) / 2 - 20
                    let targetRect = CGRect(origin: CGPoint(x: x, y: y), size: cardSizePT)

                    drawTicket(
                        image: renderedImages[index],
                        fallbackTitle: item.card.title,
                        in: targetRect,
                        context: pdfContext.cgContext,
                        showCutGuides: showCutGuides
                    )

                    drawPageFooter(
                        in: pdfContext.cgContext,
                        pageRect: pageRect,
                        pageNumber: index + 1,
                        totalPages: items.count
                    )
                }

            case .a4Grid:
                let columns = 2
                let rows = 4
                let perPage = columns * rows
                let totalPages = max(1, Int(ceil(Double(items.count) / Double(perPage))))

                let horizontalGap: CGFloat = 12 * ptPerMM
                let verticalGap: CGFloat = 10 * ptPerMM
                let totalGridWidth = CGFloat(columns) * cardSizePT.width + CGFloat(columns - 1) * horizontalGap
                let totalGridHeight = CGFloat(rows) * cardSizePT.height + CGFloat(rows - 1) * verticalGap

                let startX = (pageRect.width - totalGridWidth) / 2
                let startY = (pageRect.height - totalGridHeight) / 2

                for pageIndex in 0..<totalPages {
                    pdfContext.beginPage()
                    drawPageHeader(
                        in: pdfContext.cgContext,
                        pageRect: pageRect,
                        title: "Foliot · A4 省纸拼版打印（86 × 54 mm · 每页最多 8 张）"
                    )

                    let begin = pageIndex * perPage
                    let end = min(begin + perPage, items.count)

                    for localIdx in 0..<(end - begin) {
                        let globalIdx = begin + localIdx
                        let col = localIdx % columns
                        let row = localIdx / columns

                        let x = startX + CGFloat(col) * (cardSizePT.width + horizontalGap)
                        let y = startY + CGFloat(row) * (cardSizePT.height + verticalGap)
                        let targetRect = CGRect(origin: CGPoint(x: x, y: y), size: cardSizePT)

                        drawTicket(
                            image: renderedImages[globalIdx],
                            fallbackTitle: items[globalIdx].card.title,
                            in: targetRect,
                            context: pdfContext.cgContext,
                            showCutGuides: showCutGuides
                        )
                    }

                    drawPageFooter(
                        in: pdfContext.cgContext,
                        pageRect: pageRect,
                        pageNumber: pageIndex + 1,
                        totalPages: totalPages
                    )
                }
            }
        }
    }

    /// Presents the native iOS AirPrint dialog directly with the generated PDF data.
    static func presentAirPrint(pdfData: Data, jobName: String) {
        guard UIPrintInteractionController.canPrint(pdfData) else { return }

        let controller = UIPrintInteractionController.shared
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .photo
        printInfo.jobName = jobName
        printInfo.orientation = .portrait
        controller.printInfo = printInfo
        controller.printingItem = pdfData
        controller.present(animated: true, completionHandler: nil)
    }

    /// Writes PDF data to a temporary file URL suitable for ShareLink / AirDrop / Files.
    static func writeTemporaryPDF(data: Data, fileName: String) -> URL? {
        let sanitized = fileName.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(sanitized).pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func drawTicket(
        image: UIImage?,
        fallbackTitle: String,
        in rect: CGRect,
        context: CGContext,
        showCutGuides: Bool
    ) {
        context.saveGState()

        if let image {
            image.draw(in: rect)
        } else {
            UIColor(white: 0.92, alpha: 1).setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: 8).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: UIColor.darkGray
            ]
            fallbackTitle.draw(at: CGPoint(x: rect.minX + 12, y: rect.midY - 8), withAttributes: attrs)
        }

        if showCutGuides {
            // Dashed rounded border matching physical cut path
            context.setStrokeColor(UIColor(white: 0.45, alpha: 0.65).cgColor)
            context.setLineWidth(0.6)
            context.setLineDash(phase: 0, lengths: [3.5, 2.5])
            context.stroke(rect)

            // Crisp corner crop ticks outside the card boundary
            context.setLineDash(phase: 0, lengths: [])
            context.setStrokeColor(UIColor(white: 0.25, alpha: 0.75).cgColor)
            context.setLineWidth(0.75)

            let offset: CGFloat = 2.5
            let tickLen: CGFloat = 8.0

            let corners: [(CGPoint, CGFloat, CGFloat)] = [
                (CGPoint(x: rect.minX, y: rect.minY), -1, -1),
                (CGPoint(x: rect.maxX, y: rect.minY), 1, -1),
                (CGPoint(x: rect.minX, y: rect.maxY), -1, 1),
                (CGPoint(x: rect.maxX, y: rect.maxY), 1, 1)
            ]

            for (pt, dx, dy) in corners {
                // Horizontal tick
                context.move(to: CGPoint(x: pt.x + dx * offset, y: pt.y))
                context.addLine(to: CGPoint(x: pt.x + dx * (offset + tickLen), y: pt.y))
                // Vertical tick
                context.move(to: CGPoint(x: pt.x, y: pt.y + dy * offset))
                context.addLine(to: CGPoint(x: pt.x, y: pt.y + dy * (offset + tickLen)))
            }
            context.strokePath()
        }

        context.restoreGState()
    }

    private static func drawPageHeader(in context: CGContext, pageRect: CGRect, title: String) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .medium),
            .foregroundColor: UIColor(white: 0.45, alpha: 1)
        ]
        let size = title.size(withAttributes: attrs)
        title.draw(at: CGPoint(x: (pageRect.width - size.width) / 2, y: 22), withAttributes: attrs)
    }

    private static func drawPageFooter(in context: CGContext, pageRect: CGRect, pageNumber: Int, totalPages: Int) {
        let disclaimer = "请使用「实际大小 / 100% 缩放」打印以保证 86×54 mm 比例 · 仅用于个人纪念收藏，不作为乘车及报销凭证"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8, weight: .regular),
            .foregroundColor: UIColor(white: 0.48, alpha: 1)
        ]
        let size = disclaimer.size(withAttributes: attrs)
        disclaimer.draw(at: CGPoint(x: (pageRect.width - size.width) / 2, y: pageRect.height - 32), withAttributes: attrs)

        let pageLabel = "\(pageNumber) / \(totalPages)"
        let pageSize = pageLabel.size(withAttributes: attrs)
        pageLabel.draw(at: CGPoint(x: pageRect.width - pageSize.width - 28, y: pageRect.height - 32), withAttributes: attrs)
    }
}
