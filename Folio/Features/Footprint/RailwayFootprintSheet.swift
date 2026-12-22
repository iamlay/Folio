import SwiftUI

struct RailwayFootprintSheet: View {
    let cards: [FolioCard]
    var onUpdateCard: (FolioCard) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var selectedYear: Int? = nil
    @State private var activeTab: FootprintTab = .postmarks
    @State private var inspectedStamp: PostmarkStampItem? = nil
    @State private var inspectedTrip: TrainTripRecord? = nil
    @State private var showPosterSheet = false

    private enum FootprintTab: String, CaseIterable, Identifiable {
        case postmarks = "纪念邮戳墙"
        case timeline = "行程时间轴"
        case cities = "城市足迹"

        var id: String { rawValue }
        var title: String { L10n.tr(rawValue) }
    }

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var stats: RailwayFootprintStats {
        RailwayFootprintStats.build(from: cards, selectedYear: selectedYear)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        palette.canvasTop,
                        palette.canvasBottom
                    ],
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
                            case .postmarks:
                                postmarkWallSection
                            case .timeline:
                                timelineSection
                            case .cities:
                                cityRankingSection
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 104)
                    }

                    // Bottom Floating Poster CTA
                    VStack {
                        Spacer()
                        Button {
                            HapticManager.cardTap()
                            showPosterSheet = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "photo.artframe")
                                    .font(.system(size: 15, weight: .semibold))
                                Text("生成足迹收藏海报")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(palette.primaryButtonFg)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: palette.isLight
                                        ? [
                                            Color(red: 0.125, green: 0.184, blue: 0.224),
                                            Color(red: 0.180, green: 0.255, blue: 0.310)
                                        ]
                                        : [
                                            Color(red: 0.72, green: 0.88, blue: 1.0),
                                            Color.white
                                        ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                            .shadow(color: palette.pocketShadow, radius: 14, y: 8)
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 18)
                    }
                }
            }
            .navigationTitle("铁路足迹与邮戳")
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
            .sheet(isPresented: $showPosterSheet) {
                FootprintPosterPreviewSheet(stats: stats)
            }
            .sheet(item: $inspectedStamp) { stamp in
                PostmarkDetailSheet(stamp: stamp)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $inspectedTrip) { trip in
                TripQuickPreviewSheet(
                    trip: trip,
                    onTogglePostmark: {
                        togglePostmark(for: trip)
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
            Image(systemName: "tram.fill")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(palette.tertiaryText)
            Text("还没有火车票足迹")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText)
            Text("添加一张电子火车票后，这里会自动生成你的年度时间轴、城市统计与到达纪念邮戳墙。")
                .font(.system(size: 13))
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
        }
    }

    private var yearFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                yearCapsule(title: "全部年份", isSelected: selectedYear == nil) {
                    selectedYear = nil
                }
                ForEach(stats.availableYears, id: \.self) { year in
                    yearCapsule(title: "\(year) 年", isSelected: selectedYear == year) {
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
                title: L10n.tr("收藏车票"),
                value: L10n.fmt("%lld 张", stats.tripCount),
                icon: "ticket.fill",
                tint: palette.accentBlue
            )
            metricCard(
                title: L10n.tr("打卡城市"),
                value: L10n.fmt("%lld 座", stats.cityCount),
                icon: "mappin.and.ellipse",
                tint: palette.accentMint
            )
            metricCard(
                title: L10n.tr("已集邮戳"),
                value: L10n.fmt("%lld 枚", stats.postmarkCount),
                icon: "seal.fill",
                tint: palette.accentCrimson
            )
            metricCard(
                title: L10n.tr("累计票面"),
                value: stats.formattedTotalSpend,
                icon: "yensign.circle.fill",
                tint: palette.accentGold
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
            ForEach(FootprintTab.allCases) { tab in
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

    private var postmarkWallSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !stats.unstampedTrips.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("还有 \(stats.unstampedTrips.count) 张车票未加盖到达邮戳")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("补盖后将在票面与邮戳墙同步点亮")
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

            if stats.postmarks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "seal")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(palette.tertiaryText)
                    Text("邮戳册等待你的第一枚印章")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.primaryText.opacity(0.86))
                    Text("在车票详情或上方点击「一键补盖」，即可点亮到达车站纪念邮戳。")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 42)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 16
                ) {
                    ForEach(stats.postmarks) { stamp in
                        Button {
                            HapticManager.cardTap()
                            inspectedStamp = stamp
                        } label: {
                            VStack(spacing: 8) {
                                ZStack(alignment: .topTrailing) {
                                    PostmarkBadgeView(stamp: stamp, diameter: 86, isLightCanvas: palette.isLight)
                                        .rotationEffect(.degrees(stamp.tiltDegrees))

                                    if stamp.visitCount > 1 {
                                        Text("×\(stamp.visitCount)")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(stamp.inkStyle.color, in: Capsule())
                                            .offset(x: 4, y: -2)
                                    }
                                }
                                Text(stamp.city)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(palette.primaryText.opacity(0.84))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(palette.border, lineWidth: 0.7)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(stats.monthlyGroups) { group in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(group.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryText.opacity(0.9))
                        Spacer()
                        Text("\(group.trips.count) 次行程")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                    }

                    VStack(spacing: 10) {
                        ForEach(group.trips) { trip in
                            Button {
                                HapticManager.cardTap()
                                inspectedTrip = trip
                            } label: {
                                HStack(spacing: 12) {
                                    // Track indicator
                                    VStack(spacing: 3) {
                                        Circle()
                                            .fill(palette.accentBlue)
                                            .frame(width: 8, height: 8)
                                        Rectangle()
                                            .fill(palette.border)
                                            .frame(width: 1.5, height: 24)
                                        Circle()
                                            .strokeBorder(palette.accentMint, lineWidth: 2)
                                            .frame(width: 8, height: 8)
                                    }

                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 6) {
                                            Text("\(trip.payload.departureStation) → \(trip.payload.arrivalStation)")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(palette.primaryText)
                                            Text(trip.payload.trainNumber)
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundStyle(palette.accentBlue)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(palette.accentBlue.opacity(0.14), in: Capsule())
                                        }

                                        HStack(spacing: 8) {
                                            Text("\(trip.payload.formattedDate) \(trip.payload.formattedTime)")
                                            Text("·")
                                            Text(trip.payload.seatClass)
                                            if trip.payload.hasPostmark {
                                                Image(systemName: "seal.fill")
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(palette.accentCrimson)
                                            }
                                        }
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(palette.secondaryText)
                                    }

                                    Spacer()

                                    Text(trip.payload.formattedPrice)
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundStyle(palette.primaryText.opacity(0.9))
                                }
                                .padding(14)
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

    private var cityRankingSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // City Badges
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("打卡城市排行（共 \(stats.cityCount) 座城市 · \(stats.stationCount) 个车站）")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText.opacity(0.85))
                    Spacer()
                }

                VStack(spacing: 8) {
                    ForEach(Array(stats.citySummaries.enumerated()), id: \.element.id) { index, city in
                        HStack(spacing: 12) {
                            Text(String(format: "%02d", index + 1))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(index < 3 ? palette.accentGold : palette.tertiaryText)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(city.city)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(palette.primaryText)
                                Text(city.stations.joined(separator: " · "))
                                    .font(.system(size: 11))
                                    .foregroundStyle(palette.secondaryText)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text("\(city.visitCount) 次停靠")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(palette.accentMint)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.accentMint.opacity(0.14), in: Capsule())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            // Train type breakdown
            if !stats.trainTypeSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("列车类型分布")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText.opacity(0.85))

                    VStack(spacing: 10) {
                        ForEach(stats.trainTypeSummaries) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.label)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(palette.primaryText.opacity(0.88))
                                    Spacer()
                                    Text("\(item.count) 次 (\(Int(round(item.ratio * 100)))%)")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(palette.secondaryText)
                                }

                                GeometryReader { proxy in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(palette.surfaceStrong)
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        palette.accentBlue,
                                                        palette.accentMint
                                                    ],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: max(12, proxy.size.width * item.ratio))
                                    }
                                }
                                .frame(height: 7)
                            }
                        }
                    }
                    .padding(14)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }

    // MARK: - Actions

    private func stampAllUnstamped() {
        HapticManager.stampImpact()
        for trip in stats.unstampedTrips {
            var updatedCard = trip.card
            if case .trainTicket(var payload) = updatedCard.payload {
                payload.hasPostmark = true
                updatedCard.payload = .trainTicket(payload)
                onUpdateCard(updatedCard)
            }
        }
    }

    private func togglePostmark(for trip: TrainTripRecord) {
        HapticManager.stampImpact()
        var updatedCard = trip.card
        if case .trainTicket(var payload) = updatedCard.payload {
            payload.hasPostmark.toggle()
            updatedCard.payload = .trainTicket(payload)
            onUpdateCard(updatedCard)
            inspectedTrip = TrainTripRecord(id: updatedCard.id, card: updatedCard, payload: payload)
        }
    }
}

