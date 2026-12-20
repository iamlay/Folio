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

    @State private var selectedCategory: CardCategory? = nil
    @State private var selectedCardID: UUID? = nil
    @State private var isExpandedDeck = false
    @State private var deckCardWidth: CGFloat = 350
    @State private var showCreateSheet = false
    @State private var showFootprintSheet = false
    @State private var showTrashSheet = false
    @State private var showSettingsSheet = false
    @State private var pendingDeleteCard: FolioCard? = nil
    @State private var lastDeletedCard: FolioCard? = nil
    @State private var undoTask: Task<Void, Never>? = nil
    @Namespace private var cardNamespace

    private var filteredCards: [FolioCard] {
        guard let selectedCategory else { return cards }
        return cards.filter { $0.category == selectedCategory }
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

    private var railwayStationCount: Int {
        RailwayFootprintStats.build(from: cards, selectedYear: nil).stationCount
    }

    private var selectedCard: FolioCard? {
        guard let selectedCardID else { return nil }
        return cards.first(where: { $0.id == selectedCardID })
    }

    private var compactStackSpacing: CGFloat {
        let cardHeight = deckCardWidth / 1.586
        return -max(108, cardHeight - 84)
    }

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

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerView
                        .padding(.horizontal, 20)

                    scrollableFilterCapsules

                    contextualSummaryBar
                        .padding(.horizontal, 20)

                    cardStackArea
                        .padding(.horizontal, 20)
                }
                .padding(.top, 14)
                .padding(.bottom, 100)
            }
            .scaleEffect(selectedCardID == nil ? 1 : 0.96)
            .allowsHitTesting(selectedCardID == nil)
            .animation(FolioMotion.heroSpring, value: selectedCardID)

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

            // Bottom Undo Toast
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
                    .padding(.bottom, 26)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: requestedCategory) { _, newCategory in
            guard let newCategory else { return }
            withAnimation(FolioMotion.deckSpring) {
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

    // MARK: - Plan B Slim 2-Button Header

    private var headerView: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Foliot")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("电子票卡与数字藏品夹")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 10) {
                Menu {
                    Button {
                        HapticManager.cardTap()
                        withAnimation(FolioMotion.deckSpring) {
                            isExpandedDeck.toggle()
                        }
                    } label: {
                        Label(
                            isExpandedDeck ? "切换为安全叠放视图" : "展开全部完整卡片",
                            systemImage: isExpandedDeck ? "rectangle.stack.fill" : "square.grid.2x2"
                        )
                    }

                    Button {
                        HapticManager.cardTap()
                        showFootprintSheet = true
                    } label: {
                        Label("铁路足迹与纪念邮戳墙", systemImage: "seal.fill")
                    }

                    Button {
                        HapticManager.cardTap()
                        showTrashSheet = true
                    } label: {
                        let trashLabel = trashedCards.isEmpty
                            ? "废纸篓"
                            : "废纸篓（\(trashedCards.count)）"
                        Label(trashLabel, systemImage: "trash")
                    }

                    Divider()

                    Button {
                        HapticManager.cardTap()
                        showSettingsSheet = true
                    } label: {
                        Label(
                            "同步与备份设置",
                            systemImage: isUsingCloudKit ? "icloud.fill" : "gearshape.fill"
                        )
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))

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
    }

    // MARK: - Horizontally Scrollable Capsules (Unlimited Future Categories)

    private var scrollableFilterCapsules: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                FilterCapsule(
                    title: L10n.tr("全部"),
                    count: cards.count,
                    isSelected: selectedCategory == nil
                ) {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        selectedCategory = nil
                    }
                }

                ForEach(CardCategory.allCases) { category in
                    let count = cards.filter { $0.category == category }.count
                    FilterCapsule(
                        title: category.displayName,
                        count: count,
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

    // MARK: - Contextual Single-Row Summary Bar (Replaces Fixed 2-Col Strip)

    @ViewBuilder
    private var contextualSummaryBar: some View {
        switch selectedCategory {
        case nil:
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(red: 0.56, green: 0.80, blue: 1.0))
                    Text(L10n.fmt("待用 %@ · 待出行 %lld 张", activeGiftCardSummary, activeTicketCount))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 6)

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isExpandedDeck.toggle()
                    }
                } label: {
                    Text(isExpandedDeck ? "收起叠放" : "展开全部")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.11), lineWidth: 0.8)
            )
            .transition(.opacity.combined(with: .scale(scale: 0.98)))

        case .giftCard:
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "giftcard.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color(red: 0.45, green: 0.72, blue: 1.0))
                        Text(activeGiftCardSummaryTitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    Text(activeGiftCardSummary)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 8)

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isExpandedDeck.toggle()
                    }
                } label: {
                    Text(isExpandedDeck ? "收起叠放" : "展开全部")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
            )
            .transition(.opacity.combined(with: .scale(scale: 0.98)))

        case .trainTicket:
            Button {
                HapticManager.cardTap()
                showFootprintSheet = true
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "tram.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.72))
                            Text(L10n.fmt("待出行 %lld 张 · 已点亮 %lld 座车站", activeTicketCount, railwayStationCount))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }
                        Text("铁路足迹与纪念邮戳墙")
                            .font(.system(size: 16.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 4) {
                        Text("足迹馆")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.12), in: Capsule())
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
        }
    }

    // MARK: - Safe-Header Stacked Deck (Zero Clipped Text)

    private var cardStackArea: some View {
        let items = filteredCards
        return Group {
            if items.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                    Text("卡册还是空的")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Text("点击右上角 + 添加你的第一张礼品卡或火车票")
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
                .padding(.top, 4)
                .padding(.bottom, isExpandedDeck ? 20 : 120)
            }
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

private struct FilterCapsule: View {
    let title: String
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .opacity(isSelected ? 0.85 : 0.5)
            }
            .foregroundStyle(isSelected ? .black : .white.opacity(0.84))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? Color.white : Color.white.opacity(0.09), in: Capsule())
        }
    }
}
