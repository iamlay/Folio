import SwiftUI

// MARK: - Shared Sort & Filter Enums

enum FolderSortField: String, CaseIterable, Identifiable {
    case date
    case price

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .date: return L10n.tr("时间")
        case .price: return L10n.tr("票价")
        }
    }

    var alternateLabel: String {
        switch self {
        case .date: return L10n.tr("切票价")
        case .price: return L10n.tr("切时间")
        }
    }
}

enum FolderSortOrder: String, CaseIterable, Identifiable {
    case descending
    case ascending

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .descending: return L10n.tr("倒序")
        case .ascending: return L10n.tr("正序")
        }
    }

    var systemImage: String {
        switch self {
        case .descending: return "arrow.down"
        case .ascending: return "arrow.up"
        }
    }

    mutating func toggle() {
        self = (self == .descending) ? .ascending : .descending
    }
}

enum StampFilterOption: String, CaseIterable, Identifiable {
    case stamped
    case unstamped

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stamped: return L10n.tr("已盖印章")
        case .unstamped: return L10n.tr("未盖印章")
        }
    }
}

enum TrainTypeFilterOption: String, CaseIterable, Identifiable {
    case highSpeed
    case emu
    case regular

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .highSpeed: return L10n.tr("G 高铁")
        case .emu: return L10n.tr("D/C 动车")
        case .regular: return L10n.tr("Z/T/K 普速")
        }
    }

    static func classify(trainNumber: String) -> TrainTypeFilterOption {
        let prefix = trainNumber.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().first
        switch prefix {
        case "G": return .highSpeed
        case "D", "C", "S": return .emu
        default: return .regular
        }
    }
}

enum MovieFormatFilterOption: String, CaseIterable, Identifiable {
    case imax
    case premium
    case standard3D
    case standard2D

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .imax: return "IMAX"
        case .premium: return L10n.tr("CINITY / 杜比")
        case .standard3D: return "3D"
        case .standard2D: return "2D"
        }
    }

    static func classify(formatLabel: String) -> MovieFormatFilterOption {
        let upper = formatLabel.uppercased()
        if upper.contains("IMAX") { return .imax }
        if upper.contains("CINITY") || formatLabel.contains("杜比") || upper.contains("DOLBY") || upper.contains("4DX") || upper.contains("SCREENX") {
            return .premium
        }
        if upper.contains("3D") { return .standard3D }
        return .standard2D
    }
}

enum MovieRatingFilterOption: String, CaseIterable, Identifiable {
    case highRated
    case unrated

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .highRated: return L10n.tr("高分 4-5★")
        case .unrated: return L10n.tr("未评分")
        }
    }
}

// MARK: - Filter States

struct TrainFolderFilterState: Equatable {
    var year: Int? = nil
    var status: CardStatus? = nil
    var trainType: TrainTypeFilterOption? = nil
    var seatClass: String? = nil
    var stamp: StampFilterOption? = nil
    var station: String? = nil

    var activeCount: Int {
        var count = 0
        if year != nil { count += 1 }
        if status != nil { count += 1 }
        if trainType != nil { count += 1 }
        if seatClass != nil { count += 1 }
        if stamp != nil { count += 1 }
        if station != nil { count += 1 }
        return count
    }

    var isActive: Bool { activeCount > 0 }

    mutating func reset() {
        year = nil
        status = nil
        trainType = nil
        seatClass = nil
        stamp = nil
        station = nil
    }

    func apply(
        to cards: [FolioCard],
        sortField: FolderSortField,
        sortOrder: FolderSortOrder
    ) -> [FolioCard] {
        let calendar = Calendar.current
        let filtered = cards.filter { card in
            guard case .trainTicket(let p) = card.payload else { return false }
            if let year, calendar.component(.year, from: p.departureTime) != year { return false }
            if let status, card.status != status { return false }
            if let trainType, TrainTypeFilterOption.classify(trainNumber: p.trainNumber) != trainType { return false }
            if let seatClass {
                if seatClass == "卧铺" {
                    if !p.seatClass.contains("卧") { return false }
                } else if p.seatClass != seatClass {
                    return false
                }
            }
            if let stamp {
                if stamp == .stamped && !p.hasPostmark { return false }
                if stamp == .unstamped && p.hasPostmark { return false }
            }
            if let station {
                if p.departureStation != station && p.arrivalStation != station { return false }
            }
            return true
        }

        return filtered.sorted { lhs, rhs in
            guard case .trainTicket(let lp) = lhs.payload,
                  case .trainTicket(let rp) = rhs.payload else { return false }
            switch sortField {
            case .date:
                return sortOrder == .descending
                    ? lp.departureTime > rp.departureTime
                    : lp.departureTime < rp.departureTime
            case .price:
                if lp.price == rp.price {
                    return lp.departureTime > rp.departureTime
                }
                return sortOrder == .descending
                    ? lp.price > rp.price
                    : lp.price < rp.price
            }
        }
    }
}

