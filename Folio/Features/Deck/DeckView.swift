import SwiftUI

struct CardFrontRouterView: View, Equatable {
    let card: FolioCard
    var tiltX: Double = 0
    var tiltY: Double = 0
    var motion: MotionManager? = nil
    var isCompact: Bool = false

    static func == (lhs: CardFrontRouterView, rhs: CardFrontRouterView) -> Bool {
        lhs.card == rhs.card
            && lhs.tiltX == rhs.tiltX
            && lhs.tiltY == rhs.tiltY
            && lhs.isCompact == rhs.isCompact
            && lhs.motion === rhs.motion
    }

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
        case .movieTicket(let payload):
            MovieTicketFrontView(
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

    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared

    @State private var activeFolder: CardCategory? = nil
    @State private var isSearchVisible = false
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @State private var selectedCardID: UUID? = nil
    @State private var selectedCardHeroID: String? = nil
    @State private var cardPresentationID = UUID()
    @State private var isExpandedDeck = false
    @State private var containerWidth: CGFloat = 390
    @State private var deckCardWidth: CGFloat = 350
    @State private var folderDragOffset: CGFloat = 0
    @State private var isInteractiveEdgePop = false
    @State private var createInitialCategory: CardCategory? = nil
    @State private var showCreateSheet = false
    @State private var showFootprintSheet = false
    @State private var showMovieWallSheet = false
    @State private var printingMovieQueue: [MovieRecordItem] = []
    @State private var printingSessionID = UUID()
    @State private var showTrashSheet = false
    @State private var showSettingsSheet = false
    @State private var pendingDeleteCard: FolioCard? = nil
    @State private var lastDeletedCard: FolioCard? = nil
    @State private var undoTask: Task<Void, Never>? = nil
    @Namespace private var cardNamespace

    private let folderNavSpring = Animation.spring(response: 0.36, dampingFraction: 0.90, blendDuration: 0.08)

    private var folderDragProgress: CGFloat {
        guard activeFolder != nil, containerWidth > 0 else { return 0 }
        return min(1, max(0, folderDragOffset / containerWidth))
    }

    // MARK: - Derived Data

    private var trimmedSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var isShowingSearchResults: Bool {
        isSearchVisible && !trimmedSearchQuery.isEmpty
    }

    private var searchResultCards: [FolioCard] {
        let query = trimmedSearchQuery
        guard !query.isEmpty else { return [] }
        return cards.filter { card in
            if card.title.lowercased().contains(query)
                || card.subtitle.lowercased().contains(query)
                || card.notes.lowercased().contains(query)
                || card.category.displayName.lowercased().contains(query) {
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
            case .movieTicket(let p):
                return p.movieTitle.lowercased().contains(query)
                    || p.originalTitle.lowercased().contains(query)
                    || p.cinemaName.lowercased().contains(query)
                    || p.hallName.lowercased().contains(query)
                    || p.seatLabel.lowercased().contains(query)
                    || p.formatLabel.lowercased().contains(query)
                    || p.channel.lowercased().contains(query)
            }
        }
    }

    private var upcomingHighlightCards: [FolioCard] {
        let activeScheduled = cards
            .filter { ($0.category == .trainTicket || $0.category == .movieTicket) && $0.status == .active }
            .sorted { lhs, rhs in
                eventDate(for: lhs) < eventDate(for: rhs)
            }
        let activeGifts = cards
            .filter { $0.category == .giftCard && $0.status == .active }
            .sorted { $0.isFavorite && !$1.isFavorite }
        return activeScheduled + activeGifts
    }

    private func eventDate(for card: FolioCard) -> Date {
        switch card.payload {
        case .trainTicket(let p): return p.departureTime
        case .movieTicket(let p): return p.showtime
        case .giftCard: return card.issuedDate
        }
    }

    private func cards(in category: CardCategory) -> [FolioCard] {
        cards.filter { $0.category == category }
    }

    private var activeGiftCardSummaryTitle: String {
        let currencies = Set(cards.compactMap { card -> String? in
            guard card.status == .active, case .giftCard(let p) = card.payload else { return nil }
            return p.currencyCode.uppercased()
        })
        if currencies.count <= 1, let only = currencies.first {
            return L10n.fmt("待用礼品卡 (%@)", only)
        }
        return L10n.fmt("待用礼品卡 (%lld种币种)", currencies.count)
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

    private var activeTicketCount: Int {
        cards.filter { $0.category == .trainTicket && $0.status == .active }.count
    }

    private var activeMovieCount: Int {
        cards.filter { $0.category == .movieTicket && $0.status == .active }.count
    }

    private var totalMovieCount: Int {
        cards.filter { $0.category == .movieTicket }.count
    }

    private var movieCinemaCount: Int {
        var cinemas = Set<String>()
        for card in cards {
            guard case .movieTicket(let payload) = card.payload else { continue }
            let name = payload.cinemaName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { cinemas.insert(name) }
        }
        return cinemas.count
    }

    private var railwayStationCount: Int {
        var stations = Set<String>()
        for card in cards {
            guard case .trainTicket(let payload) = card.payload else { continue }
            let dep = payload.departureStation.trimmingCharacters(in: .whitespacesAndNewlines)
            let arr = payload.arrivalStation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !dep.isEmpty { stations.insert(dep) }
            if !arr.isEmpty { stations.insert(arr) }
        }
        return stations.count
    }

    private var selectedCard: FolioCard? {
        guard let selectedCardID else { return nil }
        return cards.first(where: { $0.id == selectedCardID })
    }

    private var compactStackSpacing: CGFloat {
        let cardHeight = deckCardWidth / 1.586
        return -max(108, cardHeight - 84)
    }

    private func folderSummaryLine(for category: CardCategory) -> String {
        switch category {
        case .giftCard:
            return L10n.fmt("待用 %@", activeGiftCardSummary)
        case .trainTicket:
            if activeTicketCount > 0 {
                return L10n.fmt("待出行 %lld · 足迹馆", activeTicketCount)
            }
            return L10n.fmt("%lld 站足迹 · 邮戳墙", railwayStationCount)
        case .movieTicket:
            if activeMovieCount > 0 {
                return L10n.fmt("待观影 %lld · 票根墙", activeMovieCount)
            }
            return L10n.fmt("%lld 部影片 · 票根墙", totalMovieCount)
        }
    }

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private func folderAccentColor(for category: CardCategory) -> Color {
        switch category {
        case .giftCard:
            return palette.accentBlue
        case .trainTicket:
            return palette.accentMint
        case .movieTicket:
            return palette.accentCrimson
        }
    }

    // MARK: - Body

    private var walletBackground: some View {
        LinearGradient(
            colors: [
                palette.canvasTop,
                palette.canvasBottom
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    var body: some View {
        let isFolderOpen = activeFolder != nil
        let homeScale: CGFloat = isFolderOpen ? (0.94 + 0.06 * folderDragProgress) : 1.0
        let homeOffsetX: CGFloat = isFolderOpen ? (-24 * (1 - folderDragProgress)) : 0
        let homeDimOpacity: Double = isFolderOpen ? (0.45 * Double(1 - folderDragProgress)) : 0

        ZStack {
            walletBackground

            // Base layer: Keep home overview mounted so scroll & carousel state never jank on return
            homeFolderOverview
                .scaleEffect(homeScale)
                .offset(x: homeOffsetX)
                .overlay {
                    (palette.isLight ? Color(red: 0.125, green: 0.184, blue: 0.224) : Color.black)
                        .opacity(palette.isLight ? homeDimOpacity * 0.35 : homeDimOpacity)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
                .allowsHitTesting(!isFolderOpen && selectedCardID == nil)
                .animation(isInteractiveEdgePop ? nil : folderNavSpring, value: activeFolder)
                .zIndex(0)

            // Pushed Folder Detail Layer with opaque Wallet background & native edge-swipe back
            if let folder = activeFolder {
                ZStack {
                    walletBackground
                    folderDetailView(for: folder)
                }
                .overlay(alignment: .leading) {
                    Color.clear
                        .frame(width: 26)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                                .onChanged { value in
                                    guard selectedCardID == nil else { return }
                                    if !isInteractiveEdgePop {
                                        guard value.translation.width > abs(value.translation.height) else { return }
                                        isInteractiveEdgePop = true
                                    }
                                    folderDragOffset = max(0, value.translation.width)
                                }
                                .onEnded { value in
                                    guard isInteractiveEdgePop else { return }
                                    isInteractiveEdgePop = false
                                    let shouldPop = value.translation.width > 88
                                        || value.predictedEndTranslation.width > 180
                                    if shouldPop {
                                        HapticManager.cardTap()
                                        withAnimation(folderNavSpring) {
                                            activeFolder = nil
                                            folderDragOffset = 0
                                        }
                                    } else {
                                        withAnimation(folderNavSpring) {
                                            folderDragOffset = 0
                                        }
                                    }
                                }
                        )
                }
                .overlay(alignment: .leading) {
                    if folderDragOffset > 0 {
                        LinearGradient(
                            colors: [
                                .clear,
                                palette.isLight ? Color.black.opacity(0.12) : Color.black.opacity(0.42)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 22)
                        .offset(x: -22)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                    }
                }
                .offset(x: folderDragOffset)
                .allowsHitTesting(selectedCardID == nil)
                .transition(.move(edge: .trailing))
                .zIndex(2)
            }

            // Hero Detail Overlay
            if let card = selectedCard {
                let cardBinding = Binding<FolioCard>(
                    get: { cards.first(where: { $0.id == card.id }) ?? card },
                    set: { updated in onUpdateCard(updated) }
                )
                let allTickets: [PrintableTicketItem] = cards.compactMap { item in
                    guard item.category == card.category,
                          item.category == .trainTicket || item.category == .movieTicket else {
                        return nil
                    }
                    return PrintableTicketItem(id: item.id, card: item)
                }
                CardDetailOverlay(
                    card: cardBinding,
                    allTickets: allTickets,
                    heroID: selectedCardHeroID ?? "home-\(card.id.uuidString)",
                    namespace: cardNamespace,
                    onUpdate: onUpdateCard,
                    onDelete: { deleted in
                        moveCardToTrashWithUndo(deleted)
                        withAnimation(FolioMotion.heroSpring) {
                            selectedCardID = nil
                            selectedCardHeroID = nil
                        }
                    },
                    onReplayMoviePrint: { movieCard, payload in
                        printingSessionID = UUID()
                        printingMovieQueue = [MovieRecordItem(id: movieCard.id, card: movieCard, payload: payload)]
                    },
                    onDismiss: {
                        selectedCardID = nil
                        selectedCardHeroID = nil
                    }
                )
                .id(cardPresentationID)
                .zIndex(10)
            }

            // Realistic Thermal Printer Ceremony Overlay (supports single & multi-ticket print queues)
            if !printingMovieQueue.isEmpty {
                MovieTicketPrinterOverlay(
                    items: printingMovieQueue,
                    movieCount: max(printingMovieQueue.count, totalMovieCount),
                    existingMovieCards: cards(in: .movieTicket),
                    onComplete: {
                        printingMovieQueue = []
                    }
                )
                .id(printingSessionID)
                .transition(.opacity)
                .zIndex(15)
            }

            // Bottom Undo Toast
            if let lastDeletedCard {
                undoToast(for: lastDeletedCard)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            if newWidth > 0 {
                containerWidth = newWidth
                deckCardWidth = max(240, newWidth - 40)
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
        .onChange(of: requestedCategory) { _, newCategory in
            guard let newCategory else { return }
            isSearchFocused = false
            withAnimation(folderNavSpring) {
                isSearchVisible = false
                searchText = ""
                activeFolder = newCategory
                folderDragOffset = 0
            }
            requestedCategory = nil
        }
        .sheet(isPresented: $showCreateSheet) {
            CardEditorSheet(
                initialCategory: createInitialCategory,
                onSave: { newCard in
                    withAnimation(FolioMotion.deckSpring) {
                        onCreateCard(newCard)
                    }
                    triggerPrinterIfMovieTicket(newCard)
                },
                onBatchSave: { newCards in
                    withAnimation(FolioMotion.deckSpring) {
                        for item in newCards.reversed() {
                            onCreateCard(item)
                        }
                    }
                    triggerPrinterForMovieTickets(newCards)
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
                    triggerPrinterIfMovieTicket(newCard)
                },
                onBatchSave: { newCards in
                    withAnimation(FolioMotion.deckSpring) {
                        for item in newCards.reversed() {
                            onCreateCard(item)
                        }
                    }
                    triggerPrinterForMovieTickets(newCards)
                }
            )
        }
        .sheet(isPresented: $showFootprintSheet) {
            RailwayFootprintSheet(
                cards: cards,
                onUpdateCard: onUpdateCard
            )
        }
        .sheet(isPresented: $showMovieWallSheet) {
            MovieStubWallSheet(
                cards: cards,
                onUpdateCard: onUpdateCard,
                onReplayPrint: { movieCard, payload in
                    printingSessionID = UUID()
                    printingMovieQueue = [MovieRecordItem(id: movieCard.id, card: movieCard, payload: payload)]
                }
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
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheet(
                allCards: cards + trashedCards,
                activeCount: cards.count,
                trashedCount: trashedCards.count,
                isUsingCloudKit: isUsingCloudKit,
                onReplayOnboarding: onReplayOnboarding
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

    // MARK: - Plan A Home View (Slim Header + Upcoming Carousel + 2-Col Folder Grid)

    private var homeFolderOverview: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                slimHomeHeader

                if isSearchVisible {
                    inlineSearchBar
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if isShowingSearchResults {
                    searchResultsSection
                } else if cards.isEmpty {
                    emptyCollectionView
                } else {
                    if !upcomingHighlightCards.isEmpty {
                        upcomingHighlightSection
                    }
                    folderGridSection
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 96)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var slimHomeHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Foliot")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                Text(L10n.fmt("%lld 张藏品 · %lld 个票夹", cards.count, CardCategory.allCases.count))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isSearchVisible.toggle()
                        if isSearchVisible {
                            isSearchFocused = true
                        } else {
                            searchText = ""
                            isSearchFocused = false
                        }
                    }
                } label: {
                    Image(systemName: isSearchVisible ? "xmark" : "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.primaryText.opacity(0.90))
                        .frame(width: 38, height: 38)
                        .background(palette.surface, in: Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                }
                .accessibilityLabel(isSearchVisible ? "关闭搜索" : "搜索票卡")

                Menu {
                    Button {
                        HapticManager.cardTap()
                        isSearchFocused = false
                        showFootprintSheet = true
                    } label: {
                        Label("铁路足迹", systemImage: "seal.fill")
                    }

                    Button {
                        HapticManager.cardTap()
                        isSearchFocused = false
                        showMovieWallSheet = true
                    } label: {
                        Label("观影票根墙", systemImage: "film.stack.fill")
                    }

                    Menu {
                        ForEach(AppAppearance.allCases) { mode in
                            Button {
                                HapticManager.cardTap()
                                withAnimation(.easeInOut(duration: 0.24)) {
                                    appearanceManager.selectedAppearance = mode
                                }
                            } label: {
                                if appearanceManager.selectedAppearance == mode {
                                    Label(mode.displayName, systemImage: "checkmark")
                                } else {
                                    Label(mode.displayName, systemImage: mode.systemImage)
                                }
                            }
                        }
                    } label: {
                        Label("外观主题", systemImage: appearanceManager.selectedAppearance.systemImage)
                    }

                    Divider()

                    Button {
                        HapticManager.cardTap()
                        isSearchFocused = false
                        showSettingsSheet = true
                    } label: {
                        Label("设置", systemImage: "gearshape")
                    }

                    Button {
                        HapticManager.cardTap()
                        isSearchFocused = false
                        showTrashSheet = true
                    } label: {
                        let trashLabel = trashedCards.isEmpty
                            ? L10n.tr("废纸篓")
                            : L10n.fmt("废纸篓（%lld）", trashedCards.count)
                        Label(trashLabel, systemImage: "trash")
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.primaryText.opacity(0.90))
                            .frame(width: 38, height: 38)
                            .background(palette.surface, in: Circle())
                            .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))

                        if !trashedCards.isEmpty {
                            Circle()
                                .fill(Color.red.opacity(0.92))
                                .frame(width: 8, height: 8)
                                .offset(x: -1, y: 1)
                        }
                    }
                }
                .accessibilityLabel("更多功能")

                Button {
                    HapticManager.cardTap()
                    isSearchFocused = false
                    createInitialCategory = nil
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.primaryButtonFg)
                        .frame(width: 38, height: 38)
                        .background(palette.primaryButtonBg, in: Circle())
                }
                .accessibilityLabel("添加新卡片")
            }
        }
    }

    private var inlineSearchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.secondaryText)
            TextField("搜索影片、影院、品牌、车站、车次或备注…", text: $searchText)
                .font(.system(size: 14))
                .foregroundStyle(palette.primaryText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isSearchFocused)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.tertiaryText)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.8)
        )
    }

    private var searchResultsSection: some View {
        let items = searchResultCards
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L10n.fmt("搜索结果 · %lld 张", items.count))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)

                Spacer()

                if items.count > 1 {
                    Button {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            isExpandedDeck.toggle()
                        }
                    } label: {
                        Text(isExpandedDeck ? "安全叠放" : "展开全部")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText.opacity(0.86))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(palette.surfaceStrong, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(palette.tertiaryText)
                    Text("没有找到匹配的票卡")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.primaryText.opacity(0.88))
                    Text("试试搜索品牌名、车站名、车次号或卡片备注")
                        .font(.system(size: 12.5))
                        .foregroundStyle(palette.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 56)
            } else {
                cardStackList(items: items, heroPrefix: "search")
            }
        }
    }

    private var upcomingHighlightSection: some View {
        UpcomingCarouselSection(
            items: upcomingHighlightCards,
            palette: palette,
            selectedCardID: selectedCardID,
            selectedCardHeroID: selectedCardHeroID,
            cardNamespace: cardNamespace,
            onSelectCard: { card, heroID in
                presentCard(card, heroID: heroID)
            },
            contextMenuBuilder: { card, heroID in
                AnyView(cardContextMenu(for: card, heroID: heroID))
            }
        )
    }

    private var folderGridSection: some View {
        let columns = [
            GridItem(.flexible(), spacing: 14),
            GridItem(.flexible(), spacing: 14)
        ]

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("我的票夹")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Text("轻点进入查看")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
            }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(CardCategory.allCases) { category in
                    let folderCards = cards(in: category)
                    Button {
                        HapticManager.cardTap()
                        isSearchFocused = false
                        withAnimation(folderNavSpring) {
                            activeFolder = category
                            folderDragOffset = 0
                        }
                    } label: {
                        FolioFolderPocketCard(
                            category: category,
                            cards: folderCards,
                            palette: palette,
                            summaryText: folderSummaryLine(for: category)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Extensible future-folders affordance
            Button {
                HapticManager.cardTap()
                createInitialCategory = nil
                showCreateSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                    Text("快速收纳新票卡 · 预留演出票 / 登机牌等扩展票夹位")
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundStyle(palette.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            palette.dashedBorder,
                            style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                        )
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }

    // MARK: - Plan A Folder Detail View

    private func folderDetailView(for folder: CardCategory) -> some View {
        let items = cards(in: folder)

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Category-Specific Header Banner (scrolls naturally with cards)
                folderSpecificBanner(for: folder, itemCount: items.count)

                // Folder Card Stack
                if items.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: folder.systemImage)
                            .font(.system(size: 36, weight: .light))
                            .foregroundStyle(palette.tertiaryText)
                        Text("「\(folder.displayName)」票夹还是空的")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.primaryText.opacity(0.88))
                        Text("点击右上角 + 添加你的第一张\(folder.displayName)")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else {
                    cardStackList(items: items, heroPrefix: "folder-\(folder.rawValue)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // Pinned Folder Navigation Header
            HStack(spacing: 10) {
                Button {
                    HapticManager.cardTap()
                    withAnimation(folderNavSpring) {
                        activeFolder = nil
                        folderDragOffset = 0
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .bold))
                        Text("票夹")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(palette.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(palette.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                }

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: folder.systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                    Text(folder.displayName)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                    Text("\(items.count)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.secondaryText)
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            isExpandedDeck.toggle()
                        }
                    } label: {
                        Image(systemName: isExpandedDeck ? "rectangle.stack.fill" : "square.grid.2x2")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText.opacity(0.90))
                            .frame(width: 36, height: 36)
                            .background(palette.surface, in: Circle())
                            .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                    }
                    .accessibilityLabel(isExpandedDeck ? "切换为安全叠放视图" : "展开全部卡片")

                    Button {
                        HapticManager.cardTap()
                        createInitialCategory = folder
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.primaryButtonFg)
                            .frame(width: 36, height: 36)
                            .background(palette.primaryButtonBg, in: Circle())
                    }
                    .accessibilityLabel("在此票夹中添加新卡片")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .background(
                palette.canvasTop.opacity(0.94)
                    .ignoresSafeArea(edges: .top)
            )
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.border.opacity(0.45))
                    .frame(height: 0.5)
            }
        }
    }

    @ViewBuilder
    private func folderSpecificBanner(for folder: CardCategory, itemCount: Int) -> some View {
        switch folder {
        case .giftCard:
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "giftcard.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(folderAccentColor(for: .giftCard))
                        Text(activeGiftCardSummaryTitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                    }
                    Text(activeGiftCardSummary)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(itemCount) 张")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText.opacity(0.88))
                    Text(isExpandedDeck ? "展开视图" : "安全叠放")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.tertiaryText)
                }
            }
            .padding(16)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 0.8)
            )

        case .trainTicket:
            Button {
                HapticManager.cardTap()
                showFootprintSheet = true
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: "seal.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.accentGold)
                            Text(L10n.fmt("待出行 %lld 张 · 已点亮 %lld 座车站", activeTicketCount, railwayStationCount))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                        }
                        Text("铁路足迹与纪念邮戳墙")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryText)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text("足迹馆")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryText.opacity(0.90))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .padding(16)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(palette.border, lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)

        case .movieTicket:
            Button {
                HapticManager.cardTap()
                showMovieWallSheet = true
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: "film.stack.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.accentCrimson)
                            Text(L10n.fmt("待观影 %lld 场 · 已打卡 %lld 家影院", activeMovieCount, movieCinemaCount))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                        }
                        Text("年度观影票根墙与时间轴")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryText)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text("票根墙")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryText.opacity(0.90))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.surfaceStrong, in: Capsule())
                }
                .padding(16)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(palette.border, lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func cardStackList(items: [FolioCard], heroPrefix: String) -> some View {
        LazyVStack(spacing: isExpandedDeck ? 16 : compactStackSpacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, card in
                let heroID = "\(heroPrefix)-\(card.id.uuidString)"
                let isSelected = selectedCardID == card.id && selectedCardHeroID == heroID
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
                        .equatable()
                        .matchedGeometryEffect(id: heroID, in: cardNamespace)
                        .onTapGesture {
                            presentCard(card, heroID: heroID)
                        }
                        .contextMenu {
                            cardContextMenu(for: card, heroID: heroID)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(card.title)，\(card.subtitle)，\(card.status.displayName)")
                        .accessibilityHint("轻点展开并查看卡片详情")
                    }
                }
                .zIndex(Double(idx))
            }
        }
        .padding(.top, 4)
        .padding(.bottom, isExpandedDeck ? 20 : 120)
    }

    private var emptyCollectionView: some View {
        VStack(spacing: 14) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(palette.tertiaryText)
            Text("卡册还是空的")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText.opacity(0.88))
            Text("点击右上角 + 添加你的第一张礼品卡、火车票或电影票")
                .font(.system(size: 13))
                .foregroundStyle(palette.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 72)
    }

    // MARK: - Shared Helpers

    private func triggerPrinterIfMovieTicket(_ card: FolioCard) {
        triggerPrinterForMovieTickets([card])
    }

    private func triggerPrinterForMovieTickets(_ cardsToPrint: [FolioCard]) {
        let queue: [MovieRecordItem] = cardsToPrint.compactMap { card in
            guard case .movieTicket(let payload) = card.payload else { return nil }
            return MovieRecordItem(id: card.id, card: card, payload: payload)
        }
        guard !queue.isEmpty else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            printingSessionID = UUID()
            printingMovieQueue = queue
        }
    }

    private func presentCard(_ card: FolioCard, heroID: String) {
        HapticManager.cardTap()
        isSearchFocused = false
        cardPresentationID = UUID()
        selectedCardHeroID = heroID
        withAnimation(FolioMotion.heroSpring) {
            selectedCardID = card.id
        }
    }

    @ViewBuilder
    private func cardContextMenu(for card: FolioCard, heroID: String) -> some View {
        Button {
            presentCard(card, heroID: heroID)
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

    private func undoToast(for card: FolioCard) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                Text("已移入废纸篓（\(card.title)）")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    undoLastDelete()
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(palette.accentBlue)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(palette.chromePillFill, in: Capsule())
            .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
            .shadow(color: palette.pocketShadow, radius: 14, y: 8)
            .padding(.horizontal, 20)
            .padding(.bottom, 26)
        }
    }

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

