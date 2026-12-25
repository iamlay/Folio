import SwiftUI

struct MovieRecordItem: Identifiable {
    let id: UUID
    let card: FolioCard
    let payload: MovieTicketPayload
}

private struct MovieMonthGroup: Identifiable {
    let id: String
    let title: String
    let items: [MovieRecordItem]
}

private struct MovieWallStats {
    let availableYears: [Int]
    let items: [MovieRecordItem]
    let cinemaCount: Int
    let topCinema: (name: String, count: Int)?
    let topFormat: (label: String, count: Int)?
    let averageRating: Double?
    let totalSpendText: String
    let unstampedItems: [MovieRecordItem]
    let monthlyGroups: [MovieMonthGroup]

    static func build(from cards: [FolioCard], selectedYear: Int?) -> MovieWallStats {
        let calendar = Calendar.current
        let allMovies: [MovieRecordItem] = cards.compactMap { card in
            guard case .movieTicket(let payload) = card.payload else { return nil }
            return MovieRecordItem(id: card.id, card: card, payload: payload)
        }
        .sorted { $0.payload.showtime > $1.payload.showtime }

        let years = Array(Set(allMovies.map { calendar.component(.year, from: $0.payload.showtime) }))
            .sorted(by: >)

        let filtered: [MovieRecordItem]
        if let selectedYear {
            filtered = allMovies.filter { calendar.component(.year, from: $0.payload.showtime) == selectedYear }
        } else {
            filtered = allMovies
        }

        // Cinema stats
        var cinemaCounts: [String: Int] = [:]
        var formatCounts: [String: Int] = [:]
        var spendCNY: Decimal = 0
        var ratedSum = 0
        var ratedCount = 0

        for item in filtered {
            let cinema = item.payload.cinemaName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cinema.isEmpty {
                cinemaCounts[cinema, default: 0] += 1
            }
            let fmt = item.payload.primaryFormatBadge
            if !fmt.isEmpty {
                formatCounts[fmt, default: 0] += 1
            }
            spendCNY += item.payload.price
            if item.payload.rating > 0 {
                ratedSum += item.payload.rating
                ratedCount += 1
            }
        }

        let topCinema = cinemaCounts.max(by: { $0.value < $1.value }).map { ($0.key, $0.value) }
        let topFormat = formatCounts.max(by: { $0.value < $1.value }).map { ($0.key, $0.value) }
        let avgRating = ratedCount > 0 ? Double(ratedSum) / Double(ratedCount) : nil

        let spendDouble = NSDecimalNumber(decimal: spendCNY).doubleValue
        let spendText = spendDouble == floor(spendDouble)
            ? "¥\(Int(spendDouble))"
            : String(format: "¥%.1f", spendDouble)

        let unstamped = filtered.filter { !$0.payload.hasWatchedStamp }

        // Group by month
        var groupedDict: [String: [MovieRecordItem]] = [:]
        var orderedKeys: [String] = []
        for item in filtered {
            let key = item.payload.formattedMonthHeader
            if groupedDict[key] == nil {
                orderedKeys.append(key)
            }
            groupedDict[key, default: []].append(item)
        }
        let groups = orderedKeys.map { key in
            MovieMonthGroup(id: key, title: key, items: groupedDict[key] ?? [])
        }

        return MovieWallStats(
            availableYears: years,
            items: filtered,
            cinemaCount: cinemaCounts.count,
            topCinema: topCinema,
            topFormat: topFormat,
            averageRating: avgRating,
            totalSpendText: spendText,
            unstampedItems: unstamped,
            monthlyGroups: groups
        )
    }
}

struct MovieStubWallSheet: View {
    let cards: [FolioCard]
    var onUpdateCard: (FolioCard) -> Void
    var onReplayPrint: (FolioCard, MovieTicketPayload) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var selectedYear: Int? = nil
    @State private var activeTab: WallTab = .stubWall
    @State private var inspectedItem: MovieRecordItem? = nil

    private enum WallTab: String, CaseIterable, Identifiable {
        case stubWall = "票根墙"
        case timeline = "观影时间轴"