struct MovieFolderFilterState: Equatable {
    var year: Int? = nil
    var status: CardStatus? = nil
    var format: MovieFormatFilterOption? = nil
    var stamp: StampFilterOption? = nil
    var stubTornOnly: Bool = false
    var rating: MovieRatingFilterOption? = nil
    var cinema: String? = nil

    var activeCount: Int {
        var count = 0
        if year != nil { count += 1 }
        if status != nil { count += 1 }
        if format != nil { count += 1 }
        if stamp != nil { count += 1 }
        if stubTornOnly { count += 1 }
        if rating != nil { count += 1 }
        if cinema != nil { count += 1 }
        return count
    }

    var isActive: Bool { activeCount > 0 }

    mutating func reset() {
        year = nil
        status = nil
        format = nil
        stamp = nil
        stubTornOnly = false
        rating = nil
        cinema = nil
    }

    func apply(
        to cards: [FolioCard],
        sortField: FolderSortField,
        sortOrder: FolderSortOrder
    ) -> [FolioCard] {
        let calendar = Calendar.current
        let filtered = cards.filter { card in
            guard case .movieTicket(let p) = card.payload else { return false }
            if let year, calendar.component(.year, from: p.showtime) != year { return false }
            if let status, card.status != status { return false }
            if let format, MovieFormatFilterOption.classify(formatLabel: p.formatLabel) != format { return false }
            if let stamp {
                if stamp == .stamped && !p.hasWatchedStamp { return false }
                if stamp == .unstamped && p.hasWatchedStamp { return false }
            }
            if stubTornOnly && !p.isStubTorn { return false }
            if let rating {
                if rating == .highRated && p.rating < 4 { return false }
                if rating == .unrated && p.rating > 0 { return false }
            }
            if let cinema, p.cinemaName != cinema { return false }
            return true
        }

        return filtered.sorted { lhs, rhs in
            guard case .movieTicket(let lp) = lhs.payload,
                  case .movieTicket(let rp) = rhs.payload else { return false }
            switch sortField {
            case .date:
                return sortOrder == .descending
                    ? lp.showtime > rp.showtime
                    : lp.showtime < rp.showtime
            case .price:
                if lp.price == rp.price {
                    return lp.showtime > rp.showtime
                }
                return sortOrder == .descending
                    ? lp.price > rp.price
                    : lp.price < rp.price
            }
        }
    }
}

// MARK: - Live Stats Models

struct TrainFolderLiveStats {
    let count: Int
    let totalSpend: Double
    let averageSpend: Double
    let maxSpend: Double
    let stationCount: Int
    let stampedCount: Int
    let highSpeedRatio: Double
    let emuRatio: Double
    let regularRatio: Double
    let topArrivalStation: String?