// MARK: - Supporting Sheets

private struct PostmarkDetailSheet: View {
    let stamp: PostmarkStampItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 18) {
            PostmarkBadgeView(stamp: stamp, diameter: 124, isLightCanvas: palette.isLight)
                .rotationEffect(.degrees(stamp.tiltDegrees))
                .padding(.top, 12)

            VStack(spacing: 6) {
                Text("\(stamp.station) · 到达纪念章")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                Text("所属城市：\(stamp.city) · 累计打卡 \(stamp.visitCount) 次")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondaryText)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("最近一次抵达")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                HStack {
                    Text("\(stamp.latestTrip.payload.departureStation) → \(stamp.latestTrip.payload.arrivalStation)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    Text("\(stamp.latestTrip.payload.trainNumber)次")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.accentBlue)
                }
                Text("\(stamp.latestTrip.payload.formattedDate) \(stamp.latestTrip.payload.formattedTime) · \(stamp.latestTrip.payload.seatClass)")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(14)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 0.8)
            )
            .padding(.horizontal, 20)

            Spacer()

            Button("关闭") {
                dismiss()
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(palette.primaryText.opacity(0.85))
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.sheetBackground.ignoresSafeArea())
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}

private struct TripQuickPreviewSheet: View {
    let trip: TrainTripRecord
    let onTogglePostmark: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 18) {
            TrainTicketFrontView(card: trip.card, payload: trip.payload)
                .padding(.horizontal, 20)
                .padding(.top, 16)

            Button {
                onTogglePostmark()
            } label: {
                Label(
                    trip.payload.hasPostmark ? "取消到达纪念邮戳" : "加盖到达纪念邮戳",
                    systemImage: trip.payload.hasPostmark ? "seal" : "seal.fill"
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.primaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(palette.surfaceStrong, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.border, lineWidth: 0.8)
                )
            }
            .padding(.horizontal, 20)

            Spacer()

            Button("完成") {
                dismiss()
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(palette.secondaryText)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.sheetBackground.ignoresSafeArea())
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}

