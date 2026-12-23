import SwiftUI

/// Foliot-native Cinema Thermal Ticket Printer Ceremony:
/// Preserves the tactile multi-stage receipt-printing interaction (stepper feed synced with marquee progress,
/// cutter glint, commemorative stamp slam, pull-to-tear perforation bridge, and Z-layered tuck into folder)
/// while speaking 100% Foliot's quiet, collector-grade design language:
/// - Native Foliot dual canvas (Ebony Dark / Warm Silk Stationery) with subtle cinema projector vignette
/// - Anodized Ebony / Ceramic Silk cinema kiosk bezel with a dark Theater Marquee OLED display
/// - Restrained metallic/ink tactile keycap (Ebony Ink & Champagne Gold accents, no toy-like bright plastics)
/// - Unified Foliot vermilion-crimson commemorative stamp matching Train Ticket postmarks
/// - Bottom pocket faithfully extending Foliot's Home `FolioFolderPocketCard` geometry & palette
struct MovieTicketPrinterOverlay: View {
    let items: [MovieRecordItem]
    let movieCount: Int
    var existingMovieCards: [FolioCard] = []
    var onComplete: () -> Void

    init(
        items: [MovieRecordItem],
        movieCount: Int,
        existingMovieCards: [FolioCard] = [],
        onComplete: @escaping () -> Void
    ) {
        self.items = items
        self.movieCount = movieCount
        self.existingMovieCards = existingMovieCards
        self.onComplete = onComplete
    }

