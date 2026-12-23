import SwiftUI

/// Realistic cinema self-service thermal ticket printer ceremony overlay:
/// Phase 1: Dispenser warm-up & amber LED
/// Phase 2: 8-step stepper-motor paper feeding with subtle mechanical jitter, thermal curl & sound/haptics
/// Phase 3: Auto-cutter blade glint & snap
/// Phase 4: Interactive pull-to-tear gesture with paper tension resistance & serrated torn top edge
/// Phase 5: Smooth fly-to-folder collection animation
struct MovieTicketPrinterOverlay: View {
    let card: FolioCard
    let payload: MovieTicketPayload
    let movieCount: Int
    var onComplete: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum PrinterPhase {
        case warmup
        case printing
        case cutting
        case readyToTear
        case tearing
        case collecting
    }

    @State private var phase: PrinterPhase = .warmup
    @State private var printStartDate: Date = Date()
    @State private var lastTriggeredStep: Int = -1
    @State private var cutterFlashProgress: CGFloat = -0.25
    @State private var cutterKickY: CGFloat = 0
    @State private var dragDistance: CGFloat = 0
    @State private var hasTornTopEdge = false
    @State private var collectOffset = CGSize.zero
    @State private var collectScale: CGFloat = 1.0
    @State private var collectOpacity: Double = 1.0
    @State private var collectRotation: Double = 0
    @State private var folderPopped = false
    @State private var isSoundEnabled = FolioSoundPreference.isPrinterSoundEnabled
    @State private var overlayOpacity: Double = 0
    @State private var machineOffsetY: CGFloat = -70
    @State private var sequenceTask: Task<Void, Never>? = nil

