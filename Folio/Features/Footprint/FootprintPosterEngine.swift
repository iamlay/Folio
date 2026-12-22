import Photos
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum FootprintPosterTheme: String, CaseIterable, Identifiable {
    case darkGallery
    case vintagePaper
    case railwayBlue
    case bordeauxArchive
    case titianCraft
    case ebonySage

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .darkGallery: return L10n.tr("暗夜美术馆")
        case .vintagePaper: return L10n.tr("复古手账纸")
        case .railwayBlue: return L10n.tr("经典铁路蓝")
        case .bordeauxArchive: return L10n.tr("波尔多典藏")
        case .titianCraft: return L10n.tr("提香手账")
        case .ebonySage: return L10n.tr("黑橡艾青")
        }
    }

    var backgroundColors: [Color] {
        switch self {
        case .darkGallery:
            return [
                Color(red: 0.08, green: 0.09, blue: 0.13),
                Color(red: 0.04, green: 0.05, blue: 0.07)
            ]
        case .vintagePaper:
            return [
                Color(red: 0.96, green: 0.94, blue: 0.89),
                Color(red: 0.91, green: 0.88, blue: 0.82)
            ]
        case .railwayBlue:
            return [
                Color(red: 0.004, green: 0.337, blue: 0.592),
                Color(red: 0.035, green: 0.165, blue: 0.305)
            ]
        case .bordeauxArchive:
            return [
                Color(red: 0.290, green: 0.004, blue: 0.039),
                Color(red: 0.145, green: 0.012, blue: 0.027)
            ]
        case .titianCraft:
            return [
                Color(red: 0.949, green: 0.925, blue: 0.871),
                Color(red: 0.910, green: 0.871, blue: 0.796)
            ]
        case .ebonySage:
            return [
                Color(red: 0.125, green: 0.184, blue: 0.224),
                Color(red: 0.071, green: 0.106, blue: 0.133)
            ]
        }
    }

    var isLight: Bool {
        self == .vintagePaper || self == .titianCraft
    }

    var primaryText: Color {
        switch self {
        case .vintagePaper:
            return Color(red: 0.15, green: 0.16, blue: 0.20)
        case .titianCraft:
            return Color(red: 0.125, green: 0.184, blue: 0.224)
        case .bordeauxArchive:
            return Color(red: 0.988, green: 0.937, blue: 0.910)
        case .railwayBlue:
            return Color(red: 0.976, green: 0.945, blue: 0.894)
        case .ebonySage:
            return Color(red: 0.949, green: 0.969, blue: 0.945)
        case .darkGallery:
            return .white
        }
    }

    var secondaryText: Color {
        switch self {
        case .vintagePaper:
            return Color(red: 0.38, green: 0.40, blue: 0.45)
        case .titianCraft:
            return Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.64)
        case .bordeauxArchive:
            return Color(red: 0.988, green: 0.937, blue: 0.910).opacity(0.68)
        case .railwayBlue:
            return Color(red: 0.965, green: 0.894, blue: 0.784).opacity(0.76)
        case .ebonySage:
            return Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.68)
        case .darkGallery:
            return .white.opacity(0.62)
        }
    }

    var cardSurface: Color {
        isLight ? Color.white.opacity(0.70) : Color.white.opacity(0.08)
    }

    var cardBorder: Color {
        isLight ? Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.10) : Color.white.opacity(0.14)
    }

    var accentColor: Color {
        switch self {
        case .darkGallery: return Color(red: 0.48, green: 0.78, blue: 1.0)
        case .vintagePaper: return Color(red: 0.74, green: 0.25, blue: 0.26)
        case .railwayBlue: return Color(red: 0.965, green: 0.894, blue: 0.784)
        case .bordeauxArchive: return Color(red: 0.988, green: 0.937, blue: 0.910)
        case .titianCraft: return Color(red: 0.690, green: 0.357, blue: 0.141)
        case .ebonySage: return Color(red: 0.855, green: 0.914, blue: 0.824)
        }
    }
}

enum FootprintPosterLayout: String, CaseIterable, Identifiable {
    case summaryPoster
    case ticketStrip

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .summaryPoster: return L10n.tr("年度收藏海报")
        case .ticketStrip: return L10n.tr("票根收藏长图")
        }
    }
}

struct FootprintPosterCanvasView: View {
    let stats: RailwayFootprintStats
    let theme: FootprintPosterTheme
    let layout: FootprintPosterLayout