    init(
        card: FolioCard,
        payload: MovieTicketPayload,
        movieCount: Int,
        existingMovieCards: [FolioCard] = [],
        onComplete: @escaping () -> Void
    ) {
        self.items = [MovieRecordItem(id: card.id, card: card, payload: payload)]
        self.movieCount = movieCount
        self.existingMovieCards = existingMovieCards
        self.onComplete = onComplete
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum PrinterPhase: Equatable {
        case warmup
        case printing
        case stamping
        case readyToTear
        case collecting
        case archived
    }

    @State private var currentIndex: Int = 0
    @State private var tuckedQueueCards: [FolioCard] = []
    @State private var isReplaying = false
    @State private var phase: PrinterPhase = .warmup
    @State private var printStartDate: Date = Date()
    @State private var lastTriggeredStep: Int = -1
    @State private var cutterFlashProgress: CGFloat = -0.25
    @State private var dragDistance: CGFloat = 0
    @State private var hasTornTopEdge = false
    @State private var stampRevealed = false
    @State private var stampScale: CGFloat = 2.0
    @State private var stampOpacity: Double = 0
    @State private var showTearBridge = false

    // Tuck-into-pocket motion states
    @State private var tearLiftY: CGFloat = 0
    @State private var tuckProgress: CGFloat = 0
    @State private var isTuckedBehindLip = false
    @State private var pocketBounce = false
    @State private var displayedCount: Int = 0
    @State private var buttonPressed = false

    @State private var isSoundEnabled = FolioSoundPreference.isPrinterSoundEnabled
    @State private var overlayOpacity: Double = 0
    @State private var machineOffsetY: CGFloat = -44
    @State private var sequenceTask: Task<Void, Never>? = nil

    private let warmupDuration: TimeInterval = 0.30
    private let feedDuration: TimeInterval = 1.64
    private let totalSteps = 10
    private let marqueeSegments = 14
    private let tearThreshold: CGFloat = 64

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private var isLight: Bool {
        palette.isLight
    }

    private var activeItem: MovieRecordItem {
        items[min(max(0, currentIndex), max(0, items.count - 1))]
    }

    private var card: FolioCard {
        activeItem.card
    }

    private var payload: MovieTicketPayload {
        activeItem.payload
    }

    private var hasNextInQueue: Bool {
        currentIndex + 1 < items.count
    }

    /// Up to 2 other movie cards already in the folder (plus tickets already tucked in this print batch).
    private var backgroundPocketCards: [FolioCard] {
        let pendingIDs = Set(items.dropFirst(currentIndex).map(\.id))
        let prior = tuckedQueueCards.reversed() + existingMovieCards.filter { !pendingIDs.contains($0.id) }
        var unique: [FolioCard] = []
        for item in prior where !unique.contains(where: { $0.id == item.id }) {
            unique.append(item)
            if unique.count == 2 { break }
        }
        return unique
    }

    var body: some View {
        ZStack {
            // 1. Native Foliot Canvas + Subtle Cinema Projector Spotlight Atmosphere
            FoliotCinemaStageBackground(palette: palette)
                .ignoresSafeArea()
                .opacity(overlayOpacity)

            GeometryReader { geo in
                let stageHeight = geo.size.height
                let stageWidth = geo.size.width
                let ticketWidth = min(stageWidth - 44, 346)
                let ticketHeight = ticketWidth / 1.586

                // Vertical anchors
                let topNavHeight: CGFloat = 52
                let machineTopY: CGFloat = topNavHeight + 12
                let machineHeight: CGFloat = 144
                let slotLineY: CGFloat = machineTopY + machineHeight - 13
                let pocketWidth: CGFloat = min(stageWidth - 72, 290)
                let pocketHeight: CGFloat = 114
                let pocketCenterY: CGFloat = max(slotLineY + ticketHeight + 82, stageHeight - 122)

                ZStack(alignment: .top) {
                    // MARK: - Minimal Foliot Chrome Top Bar
                    HStack {
                        Button {
                            finishImmediately()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                                .frame(width: 38, height: 38)
                                .background(palette.chromePillFill, in: Circle())
                                .overlay(Circle().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                        }
                        .accessibilityLabel("关闭出票机")

                        Spacer()

                        HStack(spacing: 6) {
                            Image(systemName: "ticket.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.accentGold)
                            Text("电影出票机")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                            if items.count > 1 {
                                Text("\(min(currentIndex + 1, items.count))/\(items.count)")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(palette.accentGold)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2)
                                    .background(palette.accentGold.opacity(isLight ? 0.14 : 0.18), in: Capsule())
                                    .contentTransition(.numericText())
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(palette.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.8))

                        Spacer()

                        Button {
                            isSoundEnabled.toggle()
                            FolioSoundPreference.isPrinterSoundEnabled = isSoundEnabled
                            HapticManager.cardTap()
                            if isSoundEnabled {
                                ThermalPrinterAudioEngine.shared.prepareIfNeeded()
                                ThermalPrinterAudioEngine.shared.playButtonClick()
                            }
                        } label: {
                            Image(systemName: isSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(isSoundEnabled ? palette.primaryText : palette.tertiaryText)
                                .frame(width: 38, height: 38)
                                .background(palette.chromePillFill, in: Circle())
                                .overlay(Circle().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                        }
                        .accessibilityLabel(isSoundEnabled ? "关闭打印音效" : "开启打印音效")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .zIndex(20)

                    // MARK: - Quiet Archived Caption (between kiosk & folder after tuck-in)
                    if phase == .archived {
                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.accentMint)
                                Text(
                                    items.count > 1
                                        ? L10n.fmt("共 %lld 张电影票已全部收好", items.count)
                                        : L10n.tr("这张电影票已收好")
                                )
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.primaryText)
                            }
                            Text("可再次点击「打印」重温出票，票夹只保留一份")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .offset(y: slotLineY + 48)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .zIndex(1)
                    }

                    // MARK: - Foliot Native Folder Pocket BACK Layer (zIndex 2)
                    foliotFolderPocketBack(width: pocketWidth, height: pocketHeight)
                        .position(x: stageWidth / 2, y: pocketCenterY)
                        .scaleEffect(pocketBounce ? 1.045 : 1.0)
                        .animation(FolioMotion.deckSpring, value: pocketBounce)
                        .zIndex(2)

                    // MARK: - Emerging / Tearing / Tucking Movie Ticket Layer
                    TimelineView(.animation(paused: phase != .printing && phase != .warmup)) { timeline in
                        let metrics = computeFeedMetrics(at: timeline.date)
                        let currentBridgeHeight: CGFloat = showTearBridge ? 26 : 0
                        let hangingTopY = slotLineY + currentBridgeHeight + resistedDragY
                        let hiddenTopY = slotLineY - ticketHeight - 10
                        let feedTopY = hiddenTopY + CGFloat(metrics.progress) * (hangingTopY - hiddenTopY)

                        // Settles cleanly peeking out of Foliot's folder pocket
                        let targetCenterY = pocketCenterY - pocketHeight * 0.26
                        let hangingCenterY = feedTopY + ticketHeight / 2
                        let activeCenterY: CGFloat = (phase == .collecting || phase == .archived)
                            ? hangingCenterY + tearLiftY + (targetCenterY - hangingCenterY) * tuckProgress
                            : hangingCenterY

                        let activeScale: CGFloat = (phase == .collecting || phase == .archived)
                            ? 1.0 - (0.44 * tuckProgress)
                            : 1.0

                        let activeRotation: Double = (phase == .collecting || phase == .archived)
                            ? (-2.2 * Double(sin(tuckProgress * .pi)))
                            : dragTiltDegrees

                        ZStack(alignment: .top) {
                            // 35mm Film-Motif Perforated Tear Bridge
                            if showTearBridge && phase == .readyToTear {
                                CinemaFilmTearBridgeView(
                                    width: ticketWidth - 8,
                                    isDarkPaper: !card.theme.isLightSurface,
                                    paperColors: card.theme.gradientColors,
                                    pullRatio: min(1, dragDistance / tearThreshold)
                                )
                                .position(x: stageWidth / 2, y: slotLineY + 13 + resistedDragY * 0.45)
                                .transition(.opacity)
                            }

                            // Emerging Movie Ticket + Unified Foliot Vermilion Stamp Ceremony
                            ZStack {
                                MovieTicketFrontView(
                                    card: card,
                                    payload: displayPayloadForTicket,
                                    isCompact: false,
                                    hasTornTopEdge: hasTornTopEdge
                                )

                                // Unified Foliot crimson commemorative seal slammed during「盖章中」
                                if stampRevealed && !payload.hasWatchedStamp {
                                    FoliotCinemaStampSeal(
                                        dateText: payload.formattedStampDate,
                                        isDarkPaper: !card.theme.isLightSurface
                                    )
                                    .rotationEffect(.degrees(-13))
                                    .scaleEffect(stampScale)
                                    .opacity(stampOpacity)
                                    .offset(x: ticketWidth * 0.14, y: -ticketHeight * 0.20)
                                    .allowsHitTesting(false)
                                }
                            }
                            .frame(width: ticketWidth, height: ticketHeight)
                            .rotation3DEffect(
                                .degrees(metrics.curlAngle),
                                axis: (x: 1, y: 0, z: 0),
                                anchor: .top,
                                perspective: 0.55
                            )
                            .rotationEffect(.degrees(activeRotation))
                            .scaleEffect(activeScale)
                            .position(x: stageWidth / 2 + metrics.jitterX, y: activeCenterY)
                            .gesture(pullToTearGesture)
                            .onChange(of: metrics.stepIndex) { _, newStep in
                                guard phase == .printing, newStep > lastTriggeredStep, newStep < totalSteps else { return }
                                lastTriggeredStep = newStep
                                HapticManager.printerStep(intensity: newStep % 2 == 0 ? 0.34 : 0.26)
                                ThermalPrinterAudioEngine.shared.playStep(index: newStep)
                            }

                            // Slot interior shadow cast across the paper emerging from the recessed slot
                            if phase == .printing || phase == .stamping || phase == .readyToTear {
                                LinearGradient(
                                    colors: [Color.black.opacity(0.45), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(width: ticketWidth, height: 15)
                                .position(x: stageWidth / 2, y: slotLineY + 7.5)
                                .allowsHitTesting(false)
                            }
                        }
                        .mask(alignment: .top) {
                            Rectangle()
                                .frame(width: stageWidth, height: stageHeight)
                                .offset(y: (phase == .collecting || phase == .archived) ? 0 : slotLineY)
                        }
                    }
                    .zIndex(isTuckedBehindLip ? 3 : 8)

                    // MARK: - Foliot Native Folder Pocket FRONT Lip Layer (zIndex 6 -> Ticket tucks BEHIND!)
                    Button {
                        if phase == .archived {
                            finishImmediately()
                        } else if phase == .readyToTear {
                            performTearAndCollect()
                        }
                    } label: {
                        foliotFolderPocketFrontLip(width: pocketWidth, height: pocketHeight)
                    }
                    .buttonStyle(.plain)
                    .position(x: stageWidth / 2, y: pocketCenterY)
                    .scaleEffect(pocketBounce ? 1.045 : 1.0)
                    .animation(FolioMotion.deckSpring, value: pocketBounce)
                    .zIndex(6)

                    // MARK: - Foliot Cinema Kiosk Printer Head (zIndex 10)
                    TimelineView(.animation(paused: phase != .printing && phase != .warmup)) { timeline in
                        let metrics = computeFeedMetrics(at: timeline.date)
                        foliotCinemaDispenserHead(marqueeProgress: metrics.lcdFillRatio)
                    }
                    .padding(.horizontal, 16)
                    .offset(y: machineTopY + machineOffsetY)
                    .zIndex(10)

                    // MARK: - Bottom Subtle Guidance / Done Action
                    VStack(spacing: 6) {
                        if phase == .readyToTear {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.to.line.compact")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(
                                    hasNextInQueue
                                        ? L10n.fmt("下拉撕票或点「收票」，随后继续打印第 %lld/%lld 张", currentIndex + 2, items.count)
                                        : L10n.tr("向下拖拽撕取票根，或轻按右侧「收票」键")
                                )
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 16)
                            .transition(.opacity)
                        } else if phase == .archived {
                            Button {
                                finishImmediately()
                            } label: {
                                Text("完成并返回票夹")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(palette.primaryButtonFg)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 10)
                                    .background(palette.primaryButtonBg, in: Capsule())
                                    .shadow(color: palette.pocketShadow, radius: 10, y: 4)
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .position(x: stageWidth / 2, y: min(stageHeight - 28, pocketCenterY + pocketHeight / 2 + 34))
                    .animation(.easeInOut(duration: 0.22), value: phase)
                    .zIndex(12)
                }
            }
            .opacity(overlayOpacity)
        }
        .onAppear {
            currentIndex = 0
            tuckedQueueCards = []
            isReplaying = false
            displayedCount = max(0, movieCount - items.count)
            startPrintCeremony()
        }
        .onDisappear {
            sequenceTask?.cancel()
        }
    }

    private var displayPayloadForTicket: MovieTicketPayload {
        var copy = payload
        if copy.hasWatchedStamp && !stampRevealed {
            copy.hasWatchedStamp = false
        }
        return copy
    }

    // MARK: - Foliot-Native Cinema Kiosk Head (Anodized Ebony / Ceramic Silk + Theater Marquee OLED)

    private func foliotCinemaDispenserHead(marqueeProgress: Double) -> some View {
        // Harmonizes directly with Foliot's Ebony Dark (#202F39) and Warm Silk (#FCFBF7 / #EFE7D8)
        let chassisTop = isLight
            ? Color(red: 0.978, green: 0.969, blue: 0.945)
            : Color(red: 0.141, green: 0.192, blue: 0.231)
        let chassisBottom = isLight
            ? Color(red: 0.925, green: 0.902, blue: 0.855)
            : Color(red: 0.082, green: 0.114, blue: 0.145)
        let chassisRimTop = isLight
            ? Color.white.opacity(0.92)
            : Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.24)
        let chassisRimBottom = isLight
            ? Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.14)
            : Color.black.opacity(0.50)

        // Theater Marquee OLED Display (always crisp dark theater slate with warm champagne-amber & ivory text)
        let oledBgTop = Color(red: 0.075, green: 0.098, blue: 0.125)
        let oledBgBottom = Color(red: 0.047, green: 0.063, blue: 0.082)
        let oledAmber = Color(red: 0.965, green: 0.808, blue: 0.494)
        let oledIvory = Color(red: 0.945, green: 0.960, blue: 0.975)

        // Refined Foliot Tactile Keycap: Ebony Ink when printing/idle, Champagne Gold glow when ready to collect
        let isReadyAccent = (phase == .readyToTear)
        let keyTopColor = isReadyAccent
            ? Color(red: 0.965, green: 0.824, blue: 0.545)
            : (isLight ? Color(red: 0.169, green: 0.239, blue: 0.286) : Color(red: 0.212, green: 0.286, blue: 0.341))
        let keyBottomColor = isReadyAccent
            ? Color(red: 0.855, green: 0.659, blue: 0.333)
            : (isLight ? Color(red: 0.106, green: 0.157, blue: 0.192) : Color(red: 0.133, green: 0.184, blue: 0.224))
        let keyDepthColor = isReadyAccent
            ? Color(red: 0.620, green: 0.455, blue: 0.188)
            : Color(red: 0.043, green: 0.067, blue: 0.086)
        let keyForeground: Color = isReadyAccent
            ? Color(red: 0.118, green: 0.110, blue: 0.086)
            : Color(red: 0.965, green: 0.973, blue: 0.980)

        return VStack(spacing: 10) {
            // Row 1: Foliot Cinema Emblem + Hairline Spec + Status & Jewel LED
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text("FOLIOT")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(palette.primaryText)
                    Text("CINEMA")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(palette.accentGold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(palette.accentGold.opacity(isLight ? 0.14 : 0.16), in: Capsule())
                }

                Spacer()

                // Subtle acoustic grille dots (refined industrial micro-perforation, distinct from vertical slits)
                HStack(spacing: 3.5) {
                    ForEach(0..<5, id: \.self) { _ in
                        VStack(spacing: 3.5) {
                            Circle().fill(palette.tertiaryText.opacity(0.65)).frame(width: 2.2, height: 2.2)
                            Circle().fill(palette.tertiaryText.opacity(0.65)).frame(width: 2.2, height: 2.2)
                        }
                    }
                }
                .padding(.trailing, 4)

                // Live Status + Jewel LED
                HStack(spacing: 6) {
                    Text(statusDisplayText)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.secondaryText)
                        .contentTransition(.opacity)

                    ZStack {
                        Circle()
                            .fill(ledColor.opacity(0.28))
                            .frame(width: 14, height: 14)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [.white.opacity(0.88), ledColor, ledColor.opacity(0.85)],
                                    center: UnitPoint(x: 0.35, y: 0.3),
                                    startRadius: 0.5,
                                    endRadius: 5.5
                                )
                            )
                            .frame(width: 8.5, height: 8.5)
                            .shadow(color: ledColor.opacity(0.75), radius: 4)
                    }
                }
            }

            // Row 2: Theater Marquee OLED Screen + Refined Foliot Keycap
            HStack(spacing: 10) {
                // Dark Cinema Marquee OLED Display
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text(payload.formattedStampDate)
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(oledAmber)
                        Text("·")
                            .foregroundStyle(oledIvory.opacity(0.4))
                        Text(payload.formattedTime)
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(oledIvory)
                        Spacer(minLength: 4)
                        Text(payload.primaryFormatBadge)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(oledAmber.opacity(0.92))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(oledAmber.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .lineLimit(1)
                    }

                    if phase == .warmup || phase == .printing {
                        // Sleek Amber-Gold Cinema Marquee Progress Bar (14 micro-bars)
                        let litCount = Int(round(marqueeProgress * Double(marqueeSegments)))
                        HStack(spacing: 3) {
                            ForEach(0..<marqueeSegments, id: \.self) { idx in
                                Capsule()
                                    .fill(idx < litCount ? oledAmber : oledIvory.opacity(0.14))
                                    .frame(height: 6)
                                    .shadow(color: idx < litCount ? oledAmber.opacity(0.45) : .clear, radius: 2)
                            }
                        }
                        .padding(.vertical, 2)
                    } else {
                        HStack(spacing: 6) {
                            Text(payload.movieTitle)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(oledIvory.opacity(0.90))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(payload.seatLabel)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(oledAmber.opacity(0.90))
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [oledBgTop, oledBgBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(Color.white.opacity(isLight ? 0.14 : 0.10), lineWidth: 0.9)
                        )
                )

                // Restrained Tactile Metallic / Champagne Gold Action Key
                Button {
                    handleHardwareButtonTap()
                } label: {
                    VStack(spacing: 2.5) {
                        Image(systemName: hardwareButtonIcon)
                            .font(.system(size: 14.5, weight: .bold))
                        Text(hardwareButtonLabel)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(keyForeground)
                    .frame(width: 68, height: 56)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(keyDepthColor)
                                .offset(y: buttonPressed ? 0.5 : 2.5)
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [keyTopColor, keyBottomColor],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(.white.opacity(isReadyAccent ? 0.45 : 0.18), lineWidth: 0.9)
                                )
                                .offset(y: buttonPressed ? 2 : 0)
                        }
                    )
                    .shadow(
                        color: isReadyAccent ? palette.accentGold.opacity(0.28) : .black.opacity(0.22),
                        radius: 6,
                        y: 3
                    )
                }
                .buttonStyle(.plain)
                .disabled(phase == .collecting)
            }