// MARK: - Plan A Tactile Folder Pocket Card (Unified Neutral Ebony / Silk Paper)

private struct FolioFolderPocketCard: View {
    let category: CardCategory
    let cards: [FolioCard]
    let palette: FolioThemePalette
    let summaryText: String

    private var previewCards: [FolioCard] {
        Array(cards.prefix(3))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Card Peek Window
            ZStack(alignment: .bottom) {
                if previewCards.isEmpty {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.dashedBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(height: 52)
                        .overlay {
                            Image(systemName: category.systemImage)
                                .font(.system(size: 18, weight: .light))
                                .foregroundStyle(palette.tertiaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 14)
                        .padding(.bottom, 6)
                } else {
                    ForEach(Array(previewCards.reversed().enumerated()), id: \.element.id) { idx, card in
                        let depthFromFront = previewCards.count - 1 - idx
                        MiniFolderPeekCard(card: card)
                            .frame(height: 56)
                            .padding(.horizontal, CGFloat(10 + depthFromFront * 5))
                            .rotationEffect(.degrees(peekRotation(for: depthFromFront)))
                            .offset(y: CGFloat(12 - depthFromFront * 12))
                    }
                }
            }
            .frame(height: 76, alignment: .bottom)
            .clipped()

            // Unified Neutral Pocket Lip (Ebony Dark / Warm Silk Stationery)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: category.systemImage)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                    Text(category.displayName)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(cards.count)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.secondaryText)
                }

                Text(summaryText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [
                        palette.pocketLipTop,
                        palette.pocketLipBottom
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(palette.pocketLipHairline)
                    .frame(height: 0.8)
            }
        }
        .background(
            LinearGradient(
                colors: [
                    palette.pocketShellTop,
                    palette.pocketShellBottom
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(palette.pocketBorder, lineWidth: 0.8)
        )
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.pocketShellBottom)
                .shadow(color: palette.pocketShadow, radius: 12, y: 6)
        }
    }

