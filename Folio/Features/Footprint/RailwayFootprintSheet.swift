import SwiftUI

struct RailwayFootprintSheet: View {
    let cards: [FolioCard]
    var onUpdateCard: (FolioCard) -> Void

    @Environment(\.dismiss) private var dismiss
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

    private var stats: RailwayFootprintStats {
        RailwayFootprintStats.build(from: cards, selectedYear: selectedYear)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.07, green: 0.08, blue: 0.12),
                        Color(red: 0.04, green: 0.04, blue: 0.06)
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
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.72, green: 0.88, blue: 1.0),
                                        Color.white
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                            .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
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
            .preferredColorScheme(.dark)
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
                .foregroundStyle(.white.opacity(0.45))
            Text("还没有火车票足迹")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("添加一张电子火车票后，这里会自动生成你的年度时间轴、城市统计与到达纪念邮戳墙。")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.58))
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
                .foregroundStyle(isSelected ? .black : .white.opacity(0.84))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? Color.white : Color.white.opacity(0.09), in: Capsule())
        }
    }

    private var overviewMetricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            metricCard(
                title: L10n.tr("收藏车票"),
                value: L10n.fmt("%lld 张", stats.tripCount),
                icon: "ticket.fill",
                tint: Color(red: 0.48, green: 0.78, blue: 1.0)
            )
            metricCard(
                title: L10n.tr("打卡城市"),
                value: L10n.fmt("%lld 座", stats.cityCount),
                icon: "mappin.and.ellipse",
                tint: Color(red: 0.48, green: 0.88, blue: 0.72)
            )
            metricCard(
                title: L10n.tr("已集邮戳"),
                value: L10n.fmt("%lld 枚", stats.postmarkCount),
                icon: "seal.fill",
                tint: Color(red: 0.94, green: 0.48, blue: 0.48)
            )
            metricCard(
                title: L10n.tr("累计票面"),
                value: stats.formattedTotalSpend,
                icon: "yensign.circle.fill",
                tint: Color(red: 0.96, green: 0.76, blue: 0.42)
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
                    .foregroundStyle(.white.opacity(0.62))
            }
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.11), lineWidth: 0.8)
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
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            isSelected ? Color.white.opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                        )
                }
            }
        }
        .padding(4)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.09), lineWidth: 0.8)
        )
    }

    private var postmarkWallSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !stats.unstampedTrips.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("还有 \(stats.unstampedTrips.count) 张车票未加盖到达邮戳")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("补盖后将在票面与邮戳墙同步点亮")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    Spacer()
                    Button("一键补盖") {
                        stampAllUnstamped()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(red: 0.96, green: 0.78, blue: 0.45), in: Capsule())
                }
                .padding(14)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                )
            }

            if stats.postmarks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "seal")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.white.opacity(0.42))
                    Text("邮戳册等待你的第一枚印章")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.84))
                    Text("在车票详情或上方点击「一键补盖」，即可点亮到达车站纪念邮戳。")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.52))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 42)
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                                    PostmarkBadgeView(stamp: stamp, diameter: 86)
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
                                    .foregroundStyle(.white.opacity(0.82))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(.white.opacity(0.09), lineWidth: 0.7)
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
                            .foregroundStyle(.white.opacity(0.9))
                        Spacer()
                        Text("\(group.trips.count) 次行程")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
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
                                            .fill(Color(red: 0.48, green: 0.78, blue: 1.0))
                                            .frame(width: 8, height: 8)
                                        Rectangle()
                                            .fill(.white.opacity(0.2))
                                            .frame(width: 1.5, height: 24)
                                        Circle()
                                            .strokeBorder(Color(red: 0.48, green: 0.88, blue: 0.72), lineWidth: 2)
                                            .frame(width: 8, height: 8)
                                    }

                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 6) {
                                            Text("\(trip.payload.departureStation) → \(trip.payload.arrivalStation)")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(.white)
                                            Text(trip.payload.trainNumber)
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundStyle(Color(red: 0.62, green: 0.86, blue: 1.0))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Color(red: 0.48, green: 0.78, blue: 1.0).opacity(0.16), in: Capsule())
                                        }

                                        HStack(spacing: 8) {
                                            Text("\(trip.payload.formattedDate) \(trip.payload.formattedTime)")
                                            Text("·")
                                            Text(trip.payload.seatClass)
                                            if trip.payload.hasPostmark {
                                                Image(systemName: "seal.fill")
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(Color(red: 0.94, green: 0.48, blue: 0.48))
                                            }
                                        }
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.white.opacity(0.58))
                                    }

                                    Spacer()

                                    Text(trip.payload.formattedPrice)
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.9))
                                }
                                .padding(14)
                                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(.white.opacity(0.1), lineWidth: 0.8)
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
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }

                VStack(spacing: 8) {
                    ForEach(Array(stats.citySummaries.enumerated()), id: \.element.id) { index, city in
                        HStack(spacing: 12) {
                            Text(String(format: "%02d", index + 1))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(index < 3 ? Color(red: 0.96, green: 0.78, blue: 0.45) : .white.opacity(0.45))
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(city.city)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text(city.stations.joined(separator: " · "))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text("\(city.visitCount) 次停靠")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.72))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color(red: 0.48, green: 0.88, blue: 0.72).opacity(0.14), in: Capsule())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            // Train type breakdown
            if !stats.trainTypeSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("列车类型分布")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))

                    VStack(spacing: 10) {
                        ForEach(stats.trainTypeSummaries) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.label)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.88))
                                    Spacer()
                                    Text("\(item.count) 次 (\(Int(round(item.ratio * 100)))%)")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.62))
                                }

                                GeometryReader { proxy in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(.white.opacity(0.1))
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.48, green: 0.78, blue: 1.0),
                                                        Color(red: 0.48, green: 0.88, blue: 0.72)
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
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

    var body: some View {
        VStack(spacing: 18) {
            PostmarkBadgeView(stamp: stamp, diameter: 124)
                .rotationEffect(.degrees(stamp.tiltDegrees))
                .padding(.top, 12)

            VStack(spacing: 6) {
                Text("\(stamp.station) · 到达纪念章")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("所属城市：\(stamp.city) · 累计打卡 \(stamp.visitCount) 次")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.65))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("最近一次抵达")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
                HStack {
                    Text("\(stamp.latestTrip.payload.departureStation) → \(stamp.latestTrip.payload.arrivalStation)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(stamp.latestTrip.payload.trainNumber)次")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.62, green: 0.86, blue: 1.0))
                }
                Text("\(stamp.latestTrip.payload.formattedDate) \(stamp.latestTrip.payload.formattedTime) · \(stamp.latestTrip.payload.seatClass)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(14)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 20)

            Spacer()

            Button("关闭") {
                dismiss()
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

private struct TripQuickPreviewSheet: View {
    let trip: TrainTripRecord
    let onTogglePostmark: () -> Void
    @Environment(\.dismiss) private var dismiss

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
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 20)

            Spacer()

            Button("完成") {
                dismiss()
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white.opacity(0.75))
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

struct FootprintPosterPreviewSheet: View {
    let stats: RailwayFootprintStats

    @Environment(\.dismiss) private var dismiss
    @State private var store = FolioStoreManager.shared
    @State private var showPaywall = false
    @State private var selectedTheme: FootprintPosterTheme = .darkGallery
    @State private var selectedLayout: FootprintPosterLayout = .summaryPoster
    @State private var renderedImage: UIImage? = nil
    @State private var isRendering = false
    @State private var isSavingToPhotos = false
    @State private var saveSuccess = false
    @State private var saveErrorMessage: String? = nil

    private var requiresProForCurrentPoster: Bool {
        !store.isProUnlocked && (selectedTheme != .darkGallery || selectedLayout == .ticketStrip)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.06, blue: 0.09)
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

                            HStack(spacing: 8) {
                                ForEach(FootprintPosterTheme.allCases) { theme in
                                    let isSelected = selectedTheme == theme
                                    Button {
                                        HapticManager.cardTap()
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            selectedTheme = theme
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text(theme.displayName)
                                                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                            if theme != .darkGallery && !store.isProUnlocked {
                                                Image(systemName: "crown.fill")
                                                    .font(.system(size: 9))
                                                    .foregroundStyle(isSelected ? .orange : Color(red: 0.96, green: 0.78, blue: 0.45))
                                            }
                                        }
                                        .foregroundStyle(isSelected ? .black : .white.opacity(0.82))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(isSelected ? Color.white : Color.white.opacity(0.09), in: Capsule())
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)

                        // Live Poster Preview
                        FootprintPosterCanvasView(
                            stats: stats,
                            theme: selectedTheme,
                            layout: selectedLayout
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 22, y: 12)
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
                                                    .tint(.black)
                                                    .scaleEffect(0.85)
                                            } else {
                                                Image(systemName: saveSuccess ? "checkmark.circle.fill" : "square.and.arrow.down")
                                                    .font(.system(size: 15, weight: .semibold))
                                            }
                                            Text(saveSuccess ? "已保存到相册" : "保存到相册")
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                        }
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(
                                            saveSuccess ? Color(red: 0.48, green: 0.88, blue: 0.72) : Color.white,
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
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 14)
                                        .background(.white.opacity(0.14), in: Capsule())
                                        .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 0.8))
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        } else {
                            ProgressView("正在生成高清海报…")
                                .tint(.white)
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
            .preferredColorScheme(.dark)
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