    static func build(from cards: [FolioCard]) -> TrainFolderLiveStats {
        var total: Double = 0
        var maxPrice: Double = 0
        var stations = Set<String>()
        var arrivalFreq: [String: Int] = [:]
        var stamped = 0
        var gCount = 0
        var dCount = 0
        var kCount = 0

        for card in cards {
            guard case .trainTicket(let p) = card.payload else { continue }
            let price = NSDecimalNumber(decimal: p.price).doubleValue
            total += price
            if price > maxPrice { maxPrice = price }
            let dep = p.departureStation.trimmingCharacters(in: .whitespacesAndNewlines)
            let arr = p.arrivalStation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !dep.isEmpty { stations.insert(dep) }
            if !arr.isEmpty {
                stations.insert(arr)
                arrivalFreq[arr, default: 0] += 1
            }
            if p.hasPostmark { stamped += 1 }
            switch TrainTypeFilterOption.classify(trainNumber: p.trainNumber) {
            case .highSpeed: gCount += 1
            case .emu: dCount += 1
            case .regular: kCount += 1
            }
        }

        let n = cards.count
        let denom = Double(max(1, n))
        let topArrival = arrivalFreq.max(by: { $0.value < $1.value })?.key

        return TrainFolderLiveStats(
            count: n,
            totalSpend: total,
            averageSpend: n > 0 ? total / Double(n) : 0,
            maxSpend: maxPrice,
            stationCount: stations.count,
            stampedCount: stamped,
            highSpeedRatio: Double(gCount) / denom,
            emuRatio: Double(dCount) / denom,
            regularRatio: Double(kCount) / denom,
            topArrivalStation: topArrival
        )
    }

    var formattedTotalSpend: String { Self.formatYuan(totalSpend) }
    var formattedAverageSpend: String { count > 0 ? Self.formatYuan(averageSpend) : "--" }
    var formattedMaxSpend: String { maxSpend > 0 ? Self.formatYuan(maxSpend) : "--" }

    private static func formatYuan(_ value: Double) -> String {
        if value == floor(value) {
            return "¥\(Int(value))"
        }
        return String(format: "¥%.1f", value)
    }
}

struct MovieFolderLiveStats {
    let count: Int
    let totalSpend: Double
    let averageSpend: Double
    let maxSpend: Double
    let cinemaCount: Int
    let stampedCount: Int
    let averageRating: Double?
    let imaxRatio: Double
    let premiumRatio: Double
    let standardRatio: Double
    let topCinema: String?

    static func build(from cards: [FolioCard]) -> MovieFolderLiveStats {
        var total: Double = 0
        var maxPrice: Double = 0
        var cinemaFreq: [String: Int] = [:]
        var stamped = 0
        var ratingSum = 0
        var ratedCount = 0
        var imaxCount = 0
        var premiumCount = 0
        var stdCount = 0

        for card in cards {
            guard case .movieTicket(let p) = card.payload else { continue }
            let price = NSDecimalNumber(decimal: p.price).doubleValue
            total += price
            if price > maxPrice { maxPrice = price }
            let cinema = p.cinemaName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cinema.isEmpty {
                cinemaFreq[cinema, default: 0] += 1
            }
            if p.hasWatchedStamp { stamped += 1 }
            if p.rating > 0 {
                ratingSum += p.rating
                ratedCount += 1
            }
            switch MovieFormatFilterOption.classify(formatLabel: p.formatLabel) {
            case .imax: imaxCount += 1
            case .premium: premiumCount += 1
            case .standard3D, .standard2D: stdCount += 1
            }
        }

        let n = cards.count
        let denom = Double(max(1, n))
        let topCinema = cinemaFreq.max(by: { $0.value < $1.value })?.key

        return MovieFolderLiveStats(
            count: n,
            totalSpend: total,
            averageSpend: n > 0 ? total / Double(n) : 0,
            maxSpend: maxPrice,
            cinemaCount: cinemaFreq.count,
            stampedCount: stamped,
            averageRating: ratedCount > 0 ? Double(ratingSum) / Double(ratedCount) : nil,
            imaxRatio: Double(imaxCount) / denom,
            premiumRatio: Double(premiumCount) / denom,
            standardRatio: Double(stdCount) / denom,
            topCinema: topCinema
        )
    }

    var formattedTotalSpend: String { Self.formatYuan(totalSpend) }
    var formattedAverageSpend: String { count > 0 ? Self.formatYuan(averageSpend) : "--" }
    var formattedMaxSpend: String { maxSpend > 0 ? Self.formatYuan(maxSpend) : "--" }
    var formattedAverageRating: String {
        averageRating.map { String(format: "★ %.1f", $0) } ?? "--"
    }

    private static func formatYuan(_ value: Double) -> String {
        if value == floor(value) {
            return "¥\(Int(value))"
        }
        return String(format: "¥%.1f", value)
    }
}

// MARK: - Foliot-Native Live Stats Cards