        var id: String { rawValue }
        var title: String { L10n.tr(rawValue) }
    }

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var stats: MovieWallStats {
        MovieWallStats.build(from: cards, selectedYear: selectedYear)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [palette.canvasTop, palette.canvasBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if stats.availableYears.isEmpty {
                    emptyStateView
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            yearFilterBar
                            overviewMetricsGrid
                            segmentedControl

                            switch activeTab {
                            case .stubWall:
                                stubWallSection
                            case .timeline:
                                timelineSection
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("年度观影票根墙")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .preferredColorScheme(appearanceManager.effectiveColorScheme)
            .sheet(item: $inspectedItem) { item in
                MovieStubQuickInspectSheet(
                    item: item,
                    onToggleStamp: { toggleStamp(for: item) },
                    onToggleStubTear: { toggleStubTear(for: item) },
                    onUpdateRating: { rating in updateRating(rating, for: item) },
                    onReplayPrint: {
                        inspectedItem = nil
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(260))
                            onReplayPrint(item.card, item.payload)
                        }
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - Sections

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Image(systemName: "ticket.fill")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(palette.tertiaryText)
            Text("还没有电影票根收藏")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText)
            Text("录入第一张电影票并打印收入票夹后，这里会自动汇聚成你的年度观影票根墙与时间轴。")
                .font(.system(size: 13))
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
        }
    }

    private var yearFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                yearCapsule(title: L10n.tr("全部年份"), isSelected: selectedYear == nil) {
                    selectedYear = nil
                }
                ForEach(stats.availableYears, id: \.self) { year in
                    yearCapsule(title: L10n.fmt("%lld 年", year), isSelected: selectedYear == year) {
                        selectedYear = year
                    }
                }
            }
        }
    }

    private func yearCapsule(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticManager.cardTap()
            withAnimation(FolioMotion.deckSpring) {
                action()
            }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium, design: .rounded))
                .foregroundStyle(isSelected ? palette.selectedPillFg : palette.primaryText.opacity(0.82))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? palette.selectedPillBg : palette.surfaceStrong, in: Capsule())
        }
    }

    private var overviewMetricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            metricCard(
                title: L10n.tr("观影场次"),
                value: L10n.fmt("%lld 场", stats.items.count),
                icon: "film.fill",
                tint: palette.accentCrimson
            )
            metricCard(
                title: L10n.tr("打卡影院"),
                value: L10n.fmt("%lld 家", stats.cinemaCount),
                icon: "building.2.fill",
                tint: palette.accentBlue
            )
            metricCard(
                title: L10n.tr("平均评分"),
                value: stats.averageRating.map { String(format: "★ %.1f", $0) } ?? "--",
                icon: "star.fill",
                tint: palette.accentGold
            )
            metricCard(
                title: L10n.tr("累计票面"),
                value: stats.totalSpendText,
                icon: "yensign.circle.fill",
                tint: palette.accentMint
            )
        }
    }

    private func metricCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
            }
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryText)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.8)
        )
    }

    private var segmentedControl: some View {
        HStack(spacing: 6) {
            ForEach(WallTab.allCases) { tab in
                let isSelected = activeTab == tab
                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        activeTab = tab
                    }
                } label: {
                    Text(tab.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? palette.primaryText : palette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            isSelected
                                ? (palette.isLight ? Color.white.opacity(0.92) : palette.surfaceStrong)
                                : Color.clear,
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                        )
                }
            }
        }
        .padding(4)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.8)
        )
    }

    private var stubWallSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !stats.unstampedItems.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.fmt("还有 %lld 张影票未加盖观影印章", stats.unstampedItems.count))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("盖章后会在票面与票根墙同步点亮")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.secondaryText)
                    }
                    Spacer()
                    Button("一键补盖") {
                        stampAllUnstamped()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.isLight ? Color.white : Color.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.accentGold, in: Capsule())
                }
                .padding(14)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(palette.border, lineWidth: 0.8)
                )
            }

            // Organic Tactile Stub Wall
            LazyVStack(spacing: 16) {
                ForEach(Array(stats.items.enumerated()), id: \.element.id) { index, item in
                    let tilt: Double = index % 3 == 0 ? -1.1 : (index % 3 == 1 ? 0.9 : -0.4)
                    Button {
                        HapticManager.cardTap()
                        inspectedItem = item
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            MovieTicketFrontView(card: item.card, payload: item.payload, isCompact: false)
                                .rotationEffect(.degrees(tilt))

                            HStack(spacing: 8) {
                                Text(item.payload.formattedDate)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.secondaryText)

                                if item.payload.rating > 0 {
                                    HStack(spacing: 1.5) {
                                        ForEach(1...item.payload.rating, id: \.self) { _ in
                                            Image(systemName: "star.fill")
                                                .font(.system(size: 9))
                                                .foregroundStyle(palette.accentGold)
                                        }
                                    }
                                }

                                Spacer()

                                if !item.card.notes.isEmpty {
                                    Text(item.card.notes)
                                        .font(.system(size: 11))
                                        .foregroundStyle(palette.tertiaryText)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 6)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Favorite Cinema & Format Insights Card
            if stats.topCinema != nil || stats.topFormat != nil {
                HStack(spacing: 10) {
                    if let topCinema = stats.topCinema {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("最常去影院")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                            Text(topCinema.name)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1)
                            Text(L10n.fmt("共 %lld 场", topCinema.count))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.accentBlue)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 0.7))
                    }

                    if let topFormat = stats.topFormat {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("偏爱放映制式")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                            Text(topFormat.label)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1)
                            Text(L10n.fmt("共 %lld 场", topFormat.count))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.accentCrimson)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 0.7))
                    }
                }
            }

            ForEach(stats.monthlyGroups) { group in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(group.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryText.opacity(0.9))
                        Spacer()
                        Text(L10n.fmt("%lld 场观影", group.items.count))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                    }

                    VStack(spacing: 10) {
                        ForEach(group.items) { item in
                            Button {
                                HapticManager.cardTap()
                                inspectedItem = item
                            } label: {
                                HStack(spacing: 12) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: item.card.theme.gradientColors,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 10, height: 42)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .strokeBorder(palette.border, lineWidth: 0.7)
                                        )

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(item.payload.movieTitle)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(palette.primaryText)
                                                .lineLimit(1)

                                            Text(item.payload.primaryFormatBadge)
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundStyle(palette.accentCrimson)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(palette.accentCrimson.opacity(0.14), in: Capsule())
                                        }

                                        HStack(spacing: 6) {
                                            Text(item.payload.cinemaName)
                                                .lineLimit(1)
                                            Text("·")
                                            Text(item.payload.seatLabel)
                                                .font(.system(size: 11, design: .monospaced))
                                        }
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(palette.secondaryText)
                                    }

                                    Spacer(minLength: 6)

                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(item.payload.formattedPrice)
                                            .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(palette.primaryText.opacity(0.9))

                                        if item.payload.rating > 0 {
                                            Text("★ \(item.payload.rating)")
                                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                                .foregroundStyle(palette.accentGold)
                                        }
                                    }
                                }
                                .padding(13)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(palette.border, lineWidth: 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func stampAllUnstamped() {
        HapticManager.stampImpact()
        for item in stats.unstampedItems {
            var updatedCard = item.card
            if case .movieTicket(var payload) = updatedCard.payload {
                payload.hasWatchedStamp = true
                updatedCard.payload = .movieTicket(payload)
                onUpdateCard(updatedCard)
            }
        }
    }

    private func toggleStamp(for item: MovieRecordItem) {
        HapticManager.stampImpact()
        var updatedCard = item.card
        if case .movieTicket(var payload) = updatedCard.payload {
            payload.hasWatchedStamp.toggle()
            updatedCard.payload = .movieTicket(payload)
            onUpdateCard(updatedCard)
            inspectedItem = MovieRecordItem(id: updatedCard.id, card: updatedCard, payload: payload)
        }
    }

    private func toggleStubTear(for item: MovieRecordItem) {
        HapticManager.printerTear()
        var updatedCard = item.card
        if case .movieTicket(var payload) = updatedCard.payload {
            payload.isStubTorn.toggle()
            updatedCard.payload = .movieTicket(payload)
            onUpdateCard(updatedCard)
            inspectedItem = MovieRecordItem(id: updatedCard.id, card: updatedCard, payload: payload)
        }
    }

    private func updateRating(_ rating: Int, for item: MovieRecordItem) {
        HapticManager.cardTap()
        var updatedCard = item.card
        if case .movieTicket(var payload) = updatedCard.payload {
            payload.rating = rating
            updatedCard.payload = .movieTicket(payload)
            onUpdateCard(updatedCard)
            inspectedItem = MovieRecordItem(id: updatedCard.id, card: updatedCard, payload: payload)
        }
    }
}