    private let warmupDuration: TimeInterval = 0.28
    private let feedDuration: TimeInterval = 1.52
    private let totalSteps = 8
    private let tearThreshold: CGFloat = 68

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    var body: some View {
        ZStack {
            // Atmospheric Backdrop
            (palette.isLight ? Color(red: 0.965, green: 0.945, blue: 0.910).opacity(0.95) : Color.black.opacity(0.86))
                .ignoresSafeArea()
                .opacity(overlayOpacity)

            VStack(spacing: 0) {
                // Top Bar: Sound Toggle & Skip
                HStack {
                    Button {
                        isSoundEnabled.toggle()
                        FolioSoundPreference.isPrinterSoundEnabled = isSoundEnabled
                        HapticManager.cardTap()
                        if isSoundEnabled {
                            ThermalPrinterAudioEngine.shared.prepareIfNeeded()
                            ThermalPrinterAudioEngine.shared.playStep(index: 0)
                        }
                    } label: {
                        Label(
                            isSoundEnabled ? "打印音效：开" : "打印音效：关",
                            systemImage: isSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(palette.chromePillFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }

                    Spacer()

                    Button {
                        finishImmediately()
                    } label: {
                        Text("跳过")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(palette.chromePillFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .opacity(overlayOpacity)

                Spacer(minLength: 16)

                // MARK: - Thermal Dispenser Head + Paper Emergence Viewport
                VStack(spacing: 0) {
                    dispenserMachineHead
                        .offset(y: machineOffsetY)
                        .zIndex(5)

                    // Paper Viewport (clipped cleanly right at the recessed cutter slot)
                    TimelineView(.animation(paused: phase != .printing)) { timeline in
                        let feedMetrics = computeFeedMetrics(at: timeline.date)

                        ZStack(alignment: .top) {
                            // Subtle warm thermal-head glow while printing
                            if phase == .warmup || phase == .printing {
                                LinearGradient(
                                    colors: [
                                        Color.orange.opacity(0.32),
                                        Color.orange.opacity(0.06),
                                        .clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 16)
                                .padding(.horizontal, 18)
                                .allowsHitTesting(false)
                                .zIndex(4)
                            }

                            // Slot interior drop shadow cast onto the emerging ticket
                            if phase != .tearing && phase != .collecting {
                                LinearGradient(
                                    colors: [Color.black.opacity(0.55), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 18)
                                .allowsHitTesting(false)
                                .zIndex(3)
                            }

                            // Emerging Movie Ticket
                            MovieTicketFrontView(
                                card: card,
                                payload: payload,
                                isCompact: false,
                                hasTornTopEdge: hasTornTopEdge
                            )
                            .padding(.horizontal, 20)
                            .padding(.top, 4)
                            .offset(
                                x: feedMetrics.jitterX + collectOffset.width,
                                y: ticketVerticalOffset(feedProgress: feedMetrics.progress) + cutterKickY + resistedDragY + collectOffset.height
                            )
                            .rotation3DEffect(
                                .degrees(feedMetrics.curlAngle),
                                axis: (x: 1, y: 0, z: 0),
                                anchor: .top,
                                perspective: 0.55
                            )
                            .rotationEffect(.degrees(dragTiltDegrees + collectRotation))
                            .scaleEffect(collectScale)
                            .opacity(collectOpacity)
                            .gesture(pullToTearGesture)
                            .onChange(of: feedMetrics.stepIndex) { _, newStep in
                                guard phase == .printing, newStep > lastTriggeredStep, newStep < totalSteps else { return }
                                lastTriggeredStep = newStep
                                HapticManager.printerStep(intensity: newStep % 2 == 0 ? 0.36 : 0.28)
                                ThermalPrinterAudioEngine.shared.playStep(index: newStep)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 290, alignment: .top)
                        .clipped(antialiased: false)
                    }
                    .padding(.top, -10)
                    .zIndex(2)
                }

                // Tear Guidance + Tension Progress Bar
                VStack(spacing: 8) {
                    if phase == .readyToTear {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 11, weight: .bold))
                            Text("向下轻拉撕取票根，或轻点下方收入票夹")
                                .font(.system(size: 12.5, weight: .medium))
                        }
                        .foregroundStyle(palette.primaryText.opacity(0.88))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(palette.chromePillFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.chromePillBorder, lineWidth: 0.8))
                        .transition(.opacity.combined(with: .move(edge: .top)))

                        // Pull-to-tear tension progress gauge
                        GeometryReader { geo in
                            let ratio = min(1, max(0, dragDistance / tearThreshold))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(palette.surfaceStrong)
                                Capsule()
                                    .fill(palette.accentMint)
                                    .frame(width: geo.size.width * ratio)
                            }
                        }
                        .frame(width: 120, height: 4)
                    } else if phase == .warmup || phase == .printing || phase == .cutting {
                        Text(phaseStatusHint)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                            .transition(.opacity)
                    }
                }
                .frame(height: 52)
                .animation(.easeInOut(duration: 0.22), value: phase)

                Spacer(minLength: 16)

                // Bottom Bar: Movie Folder Target + One-Tap Collect Button
                HStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "ticket.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.accentGold)
                            .frame(width: 34, height: 34)
                            .background(palette.accentGold.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text("电影票夹")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                            Text(L10n.fmt("已收纳 %lld 张", folderPopped ? movieCount : max(0, movieCount - 1)))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                                .contentTransition(.numericText())
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(palette.chromePillFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.chromePillBorder, lineWidth: 0.8)
                    )
                    .scaleEffect(folderPopped ? 1.08 : 1.0)
                    .animation(FolioMotion.deckSpring, value: folderPopped)

                    Spacer()

                    Button {
                        performTearAndCollect()
                    } label: {
                        Text("撕下并收入票夹")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryButtonFg)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(palette.primaryButtonBg, in: Capsule())
                            .shadow(color: palette.pocketShadow, radius: 10, y: 5)
                    }
                    .disabled(phase != .readyToTear)
                    .opacity(phase == .readyToTear ? 1.0 : 0.35)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
                .opacity(overlayOpacity)
            }
        }
        .onAppear {
            startPrintCeremony()
        }
        .onDisappear {
            sequenceTask?.cancel()
        }
    }

    // MARK: - Hardware Dispenser Head

    private var dispenserMachineHead: some View {
        VStack(spacing: 10) {
            HStack {
                Text("FOLIOT · THERMAL KIOSK 80")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.76))

                Spacer()

                HStack(spacing: 6) {
                    Text(ledStatusCode)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(ledColor)
                    Circle()
                        .fill(ledColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: ledColor.opacity(0.85), radius: 5)
                }
            }

            // Recessed Paper Slot + Serrated Metal Cutter Bar
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.02, green: 0.03, blue: 0.04),
                                Color(red: 0.08, green: 0.10, blue: 0.13)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 22)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                    )

                // Metal Cutter Serrated Teeth
                SerratedCutterBarShape(toothWidth: 7, toothHeight: 4.5)
                    .fill(Color(red: 0.44, green: 0.49, blue: 0.56).opacity(0.85))
                    .frame(height: 5)
                    .padding(.horizontal, 6)

                // Cutter metallic glint sweep
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.88), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 56)
                    .offset(x: geo.size.width * cutterFlashProgress)
                    .opacity(phase == .cutting ? 1 : 0)
                }
                .frame(height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.19, green: 0.22, blue: 0.26),
                            Color(red: 0.12, green: 0.14, blue: 0.18),
                            Color(red: 0.08, green: 0.10, blue: 0.13)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.36), radius: 18, y: 10)
        .padding(.horizontal, 14)
    }

    private var ledStatusCode: String {
        switch phase {
        case .warmup: return "HEATING"
        case .printing: return "PRINTING"
        case .cutting: return "CUTTING"
        case .readyToTear: return "READY · TEAR"
        case .tearing, .collecting: return "ARCHIVED"
        }
    }

    private var ledColor: Color {
        switch phase {
        case .warmup, .printing, .cutting:
            return Color(red: 0.99, green: 0.74, blue: 0.24)
        case .readyToTear, .tearing, .collecting:
            return Color(red: 0.24, green: 0.85, blue: 0.58)
        }
    }

    private var phaseStatusHint: String {
        switch phase {
        case .warmup: return "热敏出票机预热中…"
        case .printing: return "正在逐行打印电影票根…"
        case .cutting: return "自动切纸完成…"
        default: return ""
        }
    }

    // MARK: - Stepper Motor Kinematics

    private struct FeedMetrics {
        let progress: Double
        let stepIndex: Int
        let jitterX: CGFloat
        let curlAngle: Double
    }

    private func computeFeedMetrics(at date: Date) -> FeedMetrics {
        if phase == .warmup {
            return FeedMetrics(progress: 0, stepIndex: -1, jitterX: 0, curlAngle: 10)
        }
        guard phase == .printing else {
            return FeedMetrics(progress: 1.0, stepIndex: totalSteps, jitterX: 0, curlAngle: 0)
        }

        let elapsed = max(0, date.timeIntervalSince(printStartDate))
        let rawU = min(1.0, elapsed / feedDuration)

        if reduceMotion {
            return FeedMetrics(progress: rawU, stepIndex: Int(rawU * Double(totalSteps)), jitterX: 0, curlAngle: 0)
        }

        // 8-beat stepped thermal feed curve: quick advance burst + tiny mechanical dwell
        let scaled = rawU * Double(totalSteps)
        let idx = min(totalSteps - 1, Int(floor(scaled)))
        let frac = scaled - Double(idx)
        let localEase = frac < 0.68
            ? sin((frac / 0.68) * (.pi / 2.0))
            : 1.0
        let stepped = min(1.0, (Double(idx) + localEase) / Double(totalSteps))

        let jitterX: CGFloat = (frac < 0.64 && rawU < 1.0)
            ? CGFloat(sin(elapsed * 95.0) * 0.65)
            : 0
        let curlAngle = (1.0 - stepped) * 9.5

        return FeedMetrics(progress: stepped, stepIndex: idx, jitterX: jitterX, curlAngle: curlAngle)
    }

    private func ticketVerticalOffset(feedProgress: Double) -> CGFloat {
        // Ticket height is ~220pt; starts tucked completely inside the slot (-228pt) and stops at -6pt (gripped by cutter)
        let hiddenY: CGFloat = -228
        let readyY: CGFloat = -4
        return hiddenY + CGFloat(feedProgress) * (readyY - hiddenY)
    }

    private var resistedDragY: CGFloat {
        guard dragDistance > 0 else { return 0 }
        if dragDistance < tearThreshold {
            return dragDistance * 0.56
        }
        return tearThreshold * 0.56 + (dragDistance - tearThreshold) * 0.85
    }

    private var dragTiltDegrees: Double {
        guard dragDistance > 0 else { return 0 }
        let ratio = min(1.0, Double(dragDistance / tearThreshold))
        return ratio * 2.6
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

    // MARK: - Ceremony Choreography

    private func startPrintCeremony() {
        ThermalPrinterAudioEngine.shared.prepareIfNeeded()

        withAnimation(.easeOut(duration: 0.24)) {
            overlayOpacity = 1
        }
        withAnimation(FolioMotion.deckSpring) {
            machineOffsetY = 0
        }

        if reduceMotion {
            phase = .readyToTear
            HapticManager.success()
            return
        }

        sequenceTask?.cancel()
        sequenceTask = Task { @MainActor in
            // Phase 1: Warm-up
            phase = .warmup
            HapticManager.printerWarmup()
            try? await Task.sleep(for: .milliseconds(Int(warmupDuration * 1000)))
            guard !Task.isCancelled else { return }

            // Phase 2: Stepper-motor feed
            printStartDate = Date()
            lastTriggeredStep = -1
            phase = .printing
            try? await Task.sleep(for: .milliseconds(Int(feedDuration * 1000) + 40))
            guard !Task.isCancelled else { return }

            // Phase 3: Auto-cutter blade glint & snap
            phase = .cutting
            HapticManager.printerCutter()
            ThermalPrinterAudioEngine.shared.playCutterSnap()
            cutterFlashProgress = -0.25
            withAnimation(.easeOut(duration: 0.24)) {
                cutterFlashProgress = 1.15
            }
            withAnimation(.spring(response: 0.16, dampingFraction: 0.62)) {
                cutterKickY = -3
            }
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                cutterKickY = 4
            }

            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }

            // Phase 4: Ready for interactive Pull-to-Tear
            phase = .readyToTear
        }
    }

    private func performTearAndCollect() {
        guard phase == .readyToTear else { return }
        sequenceTask?.cancel()
        phase = .tearing
        hasTornTopEdge = true

        HapticManager.printerTear()
        ThermalPrinterAudioEngine.shared.playPaperTear()

        // Release cleanly from cutter bar so user enjoys the torn ticket momentarily
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            dragDistance = 0
            cutterKickY = 0
            collectOffset = CGSize(width: 0, height: 34)
            collectScale = 1.02
            collectRotation = -1.6
        }

        sequenceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }

            // Phase 5: Fly smoothly into Movie Ticket Folder target
            phase = .collecting
            withAnimation(.easeInOut(duration: 0.44)) {
                collectOffset = CGSize(width: -105, height: 220)
                collectScale = 0.22
                collectRotation = -9
                collectOpacity = 0
                machineOffsetY = -80
            }

            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled else { return }
            folderPopped = true
            HapticManager.success()

            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                overlayOpacity = 0
            }
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            onComplete()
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

private struct SerratedCutterBarShape: Shape {
    var toothWidth: CGFloat = 7
    var toothHeight: CGFloat = 4.5

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        var x = rect.minX
        while x < rect.maxX {
            let midX = min(x + toothWidth * 0.5, rect.maxX)
            let endX = min(x + toothWidth, rect.maxX)
            path.addLine(to: CGPoint(x: midX, y: rect.maxY - toothHeight))
            path.addLine(to: CGPoint(x: endX, y: rect.maxY))
            x += toothWidth
        }
        path.closeSubpath()
        return path
    }
}