struct TrainFolderStatsCard: View {
    let stats: TrainFolderLiveStats
    let isFiltered: Bool
    @Binding var isExpanded: Bool
    let palette: FolioThemePalette
    let onOpenFootprint: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header Row
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentGold)
                    Text(isFiltered ? "筛选统计" : "铁路行程统计")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                    if isFiltered {
                        Text("实时")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.accentBlue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.accentBlue.opacity(0.14), in: Capsule())
                    }
                }

                Spacer(minLength: 4)

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(isExpanded ? "收起" : "明细")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    HapticManager.cardTap()
                    onOpenFootprint()
                } label: {
                    HStack(spacing: 3) {
                        Text("足迹馆")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryText.opacity(0.90))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // 4-Column Compact KPI Strip
            HStack(spacing: 8) {
                FolderStatKpiCell(title: L10n.tr("车票"), value: L10n.fmt("%lld张", stats.count), palette: palette)
                FolderStatKpiCell(title: L10n.tr("总票面"), value: stats.formattedTotalSpend, palette: palette)
                FolderStatKpiCell(title: L10n.tr("打卡站"), value: L10n.fmt("%lld站", stats.stationCount), palette: palette)
                FolderStatKpiCell(title: L10n.tr("已盖戳"), value: "\(stats.stampedCount)/\(stats.count)", palette: palette)
            }

            // Expandable Inline Breakdown
            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Divider().overlay(palette.border)

                    if stats.count > 0 {
                        let gPct = Int(round(stats.highSpeedRatio * 100))
                        let dPct = Int(round(stats.emuRatio * 100))
                        let kPct = max(0, 100 - gPct - dPct)

                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("车型分布")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.secondaryText)
                                Spacer()
                                Text(L10n.fmt("高铁 %lld%% · 动车 %lld%% · 普速 %lld%%", gPct, dPct, kPct))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.secondaryText)
                            }
                            SegmentedRatioBar(
                                segments: [
                                    (stats.highSpeedRatio, palette.accentBlue),
                                    (stats.emuRatio, palette.accentMint),
                                    (stats.regularRatio, palette.accentGold)
                                ],
                                trackColor: palette.surfaceStrong
                            )
                        }
                    }

                    HStack(spacing: 8) {
                        FolderStatSubCell(title: L10n.tr("平均票价"), value: stats.formattedAverageSpend, palette: palette)
                        FolderStatSubCell(title: L10n.tr("最高单程"), value: stats.formattedMaxSpend, palette: palette)
                        FolderStatSubCell(title: L10n.tr("常去到达站"), value: stats.topArrivalStation ?? "--", palette: palette)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.8)
        )
    }
}

struct MovieFolderStatsCard: View {
    let stats: MovieFolderLiveStats
    let isFiltered: Bool
    @Binding var isExpanded: Bool
    let palette: FolioThemePalette
    let onOpenMovieWall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "film.stack.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentCrimson)
                    Text(isFiltered ? "筛选统计" : "观影行程统计")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                    if isFiltered {
                        Text("实时")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.accentCrimson)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.accentCrimson.opacity(0.14), in: Capsule())
                    }
                }

                Spacer(minLength: 4)

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(isExpanded ? "收起" : "明细")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    HapticManager.cardTap()
                    onOpenMovieWall()
                } label: {
                    HStack(spacing: 3) {
                        Text("票根墙")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryText.opacity(0.90))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                FolderStatKpiCell(title: L10n.tr("观影"), value: L10n.fmt("%lld场", stats.count), palette: palette)
                FolderStatKpiCell(title: L10n.tr("总票面"), value: stats.formattedTotalSpend, palette: palette)
                FolderStatKpiCell(title: L10n.tr("影院"), value: L10n.fmt("%lld家", stats.cinemaCount), palette: palette)
                FolderStatKpiCell(title: L10n.tr("已盖戳"), value: "\(stats.stampedCount)/\(stats.count)", palette: palette)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Divider().overlay(palette.border)

                    if stats.count > 0 {
                        let imaxPct = Int(round(stats.imaxRatio * 100))
                        let premPct = Int(round(stats.premiumRatio * 100))
                        let stdPct = max(0, 100 - imaxPct - premPct)

                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("放映制式分布")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.secondaryText)
                                Spacer()
                                Text(L10n.fmt("IMAX %lld%% · 特效 %lld%% · 常规 %lld%%", imaxPct, premPct, stdPct))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.secondaryText)
                            }
                            SegmentedRatioBar(
                                segments: [
                                    (stats.imaxRatio, palette.accentBlue),
                                    (stats.premiumRatio, palette.accentCrimson),
                                    (stats.standardRatio, palette.accentGold)
                                ],
                                trackColor: palette.surfaceStrong
                            )
                        }
                    }

                    HStack(spacing: 8) {
                        FolderStatSubCell(title: L10n.tr("平均票价"), value: stats.formattedAverageSpend, palette: palette)
                        FolderStatSubCell(title: L10n.tr("平均评分"), value: stats.formattedAverageRating, palette: palette)
                        FolderStatSubCell(title: L10n.tr("常去影院"), value: stats.topCinema ?? "--", palette: palette)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.8)
        )
    }
}