private struct MovieStubQuickInspectSheet: View {
    let item: MovieRecordItem
    let onToggleStamp: () -> Void
    let onToggleStubTear: () -> Void
    let onUpdateRating: (Int) -> Void
    let onReplayPrint: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 16) {
            MovieTicketFrontView(card: item.card, payload: item.payload)
                .padding(.horizontal, 20)
                .padding(.top, 16)

            // Rating Row
            HStack(spacing: 10) {
                Text("观影评分")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { star in
                        Button {
                            onUpdateRating(item.payload.rating == star ? 0 : star)
                        } label: {
                            Image(systemName: star <= item.payload.rating ? "star.fill" : "star")
                                .font(.system(size: 18))
                                .foregroundStyle(star <= item.payload.rating ? palette.accentGold : palette.tertiaryText)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 22)

            // Actions
            HStack(spacing: 10) {
                Button {
                    onToggleStamp()
                } label: {
                    Label(
                        item.payload.hasWatchedStamp ? "移除观影戳" : "加盖观影戳",
                        systemImage: item.payload.hasWatchedStamp ? "seal" : "seal.fill"
                    )
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(palette.surfaceStrong, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.border, lineWidth: 0.8))
                }

                Button {
                    onToggleStubTear()
                } label: {
                    Label(
                        item.payload.isStubTorn ? "复原副券" : "撕离副券",
                        systemImage: "scissors"
                    )
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(palette.surfaceStrong, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.border, lineWidth: 0.8))
                }
            }
            .padding(.horizontal, 20)

            Button {
                onReplayPrint()
            } label: {
                Label("重播热敏打印机出票动画", systemImage: "printer.dotmatrix.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.primaryButtonFg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(palette.primaryButtonBg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .padding(.horizontal, 20)

            Spacer()

            Button("完成") {
                dismiss()
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(palette.secondaryText)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.sheetBackground.ignoresSafeArea())
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}