    private var displayedTrips: [TrainTripRecord] {
        switch layout {
        case .summaryPoster:
            return Array(stats.trips.prefix(3))
        case .ticketStrip:
            return Array(stats.trips.prefix(8))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("FOLIOT ARCHIVE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(2.2)
                        .foregroundStyle(theme.accentColor)

                    Text(stats.scopeTitle)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)

                    Text("每一张蓝色票根，都是一段抵达的坐标")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Image(systemName: "tram.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(theme.accentColor)
                    Text("\(stats.tripCount) TRIPS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                }
            }

            // 4-Metric Glass Strip
            HStack(spacing: 10) {
                posterMetric(title: "收藏车票", value: "\(stats.tripCount)")
                posterMetric(title: "打卡城市", value: "\(stats.cityCount)")
                posterMetric(title: "纪念邮戳", value: "\(stats.postmarkCount)")
                posterMetric(title: "累计票面", value: stats.formattedTotalSpend)
            }

            // City Tags Strip
            if !stats.citySummaries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("足迹城市")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)

                    let topCities = stats.citySummaries.prefix(8)
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 72), spacing: 6)],
                        alignment: .leading,
                        spacing: 6
                    ) {
                        ForEach(topCities) { item in
                            HStack(spacing: 4) {
                                Text(item.city)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(theme.primaryText)
                                Text("×\(item.visitCount)")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(theme.accentColor)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(theme.cardSurface, in: Capsule())
                            .overlay(Capsule().strokeBorder(theme.cardBorder, lineWidth: 0.7))
                        }
                    }
                }
            }

            // Ticket Collection Showcase
            if !displayedTrips.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(layout == .summaryPoster ? "精选票根" : "票根陈列（共 \(stats.tripCount) 张）")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.secondaryText)
                        Spacer()
                        if stats.tripCount > displayedTrips.count {
                            Text("展示最新 \(displayedTrips.count) 张")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(theme.secondaryText)
                        }
                    }

                    VStack(spacing: 12) {
                        ForEach(displayedTrips) { trip in
                            TrainTicketFrontView(
                                card: trip.card,
                                payload: trip.payload,
                                tiltX: 0,
                                tiltY: 0,
                                motion: nil
                            )
                        }
                    }
                }
            }

            // Postmark Stamp Row
            if !stats.postmarks.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("已收集到达纪念邮戳")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)

                    HStack(spacing: 12) {
                        ForEach(stats.postmarks.prefix(4)) { stamp in
                            PostmarkBadgeView(
                                stamp: stamp,
                                diameter: 66,
                                isLightCanvas: theme.isLight
                            )
                            .rotationEffect(.degrees(stamp.tiltDegrees))
                        }
                        Spacer(minLength: 0)
                    }
                }
                .padding(14)
                .background(theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(theme.cardBorder, lineWidth: 0.8)
                )
            }

            // Footer
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Foliot · 电子票卡与数字藏品夹")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.primaryText.opacity(0.86))
                    Text("仅作个人纪念 · 非乘车/报销凭证")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer()
                Text(posterTimestamp())
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.secondaryText)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 390)
        .background(
            LinearGradient(
                colors: theme.backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func posterMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(theme.secondaryText)
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(theme.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 0.8)
        )
    }

    private func posterTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: Date())
    }
}

struct PostmarkBadgeView: View {
    let stamp: PostmarkStampItem
    var diameter: CGFloat = 86
    var isLightCanvas: Bool = false

    private var strokeTint: Color {
        isLightCanvas
            ? stamp.inkStyle.color.opacity(0.86)
            : stamp.inkStyle.color.opacity(0.95)
    }

    private var fillTint: Color {
        isLightCanvas
            ? stamp.inkStyle.color.opacity(0.06)
            : stamp.inkStyle.color.opacity(0.14)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(fillTint)
                .frame(width: diameter, height: diameter)

            Circle()
                .strokeBorder(strokeTint, lineWidth: max(1.8, diameter * 0.026))
                .frame(width: diameter, height: diameter)

            Circle()
                .strokeBorder(
                    strokeTint.opacity(0.62),
                    style: StrokeStyle(lineWidth: 0.9, dash: [3, 2])
                )
                .frame(width: diameter * 0.84, height: diameter * 0.84)

            VStack(spacing: diameter * 0.025) {
                Text("到达纪念")
                    .font(.system(size: diameter * 0.095, weight: .bold))
                    .tracking(1.0)

                Text(stamp.station)
                    .font(.system(size: diameter * 0.155, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                Text(stamp.latestDateText)
                    .font(.system(size: diameter * 0.09, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(strokeTint)
            .padding(.horizontal, diameter * 0.12)
        }
    }
}

struct ExportablePosterImage: Transferable {
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            item.image.pngData() ?? Data()
        }
    }
}

enum PosterSaveError: LocalizedError {
    case permissionDenied
    case encodeFailed
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "未获得相册写入权限，请在「系统设置 → Foliot → 照片」中允许仅添加照片。"
        case .encodeFailed:
            return "海报图片编码失败，请重试。"
        case .saveFailed(let detail):
            return "保存失败：\(detail)"
        }
    }
}

@MainActor
enum FootprintPosterEngine {
    static func renderImage(
        stats: RailwayFootprintStats,
        theme: FootprintPosterTheme,
        layout: FootprintPosterLayout
    ) -> UIImage? {
        let canvas = FootprintPosterCanvasView(
            stats: stats,
            theme: theme,
            layout: layout
        )
        let renderer = ImageRenderer(content: canvas)
        renderer.proposedSize = ProposedViewSize(width: 390, height: nil)
        renderer.scale = 3.0
        return renderer.uiImage
    }

    static func saveToPhotoLibrary(_ image: UIImage) async throws {
        guard let pngData = image.pngData() else {
            throw PosterSaveError.encodeFailed
        }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PosterSaveError.permissionDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: pngData, options: nil)
            }) { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PosterSaveError.saveFailed(error?.localizedDescription ?? "未知错误"))
                }
            }
        }
    }
}