private struct FolderStatKpiCell: View {
    let title: String
    let value: String
    let palette: FolioThemePalette

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(palette.tertiaryText)
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(palette.surfaceStrong.opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct FolderStatSubCell: View {
    let title: String
    let value: String
    let palette: FolioThemePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(palette.tertiaryText)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryText.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surfaceStrong.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SegmentedRatioBar: View {
    let segments: [(Double, Color)]
    let trackColor: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor)
                HStack(spacing: 1.5) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                        if seg.0 > 0.01 {
                            Rectangle()
                                .fill(seg.1)
                                .frame(width: max(4, geo.size.width * seg.0))
                        }
                    }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: 6)
    }
}

// MARK: - Single-Row Sort + Quick Filter Toolbar

struct FolderSortFilterToolbar<QuickPills: View>: View {
    @Binding var sortField: FolderSortField
    @Binding var sortOrder: FolderSortOrder
    let activeFilterCount: Int
    let accentColor: Color
    let palette: FolioThemePalette
    let onOpenFilterSheet: () -> Void
    @ViewBuilder let quickPills: () -> QuickPills

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                // 1-Tap Sort Direction Toggle (倒序 ↓ ↔ 正序 ↑)
                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        sortOrder.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(sortField.shortLabel)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Image(systemName: sortOrder.systemImage)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accentColor)
                        Text(sortOrder.displayName)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(accentColor)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(palette.surfaceStrong, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                }
                .buttonStyle(.plain)

                // Sort Field Switch (时间 ↔ 票价)
                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        sortField = (sortField == .date) ? .price : .date
                    }
                } label: {
                    Text(sortField.alternateLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(palette.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.7))
                }
                .buttonStyle(.plain)

                Rectangle()
                    .fill(palette.border)
                    .frame(width: 1, height: 14)
                    .padding(.horizontal, 1)

                // Multi-Dimension Filter Sheet Trigger
                Button {
                    HapticManager.cardTap()
                    onOpenFilterSheet()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("筛选")
                            .font(.system(size: 11.5, weight: .semibold))
                        if activeFilterCount > 0 {
                            Text("\(activeFilterCount)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.selectedPillFg)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(accentColor, in: Capsule())
                        }
                    }
                    .foregroundStyle(activeFilterCount > 0 ? palette.selectedPillFg : palette.primaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(activeFilterCount > 0 ? palette.selectedPillBg : palette.surfaceStrong, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                }
                .buttonStyle(.plain)

                quickPills()
            }
            .padding(.vertical, 1)
        }
    }
}

struct QuickFilterPill: View {
    let title: String
    let isSelected: Bool
    let palette: FolioThemePalette
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.cardTap()
            withAnimation(FolioMotion.deckSpring) {
                action()
            }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                .foregroundStyle(isSelected ? palette.selectedPillFg : palette.primaryText.opacity(0.84))
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(isSelected ? palette.selectedPillBg : palette.surface, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
    }
}

struct ActiveFilterChipItem: Identifiable {
    let id: String
    let label: String
    let onRemove: () -> Void
}