            // Row 3: Recessed Thermal Paper Slot with Metallic Cutter Lip
            ZStack {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.025, green: 0.035, blue: 0.045),
                                Color(red: 0.11, green: 0.14, blue: 0.17)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 10.5)
                    .overlay(
                        Capsule()
                            .strokeBorder(palette.border, lineWidth: 0.8)
                    )

                // Silver cutter glint sweep during「盖章中 / 切纸」
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.88), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 48)
                    .offset(x: geo.size.width * cutterFlashProgress)
                    .opacity(phase == .stamping ? 1 : 0)
                }
                .frame(height: 10.5)
                .clipShape(Capsule())
            }
            .padding(.top, 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 13)
        .padding(.bottom, 12)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [chassisTop, chassisBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [chassisRimTop, chassisRimBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: palette.pocketShadow, radius: 22, y: 12)
    }

    private var statusDisplayText: String {
        switch phase {
        case .warmup: return "预热中"
        case .printing: return "出纸中"
        case .stamping: return "盖章中"
        case .readyToTear: return "可收票"
        case .collecting: return "收票中"
        case .archived: return "就绪"
        }
    }

    private var ledColor: Color {
        switch phase {
        case .warmup, .printing, .stamping, .collecting:
            return palette.accentGold
        case .readyToTear, .archived:
            return palette.accentMint
        }
    }

    private var hardwareButtonIcon: String {
        switch phase {
        case .warmup, .printing, .stamping, .collecting:
            return "ellipsis"
        case .readyToTear:
            return "tray.and.arrow.down.fill"
        case .archived:
            return "printer.fill"
        }
    }

    private var hardwareButtonLabel: String {
        switch phase {
        case .warmup, .printing, .stamping:
            return "跳过"
        case .readyToTear:
            return "收票"
        case .collecting:
            return "收票中"
        case .archived:
            return "打印"
        }
    }

    // MARK: - Foliot-Native Folder Pocket (Matches Home `FolioFolderPocketCard` Palette & Geometry)

    private func foliotFolderPocketBack(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .top) {
            // Unified Foliot Ebony Dark / Warm Silk pocket shell interior
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.pocketShellTop, palette.pocketShellBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width, height: height)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(palette.pocketBorder, lineWidth: 0.9)
                )
                .shadow(color: palette.pocketShadow, radius: 16, y: 8)

            // Existing movie tickets peeking out in a warm fan
            ZStack {
                if backgroundPocketCards.isEmpty {
                    MiniPocketStubPlaceholder(title: "FOLIOT", subtitle: "CINEMA", tint: Color(red: 0.96, green: 0.94, blue: 0.89))
                        .frame(width: width * 0.48, height: 68)
                        .rotationEffect(.degrees(-7.5))
                        .offset(x: -width * 0.18, y: -18)
                    MiniPocketStubPlaceholder(title: "ADMIT ONE", subtitle: "ARCHIVE", tint: Color(red: 0.97, green: 0.89, blue: 0.86))
                        .frame(width: width * 0.48, height: 68)
                        .rotationEffect(.degrees(7.0))
                        .offset(x: width * 0.18, y: -14)
                } else {
                    ForEach(Array(backgroundPocketCards.enumerated()), id: \.element.id) { idx, existingCard in
                        if case .movieTicket(let existingPayload) = existingCard.payload {
                            MovieTicketFrontView(card: existingCard, payload: existingPayload, isCompact: true)
                                .frame(width: width * 0.54)
                                .rotationEffect(.degrees(idx == 0 ? -7.5 : 7.5))
                                .offset(x: idx == 0 ? -width * 0.19 : width * 0.19, y: idx == 0 ? -24 : -18)
                                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                        }
                    }
                }
            }
            .offset(y: -4)
        }
        .frame(width: width, height: height)
    }

    private func foliotFolderPocketFrontLip(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Foliot Ebony Dark / Warm Silk matte pocket front lip with gentle concave thumb-notch
            FoliotPocketFrontLipShape(cornerRadius: 22, dipDepth: 10)
                .fill(
                    LinearGradient(
                        colors: [palette.pocketLipTop, palette.pocketLipBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Signature Foliot razor-crisp lip hairline highlight
            FoliotPocketFrontLipShape(cornerRadius: 22, dipDepth: 10)
                .stroke(palette.pocketLipHairline, lineWidth: 0.95)

            // Subtle inner recessed frame (quiet tactile precision instead of stitched wallet)
            FoliotPocketFrontLipShape(cornerRadius: 17, dipDepth: 8)
                .stroke(palette.pocketBorder.opacity(0.65), lineWidth: 0.65)
                .padding(5)

            // Home-Consistent Folder Label + Count Capsule
            HStack(spacing: 8) {
                Image(systemName: "ticket.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.accentCrimson)

                Text("我的电影票夹")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)

                Text("\(displayedCount)")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(palette.surfaceStrong, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.6))
                    .contentTransition(.numericText())
            }
            .offset(y: 7)
        }
        .frame(width: width, height: height * 0.80)
        .offset(y: height * 0.10)
    }

    // MARK: - Stepper Motor Kinematics & Marquee Sync

    private struct FeedMetrics {
        let progress: Double
        let lcdFillRatio: Double
        let stepIndex: Int
        let jitterX: CGFloat
        let curlAngle: Double
    }

    private func computeFeedMetrics(at date: Date) -> FeedMetrics {
        if phase == .warmup {
            let elapsed = max(0, date.timeIntervalSince(printStartDate))
            let warmRatio = min(0.14, (elapsed / warmupDuration) * 0.14)
            return FeedMetrics(progress: 0, lcdFillRatio: warmRatio, stepIndex: -1, jitterX: 0, curlAngle: 8)
        }
        guard phase == .printing else {
            return FeedMetrics(progress: 1.0, lcdFillRatio: 1.0, stepIndex: totalSteps, jitterX: 0, curlAngle: 0)
        }

        let elapsed = max(0, date.timeIntervalSince(printStartDate))
        let rawU = min(1.0, elapsed / feedDuration)
        let marqueeFill = 0.14 + rawU * 0.86

        if reduceMotion {
            return FeedMetrics(progress: rawU, lcdFillRatio: marqueeFill, stepIndex: Int(rawU * Double(totalSteps)), jitterX: 0, curlAngle: 0)
        }

        // 10-beat authentic thermal receipt stepper cadence
        let scaled = rawU * Double(totalSteps)
        let idx = min(totalSteps - 1, Int(floor(scaled)))
        let frac = scaled - Double(idx)
        let localEase = frac < 0.66
            ? sin((frac / 0.66) * (.pi / 2.0))
            : 1.0
        let stepped = min(1.0, (Double(idx) + localEase) / Double(totalSteps))

        let jitterX: CGFloat = (frac < 0.62 && rawU < 1.0)
            ? CGFloat(sin(elapsed * 92.0) * 0.55)
            : 0
        let curlAngle = (1.0 - stepped) * 8.0

        return FeedMetrics(progress: stepped, lcdFillRatio: marqueeFill, stepIndex: idx, jitterX: jitterX, curlAngle: curlAngle)
    }

    private var resistedDragY: CGFloat {
        guard dragDistance > 0 else { return 0 }
        if dragDistance < tearThreshold {
            return dragDistance * 0.54
        }
        return tearThreshold * 0.54 + (dragDistance - tearThreshold) * 0.82
    }

    private var dragTiltDegrees: Double {
        guard dragDistance > 0 else { return 0 }
        let ratio = min(1.0, Double(dragDistance / tearThreshold))
        return ratio * 2.4
    }

    // MARK: - Pull-to-Tear Gesture

    private var pullToTearGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard phase == .readyToTear else { return }
                let dy = max(0, value.translation.height)
                dragDistance = dy
                if dy >= tearThreshold {
                    performTearAndCollect()
                }
            }
            .onEnded { _ in
                guard phase == .readyToTear else { return }
                withAnimation(FolioMotion.deckSpring) {
                    dragDistance = 0
                }
            }
    }

    // MARK: - Hardware Button Action

    private func handleHardwareButtonTap() {
        ThermalPrinterAudioEngine.shared.playButtonClick()
        HapticManager.cardTap()

        withAnimation(.easeOut(duration: 0.08)) { buttonPressed = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(90))
            withAnimation(.easeOut(duration: 0.1)) { buttonPressed = false }
        }

        switch phase {
        case .warmup, .printing, .stamping:
            skipToReadyToTear()
        case .readyToTear:
            performTearAndCollect()
        case .archived:
            replayCeremony()
        case .collecting:
            break
        }
    }

    // MARK: - Ceremony Choreography

    private func startPrintCeremony() {
        ThermalPrinterAudioEngine.shared.prepareIfNeeded()

        withAnimation(.easeOut(duration: 0.22)) {
            overlayOpacity = 1
        }
        withAnimation(FolioMotion.deckSpring) {
            machineOffsetY = 0
        }

        if reduceMotion {
            stampRevealed = true
            stampScale = 1.0
            stampOpacity = 0.90
            showTearBridge = true
            phase = .readyToTear
            HapticManager.success()
            return
        }

        runPrintSequence()
    }

    private func replayCeremony() {
        sequenceTask?.cancel()
        isReplaying = true
        currentIndex = 0
        tuckedQueueCards = []
        resetPerTicketAnimationState()
        runPrintSequence()
    }

    private func resetPerTicketAnimationState() {
        hasTornTopEdge = false
        stampRevealed = false
        stampScale = 2.0
        stampOpacity = 0
        showTearBridge = false
        dragDistance = 0
        tearLiftY = 0
        tuckProgress = 0
        isTuckedBehindLip = false
        pocketBounce = false
    }

    private func runPrintSequence() {
        sequenceTask?.cancel()
        sequenceTask = Task { @MainActor in
            // Phase 1: Warm-up (预热中)
            printStartDate = Date()
            phase = .warmup
            HapticManager.printerWarmup()
            try? await Task.sleep(for: .milliseconds(Int(warmupDuration * 1000)))
            guard !Task.isCancelled else { return }

            // Phase 2: Stepper-motor thermal feed (出纸中)
            printStartDate = Date()
            lastTriggeredStep = -1
            phase = .printing
            try? await Task.sleep(for: .milliseconds(Int(feedDuration * 1000) + 40))
            guard !Task.isCancelled else { return }

            // Phase 3: Cutter glint + Foliot vermilion stamp slam (盖章中)
            phase = .stamping
            cutterFlashProgress = -0.25
            withAnimation(.easeOut(duration: 0.26)) {
                cutterFlashProgress = 1.15
            }
            ThermalPrinterAudioEngine.shared.playCutterSnap()
            HapticManager.printerCutter()

            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }

            stampRevealed = true
            stampScale = 2.0
            stampOpacity = 0
            HapticManager.stampImpact()
            ThermalPrinterAudioEngine.shared.playStampThud()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
                stampScale = 1.0
                stampOpacity = 0.90
            }

            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }

            // Phase 4: Reveal 35mm film-perforated tear bridge & ready (可收票)
            withAnimation(FolioMotion.deckSpring) {
                showTearBridge = true
                phase = .readyToTear
            }
        }
    }

    private func skipToReadyToTear() {
        sequenceTask?.cancel()
        stampRevealed = true
        stampScale = 1.0
        stampOpacity = 0.90
        withAnimation(FolioMotion.deckSpring) {
            showTearBridge = true
            phase = .readyToTear
        }
    }

    private func performTearAndCollect() {
        guard phase == .readyToTear else { return }
        sequenceTask?.cancel()

        phase = .collecting
        showTearBridge = false
        hasTornTopEdge = true
        dragDistance = 0

        HapticManager.printerTear()
        ThermalPrinterAudioEngine.shared.playPaperTear()

        // Stage A: Crisp release drop right off the slot cutter
        withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
            tearLiftY = 18
        }

        sequenceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { return }

            // Stage B: Tuck cleanly BEHIND Foliot pocket front lip (zIndex 3 < 6) into the fan!
            isTuckedBehindLip = true
            ThermalPrinterAudioEngine.shared.playPocketTuck()
            withAnimation(.spring(response: 0.56, dampingFraction: 0.84)) {
                tearLiftY = 0
                tuckProgress = 1.0
            }

            try? await Task.sleep(for: .milliseconds(420))
            guard !Task.isCancelled else { return }

            if !isReplaying {
                displayedCount = min(max(1, movieCount), displayedCount + 1)
            }
            pocketBounce = true
            HapticManager.success()

            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            pocketBounce = false

            if hasNextInQueue {
                // Keep the just-tucked ticket visible inside the pocket fan and immediately print the next ticket!
                if !tuckedQueueCards.contains(where: { $0.id == card.id }) {
                    tuckedQueueCards.append(card)
                }
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled else { return }

                currentIndex += 1
                resetPerTicketAnimationState()
                if reduceMotion {
                    stampRevealed = true
                    stampScale = 1.0
                    stampOpacity = 0.90
                    showTearBridge = true
                    phase = .readyToTear
                } else {
                    runPrintSequence()
                }
            } else {
                displayedCount = max(1, movieCount)
                withAnimation(.easeInOut(duration: 0.25)) {
                    phase = .archived
                }
            }
        }
    }

    private func finishImmediately() {
        sequenceTask?.cancel()
        HapticManager.cardTap()
        withAnimation(.easeOut(duration: 0.18)) {
            overlayOpacity = 0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            onComplete()
        }
    }
}

