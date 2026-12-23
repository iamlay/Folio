import SwiftUI

struct CardDetailOverlay: View {
    @Binding var card: FolioCard
    var allTickets: [PrintableTicketItem]
    var heroID: String
    var namespace: Namespace.ID
    var onUpdate: (FolioCard) -> Void
    var onDelete: (FolioCard) -> Void
    var onReplayMoviePrint: ((FolioCard, MovieTicketPayload) -> Void)? = nil
    var onDismiss: () -> Void

    private let motion = MotionManager.shared
    @State private var motionToken: UUID? = nil
    @State private var motionStartTask: Task<Void, Never>? = nil
    @State private var isMotionReady = false
    @State private var isFlipped = false
    @State private var hasFlippedOnce = false
    @State private var isUnlocked = false
    @State private var dragOffset: CGFloat = 0
    @State private var chromeVisible = false
    @State private var isDismissing = false
    @State private var showCopyToast = false
    @State private var copyToastMessage = "兑换码已复制"
    @State private var showPrintSheet = false
    @State private var showEditSheet = false
    @State private var showDeleteConfirm = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    var body: some View {
        let dragFade = max(0.0, 1.0 - min(0.75, abs(dragOffset) / 450.0))
        let backdropOpacity = chromeVisible ? dragFade : 0.0

        ZStack {
            // Pure GPU-composited scrim (avoids per-frame real-time CABackdropLayer blur stalls)
            (palette.isLight ? Color.black.opacity(0.42) : Color.black.opacity(0.76))
                .opacity(backdropOpacity)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            VStack(spacing: 24) {
                Spacer()

                // 3D Flippable Card
                ZStack {
                    // Front
                    CardFrontRouterView(
                        card: card,
                        motion: (isMotionReady && !isFlipped && !isDismissing) ? motion : nil
                    )
                    .equatable()
                    .opacity(isFlipped ? 0 : 1)
                    .rotation3DEffect(
                        .degrees(isFlipped ? 180 : 0),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.45
                    )

                    // Back (lazily mounted on first flip to keep open hero transition 120fps)
                    if hasFlippedOnce || isFlipped {
                        cardBackView
                            .opacity(isFlipped ? 1 : 0)
                            .rotation3DEffect(
                                .degrees(isFlipped ? 0 : -180),
                                axis: (x: 0, y: 1, z: 0),
                                perspective: 0.45
                            )
                    }
                }
                .matchedGeometryEffect(id: heroID, in: namespace)
                .padding(.horizontal, 20)
                .offset(y: dragOffset)
                .modifier(MotionTiltModifier(motion: motion, enabled: isMotionReady && !reduceMotion && !isDismissing))
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard !isDismissing else { return }
                            if value.translation.height > 0 {
                                dragOffset = value.translation.height * 0.72
                            }
                        }
                        .onEnded { value in
                            guard !isDismissing else { return }
                            if value.translation.height > 120 {
                                dismiss()
                            } else {
                                withAnimation(FolioMotion.heroSpring) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
                .onTapGesture {
                    flipCard()
                }

                // Controls Pill
                HStack(spacing: 14) {
                    Button {
                        flipCard()
                    } label: {
                        Label(isFlipped ? "查看正面" : "翻转背面", systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(palette.chromePillFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }

                    Button {
                        HapticManager.cardTap()
                        showEditSheet = true
                    } label: {
                        Label("编辑", systemImage: "pencil")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(palette.chromePillFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }
                    .accessibilityLabel("编辑卡片")

                    Button(role: .destructive) {
                        HapticManager.cardTap()
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.accentDestructive)
                            .frame(width: 44, height: 44)
                            .background(palette.chromePillFill, in: Circle())
                            .overlay(Circle().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }
                    .accessibilityLabel("删除卡片")
                    .confirmationDialog(
                        "将「\(card.title)」移入废纸篓？",
                        isPresented: $showDeleteConfirm,
                        titleVisibility: .visible
                    ) {
                        Button("移入废纸篓", role: .destructive) {
                            HapticManager.stampImpact()
                            onDelete(card)
                        }
                        Button("取消", role: .cancel) {}
                    } message: {
                        Text("卡片将在废纸篓保留 30 天，期间随时可以恢复。")
                    }

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                            .frame(width: 44, height: 44)
                            .background(palette.chromePillFill, in: Circle())
                            .overlay(Circle().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }
                    .accessibilityLabel("关闭")
                }
                .opacity(chromeVisible ? 1 : 0)
                .offset(y: chromeVisible ? 0 : 14)

                // Subtle hint
                Text(isFlipped ? "轻点卡片翻回正面 · 下拉收起" : "轻点卡片翻转查看敏感信息 / 印章与打印")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
                    .opacity(chromeVisible ? 1 : 0)

                Spacer()
            }

            // Copy confirmation toast
            if showCopyToast {
                VStack {
                    Spacer()
                    Label(copyToastMessage, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(palette.chromePillFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                        .padding(.bottom, 50)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .allowsHitTesting(!isDismissing)
        .sheet(isPresented: $showPrintSheet) {
            if card.category == .trainTicket || card.category == .movieTicket {
                TicketPrintPreviewSheet(
                    currentCard: card,
                    allTickets: allTickets
                )
            }
        }
        .sheet(isPresented: $showEditSheet) {
            CardEditorSheet(
                existingCard: card,
                onSave: { updated in
                    onUpdate(updated)
                },
                onDelete: { deleted in
                    onDelete(deleted)
                }
            )
        }
        .onAppear {
            isDismissing = false
            scheduleMotionStart()
            withAnimation(.easeOut(duration: 0.22)) {
                chromeVisible = true
            }
        }
        .onDisappear {
            releaseMotion()
        }
        .onChange(of: scenePhase) { _, _ in
            updateMotionState()
        }
        .onChange(of: reduceMotion) { _, _ in
            updateMotionState()
        }
    }

    private func scheduleMotionStart() {
        motionStartTask?.cancel()
        isMotionReady = false
        guard !reduceMotion && scenePhase == .active else { return }
        motionStartTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled, !isDismissing else { return }
            isMotionReady = true
            updateMotionState()
        }
    }

    private func updateMotionState() {
        if isMotionReady && !reduceMotion && scenePhase == .active && !isDismissing {
            if motionToken == nil {
                motionToken = motion.beginUpdates()
            }
        } else {
            releaseMotion()
        }
    }

    private func releaseMotion() {
        motionStartTask?.cancel()
        motionStartTask = nil
        isMotionReady = false
        if let token = motionToken {
            motion.endUpdates(token)
            motionToken = nil
        }
    }

    @ViewBuilder
    private var cardBackView: some View {
        switch card.payload {
        case .giftCard(let payload):
            GiftCardBackView(
                card: card,
                payload: payload,
                isUnlocked: $isUnlocked,
                onCopy: {
                    showToast("兑换码已复制")
                },
                onToggleUsed: {
                    HapticManager.stampImpact()
                    withAnimation(FolioMotion.stampSpring) {
                        if card.status == .used {
                            card.status = .active
                            card.redeemedDate = nil
                        } else {
                            card.status = .used
                            card.redeemedDate = Date()
                        }
                    }
                }
            )
        case .trainTicket(let payload):
            TrainTicketBackView(
                card: card,
                payload: payload,
                onTogglePostmark: {
                    HapticManager.stampImpact()
                    withAnimation(FolioMotion.stampSpring) {
                        var updated = payload
                        updated.hasPostmark.toggle()
                        card.payload = .trainTicket(updated)
                    }
                },
                onPrintPreview: {
                    HapticManager.cardTap()
                    showPrintSheet = true
                }
            )
        case .movieTicket(let payload):
            MovieTicketBackView(
                card: card,
                payload: payload,
                onToggleStamp: {
                    HapticManager.stampImpact()
                    withAnimation(FolioMotion.stampSpring) {
                        var updated = payload
                        updated.hasWatchedStamp.toggle()
                        card.payload = .movieTicket(updated)
                    }
                },
                onToggleStubTear: {
                    HapticManager.printerTear()
                    withAnimation(FolioMotion.stampSpring) {
                        var updated = payload
                        updated.isStubTorn.toggle()
                        card.payload = .movieTicket(updated)
                    }
                },
                onUpdateRating: { rating in
                    var updated = payload
                    updated.rating = rating
                    card.payload = .movieTicket(updated)
                },
                onReplayPrint: {
                    HapticManager.cardTap()
                    let currentCard = card
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(260))
                        onReplayMoviePrint?(currentCard, payload)
                    }
                },
                onPrintPreview: {
                    HapticManager.cardTap()
                    showPrintSheet = true
                },
                onCopyTicketCode: {
                    showToast("取票码已复制")
                }
            )
        }
    }

    private func showToast(_ message: String) {
        copyToastMessage = message
        withAnimation(FolioMotion.deckSpring) {
            showCopyToast = true
        }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeOut(duration: 0.25)) {
                showCopyToast = false
            }
        }
    }

    private func flipCard() {
        guard !isDismissing else { return }
        HapticManager.cardFlip()
        if !hasFlippedOnce {
            hasFlippedOnce = true
        }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : FolioMotion.flipSpring) {
            isFlipped.toggle()
        }
    }

    private func dismiss() {
        guard !isDismissing else { return }
        isDismissing = true
        HapticManager.cardTap()
        releaseMotion()
        isUnlocked = false
        withAnimation(.easeOut(duration: 0.16)) {
            chromeVisible = false
        }
        withAnimation(FolioMotion.heroSpring) {
            isFlipped = false
            dragOffset = 0
            onDismiss()
        }
    }
}