    private func peekRotation(for depthFromFront: Int) -> Double {
        switch depthFromFront {
        case 0: return 0
        case 1: return -2.4
        default: return 2.2
        }
    }
}

private struct MiniFolderPeekCard: View {
    let card: FolioCard

    var body: some View {
        let isLight = card.theme.isLightSurface
        let primaryColor: Color = isLight ? Color(red: 0.13, green: 0.16, blue: 0.20) : card.theme.foregroundTint

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: card.theme.gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.20), lineWidth: 0.7)
                )

            HStack(spacing: 4) {
                switch card.payload {
                case .giftCard(let p):
                    Text(p.brandName)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(primaryColor.opacity(0.92))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(card.status == .used ? p.formattedAmount : p.formattedRemaining)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryColor)
                        .lineLimit(1)
                case .trainTicket(let p):
                    Text("\(p.departureStation) → \(p.arrivalStation)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(primaryColor)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Text(p.trainNumber)
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.72, green: 0.24, blue: 0.28))
                case .movieTicket(let p):
                    Text(p.movieTitle)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryColor)
                        .lineLimit(1)
                    Spacer(minLength: 3)
                    Text(p.primaryFormatBadge)
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(isLight ? Color(red: 0.73, green: 0.17, blue: 0.16) : primaryColor.opacity(0.9))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 9)
            .padding(.top, 7)
        }
        .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
    }
}

