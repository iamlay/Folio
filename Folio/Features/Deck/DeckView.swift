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
                motion: motion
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

    private var selectedCard: FolioCard? {
        guard let selectedCardID else { return nil }
        return cards.first(where: { $0.id == selectedCardID })
    }

    var body: some View {
        ZStack {
            // Atmospheric Wallet background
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
                VStack(alignment: .leading, spacing: 20) {
                    headerView
                    summaryStrip
                    filterCapsules
                    cardStackArea
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 100)
            }
            .scaleEffect(selectedCardID == nil ? 1 : 0.96)
            .allowsHitTesting(selectedCardID == nil)
            .animation(FolioMotion.heroSpring, value: selectedCardID)

            // Hero Detail Overlay
            if let card = selectedCard {
                let cardBinding = Binding<FolioCard>(
                    get: {
                        cards.first(where: { $0.id == card.id }) ?? card
                    },
                    set: { updated in
                        onUpdateCard(updated)
                    }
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
            CardEditorSheet(onSave: { newCard in
                withAnimation(FolioMotion.deckSpring) {
                    onCreateCard(newCard)
                }
            })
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

    private var headerView: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Foliot")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("电子票卡与数字藏品夹")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    HapticManager.cardTap()
                    showFootprintSheet = true
                } label: {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(red: 0.96, green: 0.78, blue: 0.45))
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.09), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                }
                .accessibilityLabel("铁路足迹与纪念邮戳墙")

                Button {
                    HapticManager.cardTap()
                    showSettingsSheet = true
                } label: {
                    Image(systemName: isUsingCloudKit ? "icloud.fill" : "gearshape.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.86))
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.09), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                }
                .accessibilityLabel("同步与备份设置")

                Button {
                    HapticManager.cardTap()
                    showTrashSheet = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(trashedCards.isEmpty ? 0.72 : 0.96))
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))

                        if !trashedCards.isEmpty {
                            Text("\(trashedCards.count)")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.red.opacity(0.9), in: Capsule())
                                .offset(x: 4, y: -3)
                        }
                    }
                }
                .accessibilityLabel("废纸篓，\(trashedCards.count) 张卡片")

                Button {
                    HapticManager.cardTap()
                    withAnimation(FolioMotion.deckSpring) {
                        isExpandedDeck.toggle()
                    }
                } label: {
                    Image(systemName: isExpandedDeck ? "rectangle.stack.fill" : "square.grid.2x2")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.09), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                }
                .accessibilityLabel(isExpandedDeck ? "切换为层叠视图" : "展开全部卡片")

                Button {
                    HapticManager.cardTap()
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 38, height: 38)
                        .background(Color.white, in: Circle())
                }
                .accessibilityLabel("添加新卡片")
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 12) {
            SummaryGlassCard(
                title: activeGiftCardSummaryTitle,
                value: activeGiftCardSummary,
                icon: "giftcard.fill",
                tint: Color(red: 0.45, green: 0.72, blue: 1.0)
            )
            Button {
                HapticManager.cardTap()
                showFootprintSheet = true
            } label: {
                SummaryGlassCard(
                    title: L10n.tr("待出行车票 · 足迹馆"),
                    value: L10n.fmt("%lld 张", activeTicketCount),
                    icon: "tram.fill",
                    tint: Color(red: 0.48, green: 0.88, blue: 0.72),
                    showsChevron: true
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var filterCapsules: some View {
        HStack(spacing: 10) {
            FilterCapsule(title: L10n.tr("全部"), count: cards.count, isSelected: selectedCategory == nil) {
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

            Spacer()
        }
    }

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
                LazyVStack(spacing: isExpandedDeck ? 18 : -118) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, card in
                        let isSelected = selectedCardID == card.id

                        ZStack {
                            Color.clear
                                .aspectRatio(1.586, contentMode: .fit)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)

                            if !isSelected {
                                CardFrontRouterView(
                                    card: card,
                                    isCompact: !isExpandedDeck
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
                .padding(.top, 6)
                .padding(.bottom, isExpandedDeck ? 20 : 130)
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

private struct SummaryGlassCard: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color
    var showsChevron: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                if showsChevron {
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.11), lineWidth: 0.8)
        )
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