struct FootprintPosterPreviewSheet: View {
    let stats: RailwayFootprintStats

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var store = FolioStoreManager.shared
    @State private var showPaywall = false
    @State private var selectedTheme: FootprintPosterTheme = .darkGallery
    @State private var selectedLayout: FootprintPosterLayout = .summaryPoster
    @State private var renderedImage: UIImage? = nil
    @State private var isRendering = false
    @State private var isSavingToPhotos = false
    @State private var saveSuccess = false
    @State private var saveErrorMessage: String? = nil

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var requiresProForCurrentPoster: Bool {
        !store.isProUnlocked && (selectedTheme != .darkGallery || selectedLayout == .ticketStrip)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                palette.sheetBackground
                    .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        // Style Controls
                        VStack(spacing: 10) {
                            Picker("海报版式", selection: $selectedLayout) {
                                ForEach(FootprintPosterLayout.allCases) { layout in
                                    Text(layout.displayName).tag(layout)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal, 20)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(FootprintPosterTheme.allCases) { theme in
                                        let isSelected = selectedTheme == theme
                                        Button {
                                            HapticManager.cardTap()
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                selectedTheme = theme
                                            }
                                        } label: {
                                            HStack(spacing: 5) {
                                                Circle()
                                                    .fill(
                                                        LinearGradient(
                                                            colors: theme.backgroundColors,
                                                            startPoint: .topLeading,
                                                            endPoint: .bottomTrailing
                                                        )
                                                    )
                                                    .frame(width: 11, height: 11)
                                                    .overlay(
                                                        Circle()
                                                            .strokeBorder(
                                                                isSelected
                                                                    ? palette.selectedPillFg.opacity(0.35)
                                                                    : palette.border,
                                                                lineWidth: 0.7
                                                            )
                                                    )
                                                Text(theme.displayName)
                                                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                                if theme != .darkGallery && !store.isProUnlocked {
                                                    Image(systemName: "crown.fill")
                                                        .font(.system(size: 9))
                                                        .foregroundStyle(isSelected ? .orange : palette.accentGold)
                                                }
                                            }
                                            .foregroundStyle(isSelected ? palette.selectedPillFg : palette.primaryText.opacity(0.84))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(isSelected ? palette.selectedPillBg : palette.surfaceStrong, in: Capsule())
                                        }
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }

                        // Live Poster Preview
                        FootprintPosterCanvasView(
                            stats: stats,
                            theme: selectedTheme,
                            layout: selectedLayout
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(palette.border, lineWidth: 1)
                        )
                        .shadow(color: palette.isLight ? Color.black.opacity(0.14) : Color.black.opacity(0.45), radius: 22, y: 12)
                        .scaleEffect(0.88)
                        .padding(.vertical, -20)

                        // Export Actions
                        if let renderedImage {
                            if requiresProForCurrentPoster {
                                Button {
                                    HapticManager.cardTap()
                                    showPaywall = true
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "crown.fill")
                                            .font(.system(size: 14, weight: .bold))
                                        Text("解锁 Foliot Pro 保存此风格海报")
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                    }
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.98, green: 0.86, blue: 0.60),
                                                Color(red: 0.92, green: 0.72, blue: 0.38)
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: Capsule()
                                    )
                                }
                                .padding(.horizontal, 24)
                            } else {
                                HStack(spacing: 12) {
                                    Button {
                                        Task { await savePosterToPhotos(renderedImage) }
                                    } label: {
                                        HStack(spacing: 7) {
                                            if isSavingToPhotos {
                                                ProgressView()
                                                    .tint(palette.primaryButtonFg)
                                                    .scaleEffect(0.85)
                                            } else {
                                                Image(systemName: saveSuccess ? "checkmark.circle.fill" : "square.and.arrow.down")
                                                    .font(.system(size: 15, weight: .semibold))
                                            }
                                            Text(saveSuccess ? "已保存到相册" : "保存到相册")
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                        }
                                        .foregroundStyle(saveSuccess ? Color.white : palette.primaryButtonFg)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(
                                            saveSuccess ? palette.accentMint : palette.primaryButtonBg,
                                            in: Capsule()
                                        )
                                    }
                                    .disabled(isSavingToPhotos)

                                    ShareLink(
                                        item: ExportablePosterImage(image: renderedImage),
                                        preview: SharePreview(
                                            stats.scopeTitle,
                                            image: Image(uiImage: renderedImage)
                                        )
                                    ) {
                                        HStack(spacing: 6) {
                                            Image(systemName: "square.and.arrow.up")
                                                .font(.system(size: 15, weight: .semibold))
                                            Text("分享")
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                        }
                                        .foregroundStyle(palette.primaryText)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 14)
                                        .background(palette.surfaceStrong, in: Capsule())
                                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        } else {
                            ProgressView("正在生成高清海报…")
                                .tint(palette.primaryText)
                                .padding(.vertical, 14)
                        }
                    }
                    .padding(.vertical, 14)
                }
            }
            .navigationTitle("收藏海报预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
            .preferredColorScheme(appearanceManager.effectiveColorScheme)
            .alert("无法保存海报", isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )) {
                Button("好的", role: .cancel) { saveErrorMessage = nil }
            } message: {
                Text(saveErrorMessage ?? "")
            }
            .task(id: "\(selectedTheme.rawValue)-\(selectedLayout.rawValue)-\(stats.tripCount)") {
                await regeneratePoster()
            }
            .sheet(isPresented: $showPaywall) {
                FolioProPaywallSheet(trigger: .posterThemes)
            }
        }
    }

    @MainActor
    private func regeneratePoster() async {
        isRendering = true
        saveSuccess = false
        defer { isRendering = false }
        renderedImage = FootprintPosterEngine.renderImage(
            stats: stats,
            theme: selectedTheme,
            layout: selectedLayout
        )
    }

    @MainActor
    private func savePosterToPhotos(_ image: UIImage) async {
        isSavingToPhotos = true
        defer { isSavingToPhotos = false }
        do {
            try await FootprintPosterEngine.saveToPhotoLibrary(image)
            HapticManager.success()
            withAnimation(.easeInOut(duration: 0.2)) {
                saveSuccess = true
            }
        } catch {
            HapticManager.cardTap()
            saveErrorMessage = error.localizedDescription
        }
    }
}