/// Isolated horizontal carousel so scrollPosition updates never re-evaluate DeckView or folder stats.
private struct UpcomingCarouselSection: View {
    let items: [FolioCard]
    let palette: FolioThemePalette
    let selectedCardID: UUID?
    let selectedCardHeroID: String?
    let cardNamespace: Namespace.ID
    let onSelectCard: (FolioCard, String) -> Void
    let contextMenuBuilder: (FolioCard, String) -> AnyView

    @State private var activeUpcomingID: UUID? = nil

    var body: some View {
        let currentID = activeUpcomingID ?? items.first?.id

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("待使用 · 即将到来")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)

                Spacer()

                if items.count > 1 {
                    if items.count <= 6 {
                        HStack(spacing: 6) {
                            ForEach(items) { item in
                                let isCurrent = item.id == currentID
                                Capsule()
                                    .fill(isCurrent ? palette.primaryText : palette.tertiaryText.opacity(0.65))
                                    .frame(width: isCurrent ? 16 : 6, height: 6)
                                    .onTapGesture {
                                        HapticManager.cardTap()
                                        withAnimation(FolioMotion.deckSpring) {
                                            activeUpcomingID = item.id
                                        }
                                    }
                            }
                        }
                    } else {
                        let currentIndex = (items.firstIndex(where: { $0.id == currentID }) ?? 0) + 1
                        Text("\(currentIndex) / \(items.count)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.surface, in: Capsule())
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(items) { card in
                        let heroID = "home-\(card.id.uuidString)"
                        let isSelected = selectedCardID == card.id && selectedCardHeroID == heroID
                        ZStack {
                            Color.clear
                                .aspectRatio(1.586, contentMode: .fit)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)

                            if !isSelected {
                                CardFrontRouterView(card: card, isCompact: false)
                                    .equatable()
                                    .matchedGeometryEffect(id: heroID, in: cardNamespace)
                                    .onTapGesture {
                                        onSelectCard(card, heroID)
                                    }
                                    .contextMenu {
                                        contextMenuBuilder(card, heroID)
                                    }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 22)
                        .containerRelativeFrame(.horizontal)
                        .id(card.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $activeUpcomingID)
            .padding(.horizontal, -20)
            .padding(.top, -10)
            .padding(.bottom, -22)
        }
    }
}