struct ActiveFilterChipsStrip: View {
    let chips: [ActiveFilterChipItem]
    let accentColor: Color
    let palette: FolioThemePalette
    let onClearAll: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(chips) { chip in
                    Button {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            chip.onRemove()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(chip.label)
                                .font(.system(size: 11, weight: .semibold))
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .opacity(0.75)
                        }
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(accentColor.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        onClearAll()
                    }
                } label: {
                    Text("清空筛选")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Multi-Dimension Filter Sheets

struct TrainTicketFilterSheet: View {
    @Binding var filter: TrainFolderFilterState
    let allTrainCards: [FolioCard]
    let matchedCount: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var availableYears: [Int] {
        let cal = Calendar.current
        let years = allTrainCards.compactMap { card -> Int? in
            guard case .trainTicket(let p) = card.payload else { return nil }
            return cal.component(.year, from: p.departureTime)
        }
        return Array(Set(years)).sorted(by: >)
    }

    private var topStations: [String] {
        var freq: [String: Int] = [:]
        for card in allTrainCards {
            guard case .trainTicket(let p) = card.payload else { continue }
            if !p.departureStation.isEmpty { freq[p.departureStation, default: 0] += 1 }
            if !p.arrivalStation.isEmpty { freq[p.arrivalStation, default: 0] += 1 }
        }
        return freq.sorted { $0.value > $1.value }.prefix(10).map(\.key)
    }

    private let seatFilterOptions = ["商务座", "一等座", "二等座", "卧铺"]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if !availableYears.isEmpty {
                        FilterChipSection(title: L10n.tr("出行年份"), palette: palette) {
                            ForEach(availableYears, id: \.self) { year in
                                QuickFilterPill(
                                    title: L10n.fmt("%lld 年", year),
                                    isSelected: filter.year == year,
                                    palette: palette
                                ) {
                                    filter.year = (filter.year == year) ? nil : year
                                }
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("车票状态"), palette: palette) {
                        ForEach(CardStatus.allCases) { st in
                            QuickFilterPill(
                                title: st.displayName,
                                isSelected: filter.status == st,
                                palette: palette
                            ) {
                                filter.status = (filter.status == st) ? nil : st
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("列车类型"), palette: palette) {
                        ForEach(TrainTypeFilterOption.allCases) { opt in
                            QuickFilterPill(
                                title: opt.displayName,
                                isSelected: filter.trainType == opt,
                                palette: palette
                            ) {
                                filter.trainType = (filter.trainType == opt) ? nil : opt
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("席别"), palette: palette) {
                        ForEach(seatFilterOptions, id: \.self) { seat in
                            QuickFilterPill(
                                title: L10n.tr(seat),
                                isSelected: filter.seatClass == seat,
                                palette: palette
                            ) {
                                filter.seatClass = (filter.seatClass == seat) ? nil : seat
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("纪念邮戳"), palette: palette) {
                        ForEach(StampFilterOption.allCases) { opt in
                            QuickFilterPill(
                                title: opt.displayName,
                                isSelected: filter.stamp == opt,
                                palette: palette
                            ) {
                                filter.stamp = (filter.stamp == opt) ? nil : opt
                            }
                        }
                    }

                    if !topStations.isEmpty {
                        FilterChipSection(title: L10n.tr("热门车站（出发或到达）"), palette: palette) {
                            ForEach(topStations, id: \.self) { station in
                                QuickFilterPill(
                                    title: station,
                                    isSelected: filter.station == station,
                                    palette: palette
                                ) {
                                    filter.station = (filter.station == station) ? nil : station
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(palette.sheetBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                FilterSheetFooterBar(
                    matchedText: L10n.fmt("查看 %lld 张匹配车票", matchedCount),
                    canReset: filter.isActive,
                    palette: palette,
                    onReset: {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) { filter.reset() }
                    },
                    onApply: {
                        HapticManager.cardTap()
                        dismiss()
                    }
                )
            }
            .navigationTitle("筛选火车票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}

struct MovieTicketFilterSheet: View {
    @Binding var filter: MovieFolderFilterState
    let allMovieCards: [FolioCard]
    let matchedCount: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var availableYears: [Int] {
        let cal = Calendar.current
        let years = allMovieCards.compactMap { card -> Int? in
            guard case .movieTicket(let p) = card.payload else { return nil }
            return cal.component(.year, from: p.showtime)
        }
        return Array(Set(years)).sorted(by: >)
    }

    private var topCinemas: [String] {
        var freq: [String: Int] = [:]
        for card in allMovieCards {
            guard case .movieTicket(let p) = card.payload else { continue }
            let name = p.cinemaName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { freq[name, default: 0] += 1 }
        }
        return freq.sorted { $0.value > $1.value }.prefix(8).map(\.key)
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if !availableYears.isEmpty {
                        FilterChipSection(title: L10n.tr("观影年份"), palette: palette) {
                            ForEach(availableYears, id: \.self) { year in
                                QuickFilterPill(
                                    title: L10n.fmt("%lld 年", year),
                                    isSelected: filter.year == year,
                                    palette: palette
                                ) {
                                    filter.year = (filter.year == year) ? nil : year
                                }
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("影票状态"), palette: palette) {
                        ForEach(CardStatus.allCases) { st in
                            QuickFilterPill(
                                title: st.displayName,
                                isSelected: filter.status == st,
                                palette: palette
                            ) {
                                filter.status = (filter.status == st) ? nil : st
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("放映制式"), palette: palette) {
                        ForEach(MovieFormatFilterOption.allCases) { opt in
                            QuickFilterPill(
                                title: opt.displayName,
                                isSelected: filter.format == opt,
                                palette: palette
                            ) {
                                filter.format = (filter.format == opt) ? nil : opt
                            }
                        }
                    }

                    FilterChipSection(title: L10n.tr("印章与副券"), palette: palette) {
                        ForEach(StampFilterOption.allCases) { opt in
                            QuickFilterPill(
                                title: opt.displayName,
                                isSelected: filter.stamp == opt,
                                palette: palette
                            ) {
                                filter.stamp = (filter.stamp == opt) ? nil : opt
                            }
                        }
                        QuickFilterPill(
                            title: L10n.tr("仅看已撕副券"),
                            isSelected: filter.stubTornOnly,
                            palette: palette
                        ) {
                            filter.stubTornOnly.toggle()
                        }
                    }

                    FilterChipSection(title: L10n.tr("观影评分"), palette: palette) {
                        ForEach(MovieRatingFilterOption.allCases) { opt in
                            QuickFilterPill(
                                title: opt.displayName,
                                isSelected: filter.rating == opt,
                                palette: palette
                            ) {
                                filter.rating = (filter.rating == opt) ? nil : opt
                            }
                        }
                    }

                    if !topCinemas.isEmpty {
                        FilterChipSection(title: L10n.tr("热门影院"), palette: palette) {
                            ForEach(topCinemas, id: \.self) { cinema in
                                QuickFilterPill(
                                    title: cinema,
                                    isSelected: filter.cinema == cinema,
                                    palette: palette
                                ) {
                                    filter.cinema = (filter.cinema == cinema) ? nil : cinema
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(palette.sheetBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                FilterSheetFooterBar(
                    matchedText: L10n.fmt("查看 %lld 张匹配影票", matchedCount),
                    canReset: filter.isActive,
                    palette: palette,
                    onReset: {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) { filter.reset() }
                    },
                    onApply: {
                        HapticManager.cardTap()
                        dismiss()
                    }
                )
            }
            .navigationTitle("筛选电影票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}

private struct FilterChipSection<Content: View>: View {
    let title: String
    let palette: FolioThemePalette
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(palette.secondaryText)
            FlowWrapLayout(spacing: 8) {
                content()
            }
        }
    }
}

private struct FilterSheetFooterBar: View {
    let matchedText: String
    let canReset: Bool
    let palette: FolioThemePalette
    let onReset: () -> Void
    let onApply: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onReset) {
                Text("重置")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(canReset ? palette.primaryText : palette.tertiaryText)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(palette.surfaceStrong, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(!canReset)

            Button(action: onApply) {
                Text(matchedText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryButtonFg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(palette.sheetBackground.opacity(0.96))
        .overlay(alignment: .top) {
            Rectangle().fill(palette.border).frame(height: 0.5)
        }
    }
}

/// Lightweight native SwiftUI flow layout for filter chip wrapping.
private struct FlowWrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 340
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