// MARK: - Foliot-Native Supporting Views

/// Pure Foliot dual canvas with a subtle top-center cinema projector light bloom (no notebook dot-grid).
private struct FoliotCinemaStageBackground: View {
    let palette: FolioThemePalette

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [palette.canvasTop, palette.canvasBottom],
                startPoint: .top,
                endPoint: .bottom
            )

            // Subtle warm cinema projection bloom behind the ticket stage
            RadialGradient(
                colors: [
                    palette.accentGold.opacity(palette.isLight ? 0.08 : 0.11),
                    palette.accentBlue.opacity(palette.isLight ? 0.03 : 0.05),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 20,
                endRadius: 340
            )
        }
    }
}

/// 35mm cinema sprocket-inspired tear bridge ("▪ ▪ ── 向下撕取电影票根 ── ▪ ▪")
private struct CinemaFilmTearBridgeView: View {
    let width: CGFloat
    let isDarkPaper: Bool
    let paperColors: [Color]
    let pullRatio: CGFloat

    var body: some View {
        let ink = isDarkPaper ? Color.white : Color.black
        ZStack {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            (paperColors.first ?? .white).opacity(0.95),
                            (paperColors.first ?? .white)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width, height: 26 + pullRatio * 6)

            HStack(spacing: 8) {
                // Left mini 35mm film sprocket holes
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 1).fill(ink.opacity(0.24)).frame(width: 4.5, height: 3.5)
                    RoundedRectangle(cornerRadius: 1).fill(ink.opacity(0.24)).frame(width: 4.5, height: 3.5)
                }

