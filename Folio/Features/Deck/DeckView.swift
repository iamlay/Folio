import SwiftUI

struct CardFrontRouterView: View {
    let card: FolioCard
    var tiltX: Double = 0
    var tiltY: Double = 0
    var motion: MotionManager? = nil
    var isCompact: Bool = false

    var body: some View {
        switch card.payload {
        case .giftCard(let payload):
            GiftCardFrontView(
                card: card,
                payload: payload,
                tiltX: tiltX,
                tiltY: tiltY,
                motion: motion,
                isCompact: isCompact
            )
        case .trainTicket(let payload):
            TrainTicketFrontView(
                card: card,
                payload: payload,
                tiltX: tiltX,
                tiltY: tiltY,
                motion: motion,
                isCompact: isCompact
            )
        }
    }
}

private enum FolioRootTab: String, CaseIterable, Identifiable {
    case wallet
    case gallery
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wallet: return L10n.tr("票夹")
        case .gallery: return L10n.tr("展馆")
        case .settings: return L10n.tr("设置")
        }
    }

    var systemImage: String {
        switch self {
        case .wallet: return "rectangle.stack.fill"
        case .gallery: return "sparkles.rectangle.stack.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct DeckView: View {
    let cards: [FolioCard]
    let trashedCards: [FolioCard]
    var isUsingCloudKit: Bool = false
    @Binding var incomingSharedImport: PendingSharedImport?
    @Binding var requestedCategory: CardCategory?
    var onCreateCard: (FolioCard) -> Void
    var onUpdateCard: (FolioCard) -> Void
    var onMoveToTrash: (FolioCard) -> Void
    var onRestoreCard: (FolioCard) -> Void
    var onPermanentDeleteCard: (FolioCard) -> Void
    var onEmptyTrash: () -> Void
    var onReplayOnboarding: () -> Void = {}

    @State private var activeTab: FolioRootTab = .wallet
    @State private var selectedCategory: CardCategory? = nil
    @State private var isSearchVisible = false
    @State private var searchText = ""
    @State private var selectedCardID: UUID? = nil
    @State private var isExpandedDeck = false
    @State private var deckCardWidth: CGFloat = 350
    @State private var showCreateSheet = false
    @State private var showFootprintSheet = false
    @State private var showTrashSheet = false
    @State private var pendingDeleteCard: FolioCard? = nil
    @State private var lastDeletedCard: FolioCard? = nil
    @State private var undoTask: Task<Void, Never>? = nil
    @Namespace private var cardNamespace
    @Namespace private var tabNamespace

    // MARK: - Derived Data

    private var filteredCards: [FolioCard] {
        let byCategory: [FolioCard] = {
            guard let selectedCategory else { return cards }
            return cards.filter { $0.category == selectedCategory }
        }()

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return byCategory }
        return byCategory.filter { card in
            if card.title.lowercased().contains(query)
                || card.subtitle.lowercased().contains(query)
                || card.notes.lowercased().contains(query) {
                return true
            }
            switch card.payload {
            case .giftCard(let p):
                return p.brandName.lowercased().contains(query)
                    || p.regionLabel.lowercased().contains(query)
                    || p.currencyCode.lowercased().contains(query)
            case .trainTicket(let p):
                return p.trainNumber.lowercased().contains(query)
                    || p.departureStation.lowercased().contains(query)
                    || p.arrivalStation.lowercased().contains(query)
                    || p.passengerName.lowercased().contains(query)
            }
        }
    }

    private var activeGiftCardSummary: String {
        var totalsByCurrency: [String: Decimal] = [:]
        for card in cards where card.status == .active {
            if case .giftCard(let p) = card.payload {
                let code = p.currencyCode.uppercased()
                totalsByCurrency[code, default: 0] += p.remainingAmount
            }
        }
        guard !totalsByCurrency.isEmpty else { return "¥0" }

        let orderedCodes = GiftCardCurrencyOption.all.map(\.code)
        let sortedKeys = totalsByCurrency.keys.sorted { a, b in
            let ia = orderedCodes.firstIndex(of: a) ?? Int.max
            let ib = orderedCodes.firstIndex(of: b) ?? Int.max
            return ia < ib
        }

        let formattedParts = sortedKeys.prefix(2).map { code in
            let sym = GiftCardCurrencyOption.symbol(for: code)
            let val = NSDecimalNumber(decimal: totalsByCurrency[code] ?? 0).stringValue
            return "\(sym)\(val)"
        }
        let joined = formattedParts.joined(separator: " · ")
        return sortedKeys.count > 2 ? "\(joined)…" : joined
    }

    private var giftCardCounts: (active: Int, total: Int) {
        let all = cards.filter { $0.category == .giftCard }
        let active = all.filter { $0.status == .active }.count
        return (active, all.count)
    }

    private var activeTicketCount: Int {
        cards.filter { $0.category == .trainTicket && $0.status == .active }.count
    }

    private var railwayStats: RailwayFootprintStats {
        RailwayFootprintStats.build(from: cards, selectedYear: nil)
    }

    private var selectedCard: FolioCard? {
        guard let selectedCardID else { return nil }
        return cards.first(where: { $0.id == selectedCardID })
    }

    private var compactStackSpacing: CGFloat {
        let cardHeight = deckCardWidth / 1.586
        return -max(108, cardHeight - 84)
    }

    private func categoryAccent(_ category: CardCategory) -> Color {
        switch category {
        case .giftCard: return Color(red: 0.45, green: 0.72, blue: 1.0)
        case .trainTicket: return Color(red: 0.48, green: 0.88, blue: 0.72)
        }
    }

    private func categoryMicroSummary(_ category: CardCategory) -> String {
        switch category {
        case .giftCard:
            return activeGiftCardSummary
        case .trainTicket:
            return L10n.fmt("待出行 %lld 张", activeTicketCount)
        }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.08, blue: 0.11),
                    Color(red: 0.04, green: 0.04, blue: 0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Active Tab Content
            Group {
                switch activeTab {
                case .wallet:
                    walletTabView
                case .gallery:
                    galleryTabView
                case .settings:
                    SettingsSheet(
                        allCards: cards + trashedCards,
                        activeCount: cards.count,
                        trashedCount: trashedCards.count,
                        isUsingCloudKit: isUsingCloudKit,
                        isEmbeddedInTab: true,
                        onOpenTrash: {
                            showTrashSheet = true
                        },
                        onReplayOnboarding: onReplayOnboarding
                    )
                }
            }
            .scaleEffect(selectedCardID == nil ? 1 : 0.96)
            .allowsHitTesting(selectedCardID == nil)
            .animation(FolioMotion.heroSpring, value: selectedCardID)

            // Floating Liquid Glass 3-Tab Bar
            if selectedCardID == nil {
                VStack {
                    Spacer()
                    floatingLiquidTabBar
                        .padding(.horizontal, 26)
                        .padding(.bottom, 10)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(8)
            }

            // Hero Detail Overlay
            if let card = selectedCard {
                let cardBinding = Binding<FolioCard>(
                    get: { cards.first(where: { $0.id == card.id }) ?? card },
                    set: { updated in onUpdateCard(updated) }
                )
                let allTickets: [PrintableTicketItem] = cards.compactMap { item in
                    guard case .trainTicket(let payload) = item.payload else { return nil }
                    return PrintableTicketItem(id: item.id, card: item, payload: payload)
                }
                CardDetailOverlay(
                    card: cardBinding,
                    allTickets: allTickets,
                    namespace: cardNamespace,
                    onUpdate: onUpdateCard,
                    onDelete: { deleted in
                        moveCardToTrashWithUndo(deleted)
                        withAnimation(FolioMotion.heroSpring) {
                            selectedCardID = nil
                        }
                    },
                    onDismiss: {
                        withAnimation(FolioMotion.heroSpring) {
                            selectedCardID = nil
                        }
                    }
                )
                .zIndex(10)
            }

            // Bottom Undo Toast (sits cleanly above floating TabBar)
            if let lastDeletedCard {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Text("已移入废纸篓（\(lastDeletedCard.title)）")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Button("撤销") {
                            undoLastDelete()
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(red: 0.48, green: 0.78, blue: 1.0))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 86)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: requestedCategory) { _, newCategory in
            guard let newCategory else { return }
            withAnimation(FolioMotion.deckSpring) {
                activeTab = .wallet
                selectedCategory = newCategory
            }
            requestedCategory = nil
        }
        .sheet(isPresented: $showCreateSheet) {
            CardEditorSheet(
                initialCategory: selectedCategory,
                onSave: { newCard in
                    withAnimation(FolioMotion.deckSpring) {
                        onCreateCard(newCard)
                    }
                }
            )
        }
        .sheet(item: $incomingSharedImport) { sharedItem in
            CardEditorSheet(
                initialImport: sharedItem,
                onSave: { newCard in
                    withAnimation(FolioMotion.deckSpring) {
                        onCreateCard(newCard)
                    }
                }
            )
        }
        .sheet(isPresented: $showFootprintSheet) {
            RailwayFootprintSheet(
                cards: cards,
                onUpdateCard: onUpdateCard
            )
        }
        .sheet(isPresented: $showTrashSheet) {
            TrashSheet(
                trashedCards: trashedCards,
                onRestore: onRestoreCard,
                onPermanentDelete: onPermanentDeleteCard,
                onEmptyTrash: onEmptyTrash
            )
        }
        .confirmationDialog(
            "将「\(pendingDeleteCard?.title ?? "")」移入废纸篓？",
            isPresented: Binding(
                get: { pendingDeleteCard != nil },
                set: { if !$0 { pendingDeleteCard = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("移入废纸篓", role: .destructive) {
                if let card = pendingDeleteCard {
                    moveCardToTrashWithUndo(card)
                }
                pendingDeleteCard = nil
            }
            Button("取消", role: .cancel) {
                pendingDeleteCard = nil
            }
        } message: {
            Text("卡片将在废纸篓保留 30 天，期间随时可以恢复。")
        }
    }

    // MARK: - Floating Liquid Glass Tab Bar

    private var floatingLiquidTabBar: some View {
        HStack(spacing: 4) {
            ForEach(FolioRootTab.allCases) { tab in
                let isSelected = activeTab == tab
                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        activeTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                            if tab == .settings && !trashedCards.isEmpty && !isSelected {
                                Circle()
                                    .fill(Color.red.opacity(0.9))
                                    .frame(width: 6, height: 6)
                                    .offset(x: 3, y: -2)
                            }
                        }
                        Text(tab.title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(isSelected ? .black : .white.opacity(0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white)
                                .matchedGeometryEffect(id: "ActiveTabPill", in: tabNamespace)
                                .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.42), radius: 22, y: 10)
    }

    // MARK: - Tab 1: Wallet (Zero-Clutter Header + Horizontal Folder Shelf + Safe Deck)

    private var walletTabView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Ultra-Minimal Header (Title + Search + Add only!)
                HStack(alignment: .center) {
                    Text("票夹")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Spacer()

                    HStack(spacing: 10) {
                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                isSearchVisible.toggle()
                                if !isSearchVisible { searchText = "" }
                            }
                        } label: {
                            Image(systemName: isSearchVisible ? "xmark" : "magnifyingglass")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(width: 40, height: 40)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                        }
                        .accessibilityLabel(isSearchVisible ? "关闭搜索" : "搜索票卡")

                        Button {
                            HapticManager.cardTap()
                            showCreateSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(width: 40, height: 40)
                                .background(Color.white, in: Circle())
                        }
                        .accessibilityLabel("添加新卡片")
                    }
                }
                .padding(.horizontal, 20)

                if isSearchVisible {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
                        TextField("搜索品牌、车站、车次或备注…", text: $searchText)
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    )
                    .padding(.horizontal, 20)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // Horizontal Mini-Folder Shelf
                horizontalFolderShelf

                // Section Title + Stack/Expand Toggle
                HStack {
                    Text(selectedCategory?.displayName ?? L10n.tr("全部藏品"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.68))

                    Spacer()

                    Button {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            isExpandedDeck.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isExpandedDeck ? "rectangle.stack.fill" : "square.grid.2x2")
                                .font(.system(size: 11, weight: .semibold))
                            Text(isExpandedDeck ? "安全叠放" : "展开全部")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(.white.opacity(0.84))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)

                // Safe-Header Card Deck
                cardStackArea
                    .padding(.horizontal, 20)
            }
            .padding(.top, 14)
            .padding(.bottom, 128)
        }
    }

    private var horizontalFolderShelf: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                MiniFolderShelfTile(
                    title: L10n.tr("全部"),
                    subtitle: L10n.fmt("%lld 张藏品", cards.count),
                    count: cards.count,
                    accent: .white,
                    badgeTag: "ALL",
                    isSelected: selectedCategory == nil
                ) {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        selectedCategory = nil
                    }
                }

                ForEach(CardCategory.allCases) { category in
                    let count = cards.filter { $0.category == category }.count
                    MiniFolderShelfTile(
                        title: category.displayName,
                        subtitle: categoryMicroSummary(category),
                        count: count,
                        accent: categoryAccent(category),
                        badgeTag: nil,
                        isSelected: selectedCategory == category
                    ) {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            selectedCategory = category
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var cardStackArea: some View {
        let items = filteredCards
        return Group {
            if items.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: searchText.isEmpty ? "rectangle.stack.badge.plus" : "magnifyingglass")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                    Text(searchText.isEmpty ? "卡册还是空的" : "没有找到匹配的票卡")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Text(searchText.isEmpty ? "点击右上角 + 添加你的第一张礼品卡或火车票" : "试试更换关键词或切换其他分类")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 64)
            } else {
                VStack(spacing: isExpandedDeck ? 16 : compactStackSpacing) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, card in
                        let isSelected = selectedCardID == card.id
                        let isLastCard = idx == items.count - 1

                        ZStack {
                            Color.clear
                                .aspectRatio(1.586, contentMode: .fit)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)

                            if !isSelected {
                                CardFrontRouterView(
                                    card: card,
                                    isCompact: !isExpandedDeck && !isLastCard
                                )
                                .matchedGeometryEffect(id: card.id, in: cardNamespace)
                                .onTapGesture {
                                    HapticManager.cardTap()
                                    withAnimation(FolioMotion.heroSpring) {
                                        selectedCardID = card.id
                                    }
                                }
                                .contextMenu {
                                    Button {
                                        HapticManager.cardTap()
                                        withAnimation(FolioMotion.heroSpring) {
                                            selectedCardID = card.id
                                        }
                                    } label: {
                                        Label("查看详情", systemImage: "rectangle.portrait")
                                    }

                                    Button {
                                        HapticManager.stampImpact()
                                        var updated = card
                                        if updated.status == .used {
                                            updated.status = .active
                                            updated.redeemedDate = nil
                                        } else {
                                            updated.status = .used
                                            updated.redeemedDate = Date()
                                        }
                                        withAnimation(FolioMotion.deckSpring) {
                                            onUpdateCard(updated)
                                        }
                                    } label: {
                                        Label(
                                            card.status == .used ? "恢复为待使用" : "标记为已使用",
                                            systemImage: card.status == .used ? "arrow.uturn.backward.circle" : "checkmark.seal"
                                        )
                                    }

                                    Divider()

                                    Button(role: .destructive) {
                                        HapticManager.cardTap()
                                        pendingDeleteCard = card
                                    } label: {
                                        Label("删除卡片", systemImage: "trash")
                                    }
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(card.title)，\(card.subtitle)，\(card.status.displayName)")
                                .accessibilityHint("轻点展开并查看卡片详情")
                            }
                        }
                        .zIndex(Double(idx))
                    }
                }
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { newWidth in
                    if newWidth > 0 {
                        deckCardWidth = newWidth
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, isExpandedDeck ? 20 : 120)
            }
        }
    }

    // MARK: - Tab 2: Collection Gallery (Footprints, Stamps, Asset Stats & Future Exhibitions)

    private var galleryTabView: some View {
        let stats = railwayStats
        let year = Calendar.current.component(.year, from: Date())
        let giftCounts = giftCardCounts
        let activeRatio: Double = giftCounts.total > 0
            ? Double(giftCounts.active) / Double(giftCounts.total)
            : 0

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center) {
                    Text("藏品展馆")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Spacer()

                    Text("\(year) 年度")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.82))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.10), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
                }

                // Module 1: Railway Footprint & Postmark Wall
                Button {
                    HapticManager.cardTap()
                    showFootprintSheet = true
                } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Image(systemName: "seal.fill")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.72))
                                    Text("铁路足迹与纪念邮戳")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.72))
                                }
                                Text("\(stats.stationCount) 座车站 · \(stats.tripCount) 次行程")
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                            HStack(spacing: 4) {
                                Text("查看展馆")
                                    .font(.system(size: 12, weight: .semibold))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.white.opacity(0.10), in: Capsule())
                        }

                        // Mini Postmark Preview Banner
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(stats.cityCount) 座城市 · \(stats.postmarkCount) 枚到达邮戳")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.82))
                                Text("总票面支出 \(stats.formattedTotalSpend) · 支持生成纪念海报")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.52))
                            }
                            Spacer()
                            HStack(spacing: -8) {
                                ForEach(stats.postmarks.prefix(2)) { stamp in
                                    VStack(spacing: 1) {
                                        Text(stamp.station)
                                            .font(.system(size: 8.5, weight: .bold))
                                            .lineLimit(1)
                                        Text(stamp.latestDateText.suffix(5))
                                            .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                                    }
                                    .foregroundStyle(stamp.inkStyle.color)
                                    .frame(width: 48, height: 48)
                                    .background(stamp.inkStyle.color.opacity(0.12), in: Circle())
                                    .overlay(Circle().strokeBorder(stamp.inkStyle.color.opacity(0.65), lineWidth: 1.4))
                                    .rotationEffect(.degrees(stamp.tiltDegrees))
                                }
                            }
                        }
                        .padding(14)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.09, green: 0.14, blue: 0.21),
                                    Color(red: 0.06, green: 0.08, blue: 0.13)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(.white.opacity(0.10), lineWidth: 0.8)
                        )
                    }
                    .padding(18)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)

                // Module 2: Gift Card Assets Overview
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "giftcard.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color(red: 0.45, green: 0.72, blue: 1.0))
                            Text("礼品卡资产概览")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color(red: 0.45, green: 0.72, blue: 1.0))
                        }
                        Spacer()
                        Text("\(giftCounts.active) 张待用 / 共 \(giftCounts.total) 张")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    Text(activeGiftCardSummary)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(.white.opacity(0.10))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.45, green: 0.72, blue: 1.0),
                                            Color(red: 0.78, green: 0.45, blue: 0.88)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(12, geo.size.width * activeRatio))
                        }
                    }
                    .frame(height: 8)
                }
                .padding(18)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                )

                // Module 3: Extensible Future Exhibition Slot (Movies / Concerts)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(red: 0.96, green: 0.78, blue: 0.45))
                        Text("更多藏品展馆扩展位")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(red: 0.96, green: 0.78, blue: 0.45))
                    }
                    Text("观影海报墙 · 演出纪念馆")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                    Text("未来新增电影票、演出票或登机牌后，各品类的海报墙与年度数据展馆都将统一汇聚在此，保持「票夹」首页始终纯粹清爽。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineSpacing(3)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 128)
        }
    }

    // MARK: - Trash & Undo Helpers

    private func moveCardToTrashWithUndo(_ card: FolioCard) {
        HapticManager.stampImpact()
        undoTask?.cancel()
        withAnimation(FolioMotion.deckSpring) {
            onMoveToTrash(card)
            lastDeletedCard = card
        }
        undoTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                lastDeletedCard = nil
            }
        }
    }

    private func undoLastDelete() {
        guard let card = lastDeletedCard else { return }
        undoTask?.cancel()
        HapticManager.success()
        withAnimation(FolioMotion.deckSpring) {
            onRestoreCard(card)
            lastDeletedCard = nil
        }
    }
}

// MARK: - Plan C Horizontal Mini-Folder Shelf Tile

private struct MiniFolderShelfTile: View {
    let title: String
    let subtitle: String
    let count: Int
    let accent: Color
    let badgeTag: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    if let badgeTag {
                        Text(badgeTag)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? .black.opacity(0.6) : .white.opacity(0.55))
                    } else {
                        Circle()
                            .fill(accent)
                            .frame(width: 9, height: 9)
                    }
                    Spacer()
                    Text("\(count)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? .black.opacity(0.6) : .white.opacity(0.52))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? .black : .white)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(isSelected ? .black.opacity(0.62) : .white.opacity(0.55))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(width: 112, alignment: .leading)
            .background(
                isSelected ? Color.white : Color.white.opacity(0.065),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Color.white : Color.white.opacity(0.11), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }
}
