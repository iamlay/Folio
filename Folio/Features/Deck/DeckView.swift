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
    @State private var searchDismissToken = 0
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

    // Multi-Select & Batch Actions
    @State private var isMultiSelectMode = false
    @State private var selectedCardIDs: Set<UUID> = []
    @State private var batchUndoSnapshot: BatchUndoSnapshot? = nil
    @State private var batchUndoTask: Task<Void, Never>? = nil

    // Train Ticket Sort, Filter & Live Stats
    @State private var trainSortField: FolderSortField = .date
    @State private var trainSortOrder: FolderSortOrder = .descending
    @State private var trainFilter = TrainFolderFilterState()
    @State private var trainStatsExpanded = false
    @State private var showTrainFilterSheet = false

    // Movie Ticket Sort, Filter & Live Stats
    @State private var movieSortField: FolderSortField = .date
    @State private var movieSortOrder: FolderSortOrder = .descending
    @State private var movieFilter = MovieFolderFilterState()
    @State private var movieStatsExpanded = false
    @State private var showMovieFilterSheet = false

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

    private func displayedCards(in category: CardCategory) -> [FolioCard] {
        let raw = cards(in: category)
        switch category {
        case .giftCard:
            return raw
        case .trainTicket:
            return trainFilter.apply(to: raw, sortField: trainSortField, sortOrder: trainSortOrder)
        case .movieTicket:
            return movieFilter.apply(to: raw, sortField: movieSortField, sortOrder: movieSortOrder)
        }
    }

    private var activeMultiSelectScopeCards: [FolioCard] {
        if let folder = activeFolder {
            return displayedCards(in: folder)
        }
        if isShowingSearchResults {
            return searchResultCards
        }
        return cards
    }

    private var selectedBatchCards: [FolioCard] {
        activeMultiSelectScopeCards.filter { selectedCardIDs.contains($0.id) }
    }

    private var availableTrainYears: [Int] {
        let cal = Calendar.current
        let years = cards(in: .trainTicket).compactMap { card -> Int? in
            guard case .trainTicket(let p) = card.payload else { return nil }
            return cal.component(.year, from: p.departureTime)
        }
        return Array(Set(years)).sorted(by: >)
    }

    private var availableMovieYears: [Int] {
        let cal = Calendar.current
        let years = cards(in: .movieTicket).compactMap { card -> Int? in
            guard case .movieTicket(let p) = card.payload else { return nil }
            return cal.component(.year, from: p.showtime)
        }
        return Array(Set(years)).sorted(by: >)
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

    private var deckCardHeight: CGFloat {
        deckCardWidth / 1.586
    }

    private var compactExposedStep: CGFloat {
        let cardHeight = deckCardHeight
        return max(60, cardHeight - max(108, cardHeight - 84))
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
                                            exitMultiSelectMode()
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

            // Floating Bottom Batch Action Dock (Multi-Select Mode)
            if isMultiSelectMode && selectedCardID == nil && printingMovieQueue.isEmpty {
                VStack {
                    Spacer()
                    DeckBatchActionDock(
                        selectedCards: selectedBatchCards,
                        palette: palette,
                        onBatchStamp: { addStamp in
                            performBatchStamp(addStamp: addStamp)
                        },
                        onBatchStatus: { newStatus in
                            performBatchStatus(newStatus)
                        },
                        onBatchToggleMovieStubTear: { shouldTear in
                            performBatchMovieStubTear(tear: shouldTear)
                        },
                        onBatchDelete: {
                            performBatchDelete()
                        }
                    )
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(18)
            }

            // Bottom Undo Toast (Single Delete or Batch Action)
            if let snapshot = batchUndoSnapshot {
                batchUndoToast(for: snapshot)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            } else if let lastDeletedCard {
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
            dismissSearchKeyboard()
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
        .sheet(isPresented: $showTrainFilterSheet) {
            TrainTicketFilterSheet(
                filter: $trainFilter,
                allTrainCards: cards(in: .trainTicket),
                matchedCount: displayedCards(in: .trainTicket).count
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showMovieFilterSheet) {
            MovieTicketFilterSheet(
                filter: $movieFilter,
                allMovieCards: cards(in: .movieTicket),
                matchedCount: displayedCards(in: .movieTicket).count
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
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

    private func dismissSearchKeyboard() {
        guard isSearchVisible else { return }
        searchDismissToken &+= 1
    }

    private var homeFolderOverview: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                ZStack {
                    if isSearchVisible {
                        HomeInlineSearchBar(
                            searchText: $searchText,
                            dismissToken: searchDismissToken,
                            palette: palette,
                            onClearText: {
                                exitMultiSelectMode()
                            },
                            onCancel: {
                                withAnimation(.snappy(duration: 0.22, extraBounce: 0)) {
                                    isSearchVisible = false
                                    searchText = ""
                                    exitMultiSelectMode()
                                }
                            }
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .trailing)))
                    } else {
                        slimHomeHeader
                            .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .leading)))
                    }
                }
                .frame(minHeight: 60)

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
            .padding(.bottom, isMultiSelectMode ? 128 : 96)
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
                    withAnimation(.snappy(duration: 0.22, extraBounce: 0)) {
                        isSearchVisible = true
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.primaryText.opacity(0.90))
                        .frame(width: 38, height: 38)
                        .background(palette.surface, in: Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                }
                .accessibilityLabel("搜索票卡")

                Menu {
                    Button {
                        HapticManager.cardTap()
                        dismissSearchKeyboard()
                        showFootprintSheet = true
                    } label: {
                        Label("铁路足迹", systemImage: "seal.fill")
                    }

                    Button {
                        HapticManager.cardTap()
                        dismissSearchKeyboard()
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
                        dismissSearchKeyboard()
                        showSettingsSheet = true
                    } label: {
                        Label("设置", systemImage: "gearshape")
                    }

                    Button {
                        HapticManager.cardTap()
                        dismissSearchKeyboard()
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
                    dismissSearchKeyboard()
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

    private var searchResultsSection: some View {
        let items = searchResultCards
        return VStack(alignment: .leading, spacing: 14) {
            if isMultiSelectMode {
                let allSelected = !items.isEmpty && items.allSatisfy { selectedCardIDs.contains($0.id) }
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                if allSelected {
                                    selectedCardIDs.removeAll()
                                } else {
                                    selectedCardIDs = Set(items.map(\.id))
                                }
                            }
                        } label: {
                            Text(allSelected ? "取消全选" : "全选")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(palette.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(palette.surface, in: Capsule())
                                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(
                            selectedBatchCards.isEmpty
                                ? L10n.fmt("搜索结果 · %lld 张", items.count)
                                : L10n.fmt("已选 %lld 张", selectedBatchCards.count)
                        )
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                        .contentTransition(.numericText())

                        Spacer()

                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                exitMultiSelectMode()
                            }
                        } label: {
                            Text("完成")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(palette.primaryButtonFg)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 6)
                                .background(palette.primaryButtonBg, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if !items.isEmpty {
                        DeckSmartSelectBar(
                            items: items,
                            supportsStamp: items.contains { $0.category != .giftCard },
                            palette: palette
                        ) { rule in
                            applySmartSelect(rule, on: items)
                        }
                        .padding(.horizontal, -20)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Text(L10n.fmt("搜索结果 · %lld 张", items.count))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)

                    Spacer()

                    if !items.isEmpty {
                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                isMultiSelectMode = true
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "checklist")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("选择")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(palette.primaryText.opacity(0.86))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(palette.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                    }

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
                        dismissSearchKeyboard()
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
                        .equatable()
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
        let rawItems = cards(in: folder)
        let items = displayedCards(in: folder)
        let isFilteredFolder: Bool = {
            switch folder {
            case .trainTicket: return trainFilter.isActive
            case .movieTicket: return movieFilter.isActive
            case .giftCard: return false
            }
        }()

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if !isMultiSelectMode {
                    // Category-Specific Header Banner / Live Stats Card
                    folderSpecificBanner(for: folder, rawItems: rawItems, filteredItems: items)

                    // Single-Row Sort + Quick Filter Bar (Train & Movie folders)
                    if !rawItems.isEmpty && (folder == .trainTicket || folder == .movieTicket) {
                        folderSortAndFilterSection(for: folder)
                    }
                }

                // Folder Card Stack
                if rawItems.isEmpty {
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
                } else if items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(palette.tertiaryText)
                        Text("没有符合当前筛选条件的\(folder.displayName)")
                            .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.primaryText.opacity(0.88))
                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                if folder == .trainTicket { trainFilter.reset() }
                                if folder == .movieTicket { movieFilter.reset() }
                            }
                        } label: {
                            Text("清空筛选条件")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.primaryText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(palette.surfaceStrong, in: Capsule())
                                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 52)
                } else {
                    cardStackList(items: items, heroPrefix: "folder-\(folder.rawValue)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, isMultiSelectMode ? 128 : 100)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                // Pinned Folder Navigation Header (morphs smoothly in Multi-Select Mode)
                if isMultiSelectMode {
                    let allSelected = !items.isEmpty && items.allSatisfy { selectedCardIDs.contains($0.id) }
                    HStack(spacing: 10) {
                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                if allSelected {
                                    selectedCardIDs.removeAll()
                                } else {
                                    selectedCardIDs = Set(items.map(\.id))
                                }
                            }
                        } label: {
                            Text(allSelected ? "取消全选" : "全选")
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(palette.primaryText)
                                .padding(.horizontal, 13)
                                .frame(height: 34)
                                .background(palette.surface, in: Capsule())
                                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(
                            selectedBatchCards.isEmpty
                                ? L10n.fmt("选择%@", folder.displayName)
                                : L10n.fmt("已选 %lld 张", selectedBatchCards.count)
                        )
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .foregroundStyle(palette.primaryText)
                        .contentTransition(.numericText())

                        Spacer()

                        Button {
                            HapticManager.cardTap()
                            withAnimation(FolioMotion.deckSpring) {
                                exitMultiSelectMode()
                            }
                        } label: {
                            Text("完成")
                                .font(.system(size: 13, weight: .bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(palette.primaryButtonFg)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .background(palette.primaryButtonBg, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                    .background(palette.canvasTop.opacity(0.95).ignoresSafeArea(edges: .top))
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(palette.border.opacity(0.45)).frame(height: 0.5)
                    }

                    DeckSmartSelectBar(
                        items: items,
                        supportsStamp: folder == .trainTicket || folder == .movieTicket,
                        palette: palette,
                        onSelectRule: { rule in
                            applySmartSelect(rule, on: items)
                        }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    HStack(spacing: 10) {
                        Button {
                            HapticManager.cardTap()
                            withAnimation(folderNavSpring) {
                                exitMultiSelectMode()
                                activeFolder = nil
                                folderDragOffset = 0
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .bold))
                                Text("票夹")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(palette.primaryText)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(palette.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)

                        Spacer(minLength: 6)

                        HStack(spacing: 5) {
                            Image(systemName: folder.systemImage)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.secondaryText)
                            Text(folder.displayName)
                                .font(.system(size: 16.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(isFilteredFolder ? "\(items.count)/\(rawItems.count)" : "\(rawItems.count)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 6)

                        HStack(spacing: 7) {
                            if !items.isEmpty {
                                Button {
                                    HapticManager.cardTap()
                                    withAnimation(FolioMotion.deckSpring) {
                                        isMultiSelectMode = true
                                        selectedCardIDs.removeAll()
                                    }
                                } label: {
                                    Image(systemName: "checklist")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(palette.primaryText.opacity(0.90))
                                        .frame(width: 34, height: 34)
                                        .background(palette.surface, in: Circle())
                                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("多选卡片")
                            }

                            Button {
                                HapticManager.cardTap()
                                withAnimation(FolioMotion.deckSpring) {
                                    isExpandedDeck.toggle()
                                }
                            } label: {
                                Image(systemName: isExpandedDeck ? "rectangle.stack.fill" : "square.grid.2x2")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.primaryText.opacity(0.90))
                                    .frame(width: 34, height: 34)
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
                                    .frame(width: 34, height: 34)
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
        }
    }

    @ViewBuilder
    private func folderSpecificBanner(for folder: CardCategory, rawItems: [FolioCard], filteredItems: [FolioCard]) -> some View {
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
                    Text("\(rawItems.count) 张")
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
            TrainFolderStatsCard(
                stats: TrainFolderLiveStats.build(from: filteredItems),
                isFiltered: trainFilter.isActive,
                isExpanded: $trainStatsExpanded,
                palette: palette,
                onOpenFootprint: { showFootprintSheet = true }
            )

        case .movieTicket:
            MovieFolderStatsCard(
                stats: MovieFolderLiveStats.build(from: filteredItems),
                isFiltered: movieFilter.isActive,
                isExpanded: $movieStatsExpanded,
                palette: palette,
                onOpenMovieWall: { showMovieWallSheet = true }
            )
        }
    }

    @ViewBuilder
    private func folderSortAndFilterSection(for folder: CardCategory) -> some View {
        switch folder {
        case .trainTicket:
            VStack(alignment: .leading, spacing: 8) {
                FolderSortFilterToolbar(
                    sortField: $trainSortField,
                    sortOrder: $trainSortOrder,
                    activeFilterCount: trainFilter.activeCount,
                    accentColor: palette.accentBlue,
                    palette: palette,
                    onOpenFilterSheet: { showTrainFilterSheet = true }
                ) {
                    ForEach(availableTrainYears.prefix(2), id: \.self) { year in
                        QuickFilterPill(
                            title: L10n.fmt("%lld年", year),
                            isSelected: trainFilter.year == year,
                            palette: palette
                        ) {
                            trainFilter.year = (trainFilter.year == year) ? nil : year
                        }
                    }
                    QuickFilterPill(
                        title: L10n.tr("高铁"),
                        isSelected: trainFilter.trainType == .highSpeed,
                        palette: palette
                    ) {
                        trainFilter.trainType = (trainFilter.trainType == .highSpeed) ? nil : .highSpeed
                    }
                    QuickFilterPill(
                        title: L10n.tr("待出行"),
                        isSelected: trainFilter.status == .active,
                        palette: palette
                    ) {
                        trainFilter.status = (trainFilter.status == .active) ? nil : .active
                    }
                    QuickFilterPill(
                        title: L10n.tr("未盖戳"),
                        isSelected: trainFilter.stamp == .unstamped,
                        palette: palette
                    ) {
                        trainFilter.stamp = (trainFilter.stamp == .unstamped) ? nil : .unstamped
                    }
                }

                let activeChips = activeTrainFilterChips()
                if !activeChips.isEmpty {
                    ActiveFilterChipsStrip(
                        chips: activeChips,
                        accentColor: palette.accentBlue,
                        palette: palette,
                        onClearAll: { trainFilter.reset() }
                    )
                }
            }

        case .movieTicket:
            VStack(alignment: .leading, spacing: 8) {
                FolderSortFilterToolbar(
                    sortField: $movieSortField,
                    sortOrder: $movieSortOrder,
                    activeFilterCount: movieFilter.activeCount,
                    accentColor: palette.accentCrimson,
                    palette: palette,
                    onOpenFilterSheet: { showMovieFilterSheet = true }
                ) {
                    ForEach(availableMovieYears.prefix(2), id: \.self) { year in
                        QuickFilterPill(
                            title: L10n.fmt("%lld年", year),
                            isSelected: movieFilter.year == year,
                            palette: palette
                        ) {
                            movieFilter.year = (movieFilter.year == year) ? nil : year
                        }
                    }
                    QuickFilterPill(
                        title: "IMAX",
                        isSelected: movieFilter.format == .imax,
                        palette: palette
                    ) {
                        movieFilter.format = (movieFilter.format == .imax) ? nil : .imax
                    }
                    QuickFilterPill(
                        title: L10n.tr("待观影"),
                        isSelected: movieFilter.status == .active,
                        palette: palette
                    ) {
                        movieFilter.status = (movieFilter.status == .active) ? nil : .active
                    }
                    QuickFilterPill(
                        title: L10n.tr("未盖戳"),
                        isSelected: movieFilter.stamp == .unstamped,
                        palette: palette
                    ) {
                        movieFilter.stamp = (movieFilter.stamp == .unstamped) ? nil : .unstamped
                    }
                }

                let activeChips = activeMovieFilterChips()
                if !activeChips.isEmpty {
                    ActiveFilterChipsStrip(
                        chips: activeChips,
                        accentColor: palette.accentCrimson,
                        palette: palette,
                        onClearAll: { movieFilter.reset() }
                    )
                }
            }

        case .giftCard:
            EmptyView()
        }
    }

    private func activeTrainFilterChips() -> [ActiveFilterChipItem] {
        var chips: [ActiveFilterChipItem] = []
        if let year = trainFilter.year {
            chips.append(.init(id: "ty-\(year)", label: L10n.fmt("%lld年", year)) { trainFilter.year = nil })
        }
        if let st = trainFilter.status {
            chips.append(.init(id: "ts-\(st.rawValue)", label: st.displayName) { trainFilter.status = nil })
        }
        if let type = trainFilter.trainType {
            chips.append(.init(id: "tt-\(type.rawValue)", label: type.displayName) { trainFilter.trainType = nil })
        }
        if let seat = trainFilter.seatClass {
            chips.append(.init(id: "tsc-\(seat)", label: seat) { trainFilter.seatClass = nil })
        }
        if let stamp = trainFilter.stamp {
            chips.append(.init(id: "tst-\(stamp.rawValue)", label: stamp.displayName) { trainFilter.stamp = nil })
        }
        if let station = trainFilter.station {
            chips.append(.init(id: "tsta-\(station)", label: station) { trainFilter.station = nil })
        }
        return chips
    }

    private func activeMovieFilterChips() -> [ActiveFilterChipItem] {
        var chips: [ActiveFilterChipItem] = []
        if let year = movieFilter.year {
            chips.append(.init(id: "my-\(year)", label: L10n.fmt("%lld年", year)) { movieFilter.year = nil })
        }
        if let st = movieFilter.status {
            chips.append(.init(id: "ms-\(st.rawValue)", label: st.displayName) { movieFilter.status = nil })
        }
        if let fmt = movieFilter.format {
            chips.append(.init(id: "mf-\(fmt.rawValue)", label: fmt.displayName) { movieFilter.format = nil })
        }
        if let stamp = movieFilter.stamp {
            chips.append(.init(id: "mst-\(stamp.rawValue)", label: stamp.displayName) { movieFilter.stamp = nil })
        }
        if movieFilter.stubTornOnly {
            chips.append(.init(id: "mstub", label: L10n.tr("已撕副券")) { movieFilter.stubTornOnly = false })
        }
        if let rating = movieFilter.rating {
            chips.append(.init(id: "mr-\(rating.rawValue)", label: rating.displayName) { movieFilter.rating = nil })
        }
        if let cinema = movieFilter.cinema {
            chips.append(.init(id: "mc-\(cinema)", label: cinema) { movieFilter.cinema = nil })
        }
        return chips
    }

    private func cardStackList(items: [FolioCard], heroPrefix: String) -> some View {
        let hasAnySelection = isMultiSelectMode && !selectedCardIDs.isEmpty
        let cardHeight = deckCardHeight
        let exposedStep = compactExposedStep

        // Keep strictly non-negative spacing and deterministic positive row heights so
        // LazyVStack never recomputes negative-overlap scroll anchors or snaps at the bottom.
        return LazyVStack(spacing: isExpandedDeck ? 16 : 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, card in
                let heroID = "\(heroPrefix)-\(card.id.uuidString)"
                let isHeroSelected = selectedCardID == card.id && selectedCardHeroID == heroID
                let isMultiSelected = isMultiSelectMode && selectedCardIDs.contains(card.id)
                let isLastCard = idx == items.count - 1
                let rowHeight: CGFloat = (isExpandedDeck || isLastCard) ? cardHeight : exposedStep

                ZStack(alignment: .top) {
                    if !isHeroSelected {
                        ZStack(alignment: .topTrailing) {
                            CardFrontRouterView(
                                card: card,
                                isCompact: !isExpandedDeck && !isLastCard
                            )
                            .equatable()
                            .overlay {
                                if isMultiSelected {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(palette.accentBlue, lineWidth: 2.2)
                                        .allowsHitTesting(false)
                                }
                            }

                            if isMultiSelectMode {
                                DeckSelectionCheckBadge(
                                    isSelected: isMultiSelected,
                                    accentColor: palette.accentBlue
                                )
                                .padding(.top, 10)
                                .padding(.trailing, 10)
                            }
                        }
                        .frame(height: cardHeight)
                        .scaleEffect(isMultiSelected ? 1.015 : 1.0)
                        .opacity(hasAnySelection && !isMultiSelected ? 0.70 : 1.0)
                        .animation(FolioMotion.deckSpring, value: isMultiSelected)
                        .animation(.easeOut(duration: 0.18), value: hasAnySelection)
                        .matchedGeometryEffect(id: heroID, in: cardNamespace)
                        .onTapGesture {
                            if isMultiSelectMode {
                                toggleMultiSelection(for: card)
                            } else {
                                presentCard(card, heroID: heroID)
                            }
                        }
                        .contextMenu {
                            cardContextMenu(for: card, heroID: heroID)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(card.title)，\(card.subtitle)，\(card.status.displayName)")
                        .accessibilityHint(isMultiSelectMode ? "轻点勾选或取消勾选卡片" : "轻点展开并查看卡片详情")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .top)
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
        dismissSearchKeyboard()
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
            HapticManager.cardTap()
            withAnimation(FolioMotion.deckSpring) {
                isMultiSelectMode = true
                selectedCardIDs.insert(card.id)
            }
        } label: {
            Label("多选卡片", systemImage: "checkmark.circle")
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

    // MARK: - Multi-Select & Batch Action Engine

    private func exitMultiSelectMode() {
        isMultiSelectMode = false
        selectedCardIDs.removeAll()
    }

    private func toggleMultiSelection(for card: FolioCard) {
        HapticManager.cardTap()
        if selectedCardIDs.contains(card.id) {
            selectedCardIDs.remove(card.id)
        } else {
            selectedCardIDs.insert(card.id)
        }
    }

    private func applySmartSelect(_ rule: DeckSmartSelectRule, on items: [FolioCard]) {
        let matched: [FolioCard]
        switch rule {
        case .unstamped:
            matched = items.filter { card in
                switch card.payload {
                case .trainTicket(let p): return !p.hasPostmark
                case .movieTicket(let p): return !p.hasWatchedStamp
                case .giftCard: return false
                }
            }
        case .active:
            matched = items.filter { $0.status == .active }
        case .used:
            matched = items.filter { $0.status == .used }
        case .expired:
            matched = items.filter { $0.status == .expired }
        }
        withAnimation(FolioMotion.deckSpring) {
            selectedCardIDs = Set(matched.map(\.id))
        }
    }

    private func performBatchStamp(addStamp: Bool) {
        let targets = selectedBatchCards.filter { $0.category == .trainTicket || $0.category == .movieTicket }
        guard !targets.isEmpty else { return }

        let previous = targets
        let message = addStamp
            ? L10n.fmt("已为 %lld 张票据统一加盖印章", targets.count)
            : L10n.fmt("已移除 %lld 张票据的印章", targets.count)

        withAnimation(FolioMotion.deckSpring) {
            exitMultiSelectMode()
        }

        if addStamp {
            // Staggered cascade stamp slam (70ms interval per card)
            for (idx, item) in targets.enumerated() {
                Task { @MainActor in
                    if idx > 0 {
                        try? await Task.sleep(for: .milliseconds(idx * 70))
                    }
                    HapticManager.stampImpact()
                    var updated = item
                    switch updated.payload {
                    case .trainTicket(var p):
                        p.hasPostmark = true
                        updated.payload = .trainTicket(p)
                    case .movieTicket(var p):
                        p.hasWatchedStamp = true
                        updated.payload = .movieTicket(p)
                    case .giftCard:
                        break
                    }
                    withAnimation(FolioMotion.stampSpring) {
                        onUpdateCard(updated)
                    }
                }
            }
        } else {
            HapticManager.cardTap()
            for item in targets {
                var updated = item
                switch updated.payload {
                case .trainTicket(var p):
                    p.hasPostmark = false
                    updated.payload = .trainTicket(p)
                case .movieTicket(var p):
                    p.hasWatchedStamp = false
                    updated.payload = .movieTicket(p)
                case .giftCard:
                    break
                }
                withAnimation(FolioMotion.deckSpring) {
                    onUpdateCard(updated)
                }
            }
        }

        presentBatchUndoToast(
            BatchUndoSnapshot(message: message, previousCards: previous, wasDeletion: false)
        )
    }

    private func performBatchStatus(_ targetStatus: CardStatus) {
        let targets = selectedBatchCards
        guard !targets.isEmpty else { return }

        let previous = targets
        HapticManager.stampImpact()

        withAnimation(FolioMotion.deckSpring) {
            for item in targets {
                var updated = item
                updated.status = targetStatus
                if targetStatus == .used {
                    updated.redeemedDate = updated.redeemedDate ?? Date()
                    if case .giftCard(var g) = updated.payload {
                        g.remainingAmount = 0
                        updated.payload = .giftCard(g)
                    }
                } else if targetStatus == .active {
                    updated.redeemedDate = nil
                }
                onUpdateCard(updated)
            }
            exitMultiSelectMode()
        }

        presentBatchUndoToast(
            BatchUndoSnapshot(
                message: L10n.fmt("已将 %lld 张卡片设为「%@」", targets.count, targetStatus.displayName),
                previousCards: previous,
                wasDeletion: false
            )
        )
    }

    private func performBatchMovieStubTear(tear: Bool) {
        let targets = selectedBatchCards.filter { $0.category == .movieTicket }
        guard !targets.isEmpty else { return }

        let previous = targets
        HapticManager.printerTear()

        withAnimation(FolioMotion.stampSpring) {
            for item in targets {
                var updated = item
                if case .movieTicket(var p) = updated.payload {
                    p.isStubTorn = tear
                    updated.payload = .movieTicket(p)
                    onUpdateCard(updated)
                }
            }
            exitMultiSelectMode()
        }

        let message = tear
            ? L10n.fmt("已为 %lld 张电影票撕离副券", targets.count)
            : L10n.fmt("已复原 %lld 张电影票副券", targets.count)
        presentBatchUndoToast(
            BatchUndoSnapshot(message: message, previousCards: previous, wasDeletion: false)
        )
    }

    private func performBatchDelete() {
        let targets = selectedBatchCards
        guard !targets.isEmpty else { return }

        let previous = targets
        HapticManager.stampImpact()

        withAnimation(FolioMotion.deckSpring) {
            for item in targets {
                onMoveToTrash(item)
            }
            exitMultiSelectMode()
        }

        presentBatchUndoToast(
            BatchUndoSnapshot(
                message: L10n.fmt("已将 %lld 张卡片移入废纸篓", targets.count),
                previousCards: previous,
                wasDeletion: true
            )
        )
    }

    private func presentBatchUndoToast(_ snapshot: BatchUndoSnapshot) {
        batchUndoTask?.cancel()
        undoTask?.cancel()
        lastDeletedCard = nil

        withAnimation(FolioMotion.deckSpring) {
            batchUndoSnapshot = snapshot
        }
        batchUndoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                batchUndoSnapshot = nil
            }
        }
    }

    private func undoBatchAction() {
        guard let snapshot = batchUndoSnapshot else { return }
        batchUndoTask?.cancel()
        HapticManager.success()

        withAnimation(FolioMotion.deckSpring) {
            if snapshot.wasDeletion {
                for card in snapshot.previousCards {
                    onRestoreCard(card)
                }
            } else {
                for card in snapshot.previousCards {
                    onUpdateCard(card)
                }
            }
            batchUndoSnapshot = nil
        }
    }

    private func batchUndoToast(for snapshot: BatchUndoSnapshot) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Image(systemName: snapshot.wasDeletion ? "trash" : "checkmark.circle.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(snapshot.wasDeletion ? palette.secondaryText : palette.accentMint)
                Text(snapshot.message)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    undoBatchAction()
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
}

// MARK: - Isolated Home Search Bar (Owns @FocusState so keyboard focus never rebuilds DeckView)

private struct HomeInlineSearchBar: View {
    @Binding var searchText: String
    let dismissToken: Int
    let palette: FolioThemePalette
    var onClearText: () -> Void
    var onCancel: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.secondaryText)

                TextField("搜索影片、影院、品牌、车站、车次或备注…", text: $searchText)
                    .font(.system(size: 14.5))
                    .foregroundStyle(palette.primaryText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($isFocused)

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        onClearText()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(palette.tertiaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 0.8)
            )

            Button {
                HapticManager.cardTap()
                isFocused = false
                onCancel()
            } label: {
                Text("取消")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.primaryText.opacity(0.88))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
        }
        .task {
            // Let the header morph settle first before launching the keyboard IPC session
            try? await Task.sleep(for: .milliseconds(70))
            guard !Task.isCancelled else { return }
            isFocused = true
        }
        .onChange(of: dismissToken) { _, _ in
            isFocused = false
        }
    }
}

// MARK: - Plan A Tactile Folder Pocket Card (Unified Neutral Ebony / Silk Paper)

private struct FolioFolderPocketCard: View, Equatable {
    let category: CardCategory
    let cards: [FolioCard]
    let palette: FolioThemePalette
    let summaryText: String

    static func == (lhs: FolioFolderPocketCard, rhs: FolioFolderPocketCard) -> Bool {
        lhs.category == rhs.category
            && lhs.cards == rhs.cards
            && lhs.summaryText == rhs.summaryText
            && lhs.palette.isLight == rhs.palette.isLight
    }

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
            .drawingGroup()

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