                PerforationDashLine()
                    .stroke(ink.opacity(0.28), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.5]))
                    .frame(height: 1)

                Text(pullRatio > 0.35 ? "继续下拉撕离票根" : "向下撕取电影票根")
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink.opacity(0.56))
                    .fixedSize()

                PerforationDashLine()
                    .stroke(ink.opacity(0.28), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.5]))
                    .frame(height: 1)

                // Right mini 35mm film sprocket holes
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 1).fill(ink.opacity(0.24)).frame(width: 4.5, height: 3.5)
                    RoundedRectangle(cornerRadius: 1).fill(ink.opacity(0.24)).frame(width: 4.5, height: 3.5)
                }
            }
            .padding(.horizontal, 12)
        }
        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
    }
}

private struct PerforationDashLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// Unified Foliot vermilion-crimson double-ring commemorative seal (matches `StationPostmarkView` on Train Tickets).
private struct FoliotCinemaStampSeal: View {
    let dateText: String
    let isDarkPaper: Bool

    private var stampColor: Color {
        isDarkPaper
            ? Color(red: 0.95, green: 0.78, blue: 0.46)
            : Color(red: 0.72, green: 0.22, blue: 0.24)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(isDarkPaper ? Color.black.opacity(0.24) : Color.white.opacity(0.28))
                .frame(width: 56, height: 56)
            Circle()
                .strokeBorder(stampColor.opacity(0.84), lineWidth: 1.9)
                .frame(width: 56, height: 56)
            Circle()
                .strokeBorder(stampColor.opacity(0.56), lineWidth: 0.85)
                .frame(width: 48, height: 48)

            VStack(spacing: 1) {
                Text("观影留念")
                    .font(.system(size: 7.2, weight: .bold))
                Text("ADMIT ONE")
                    .font(.system(size: 6.8, weight: .black, design: .rounded))
                Text(dateText)
                    .font(.system(size: 6.4, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(stampColor)
        }
    }
}

private struct FoliotPocketFrontLipShape: Shape {
    var cornerRadius: CGFloat = 22
    var dipDepth: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cr = cornerRadius

        // Top-left shoulder
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + 11))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + 16, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )

        // Subtle concave Foliot pocket opening lip
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - 16, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.minY + dipDepth * 2)
        )

        // Top-right shoulder
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + 11),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )

        // Right edge to bottom-right
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )

        // Bottom edge to bottom-left
        path.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        path.closeSubpath()
        return path
    }
}

private struct MiniPocketStubPlaceholder: View {
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(red: 0.14, green: 0.16, blue: 0.18))
            Text(subtitle)
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.14, green: 0.16, blue: 0.18).opacity(0.55))
            Spacer()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
    }
}
