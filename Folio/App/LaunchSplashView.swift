import SwiftUI

/// Playful, poetic pastel launch animation:
/// A sky-blue notched ticket gently flutters down like paper in a breeze and tucks into a soft matcha folio pocket.
struct LaunchSplashView: View {
    var onBeginReveal: () -> Void
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Choreography states
    @State private var pocketVisible = false
    @State private var ticketPhase: TicketPhase = .aboveScreen
    @State private var pocketSquish: CGFloat = 0
    @State private var sheenProgress: CGFloat = -1.3
    @State private var sparklesBurst = false
    @State private var titleVisible = false
    @State private var isDismissing = false
    @State private var hasTriggeredDismiss = false

    private enum TicketPhase {
        case aboveScreen
        case flutterLeft
        case flutterRight
        case alignOverPocket
        case tuckedInPocket
    }

    // Soft Japanese pastel palette matching Folio's new AppIcon
    private let creamBackground = Color(red: 0.988, green: 0.984, blue: 0.969)
    private let matchaPocketTop = Color(red: 0.620, green: 0.808, blue: 0.725)
    private let matchaPocketBottom = Color(red: 0.518, green: 0.733, blue: 0.643)
    private let matchaInterior = Color(red: 0.427, green: 0.635, blue: 0.549)
    private let peachPeekCard = Color(red: 0.984, green: 0.761, blue: 0.678)
    private let skyTop = Color(red: 0.557, green: 0.804, blue: 0.965)
    private let skyBottom = Color(red: 0.737, green: 0.894, blue: 0.988)
    private let sunApricot = Color(red: 0.980, green: 0.678, blue: 0.486)
    private let inkTitle = Color(red: 0.196, green: 0.255, blue: 0.314)
    private let inkSubtitle = Color(red: 0.455, green: 0.533, blue: 0.576)

    var body: some View {
        ZStack {
            // Matches LaunchBackground in Info.plist for zero-flash cold launch
            creamBackground
                .ignoresSafeArea()

            // Whisper-soft sunlit pastel halo behind the pocket
            RadialGradient(
                colors: [
                    skyBottom.opacity(ticketPhase == .tuckedInPocket ? 0.30 : 0.12),
                    matchaPocketTop.opacity(pocketVisible ? 0.14 : 0.0),
                    .clear
                ],
                center: .center,
                startRadius: 16,
                endRadius: 250
            )
            .scaleEffect(ticketPhase == .tuckedInPocket ? 1.08 : 0.85)
            .offset(y: -26)
            .allowsHitTesting(false)

            VStack(spacing: 42) {
                pocketAndTicketStage
                    .scaleEffect(isDismissing ? 1.06 : 1.0)
                    .offset(y: isDismissing ? -22 : 0)

                VStack(spacing: 8) {
                    Text("Foliot")
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .tracking(titleVisible ? 3.4 : 0.8)
                        .foregroundStyle(inkTitle)

                    Text("收藏每一程温柔记忆")
                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                        .tracking(1.6)
                        .foregroundStyle(inkSubtitle)
                }
                .opacity(titleVisible && !isDismissing ? 1 : 0)
                .offset(y: titleVisible ? (isDismissing ? -10 : 0) : 14)
            }
            .offset(y: -14)
        }
        .opacity(isDismissing ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            dismissNow()
        }
        .task {
            await runChoreography()
        }
    }

    // MARK: - Layered Pocket + Fluttering Ticket Stage

    private var pocketAndTicketStage: some View {
        ZStack {
            // Subtle celebratory pastel confetti sparkles when the ticket lands
            confettiSparkles
                .offset(y: -36)

            // 1. Back wall of the folio pocket + a cozy peach gift card peeking inside
            // Aligned so bottom edge sits cleanly at y = +101 inside the 240pt-tall stage (bottom = +120).
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(matchaInterior)
                    .frame(width: 176, height: 124)
                    .offset(y: 39)

                // A warm peach card already resting slightly tilted inside the pocket
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [peachPeekCard, Color(red: 0.992, green: 0.847, blue: 0.773)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.white.opacity(0.42), lineWidth: 1)
                    )
                    .frame(width: 144, height: 90)
                    .rotationEffect(.degrees(-4.5))
                    .offset(x: -4, y: 12)
            }
            .scaleEffect(x: 1 + pocketSquish * 0.045, y: 1 - pocketSquish * 0.065, anchor: .bottom)
            .offset(y: pocketVisible ? pocketSquish * 5 : 28)
            .opacity(pocketVisible ? 1 : 0)

            // 2. Hero Sky-Blue Ticket fluttering from above & tucking cleanly behind the front pocket lip
            heroTicketCard
                .offset(x: ticketOffset.width, y: ticketOffset.height + pocketSquish * 4)
                .rotationEffect(.degrees(ticketRotation))
                .scaleEffect(ticketScale)
                .opacity(ticketPhase == .aboveScreen ? 0 : 1)
                // Clip strictly at the pocket's bottom edge (y = +101) so the ticket never peeks out below
                .mask(
                    Rectangle()
                        .frame(width: 320, height: 500)
                        .offset(y: -149)
                )

            // 3. Front pocket sleeve with curved thumb-notch & fine stitching (top = -5, bottom = +101)
            ZStack {
                FolioPocketFrontShape(cornerRadius: 26, notchWidth: 56, notchDepth: 15)
                    .fill(
                        LinearGradient(
                            colors: [matchaPocketTop, matchaPocketBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        FolioPocketFrontShape(cornerRadius: 26, notchWidth: 56, notchDepth: 15)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.55), .white.opacity(0.12)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.2
                            )
                    )

                // Soft stitched inner contour for tactile Japanese stationery warmth
                FolioPocketFrontShape(cornerRadius: 20, notchWidth: 50, notchDepth: 13)
                    .stroke(
                        Color.white.opacity(0.32),
                        style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 4])
                    )
                    .padding(7)

                // Diagonal sunlit sheen sweeping across the pocket after landing
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.36), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 220)
                    .rotationEffect(.degrees(24))
                    .offset(x: sheenProgress * 180)
                    .mask(FolioPocketFrontShape(cornerRadius: 26, notchWidth: 56, notchDepth: 15))
                    .allowsHitTesting(false)
            }
            .frame(width: 176, height: 106)
            .shadow(color: Color(red: 0.34, green: 0.49, blue: 0.43).opacity(0.24), radius: 18, x: 0, y: 12)
            .scaleEffect(x: 1 + pocketSquish * 0.045, y: 1 - pocketSquish * 0.065, anchor: .bottom)
            .offset(y: pocketVisible ? 48 + pocketSquish * 5 : 76)
            .opacity(pocketVisible ? 1 : 0)
        }
        .frame(width: 240, height: 240)
    }

    private var heroTicketCard: some View {
        ZStack {
            SplashNotchedTicketShape(cornerRadius: 18, notchRadius: 7, notchPositionRatio: 0.27)
                .fill(
                    LinearGradient(
                        colors: [skyTop, skyBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    SplashNotchedTicketShape(cornerRadius: 18, notchRadius: 7, notchPositionRatio: 0.27)
                        .strokeBorder(.white.opacity(0.48), lineWidth: 1)
                )

            // Perforation dotted line aligned with side notches
            GeometryReader { proxy in
                let y = proxy.size.height * 0.27
                Path { path in
                    path.move(to: CGPoint(x: 14, y: y))
                    path.addLine(to: CGPoint(x: proxy.size.width - 14, y: y))
                }
                .stroke(
                    Color.white.opacity(0.72),
                    style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [3.2, 4.2])
                )
            }

            // Sun & cloud mini motif in top-left stub
            VStack {
                HStack {
                    ZStack(alignment: .bottomTrailing) {
                        Circle()
                            .fill(sunApricot)
                            .frame(width: 13, height: 13)
                            .offset(x: -3, y: -2)

                        Capsule()
                            .fill(Color.white.opacity(0.95))
                            .frame(width: 15, height: 7)
                            .offset(x: 4, y: 1)
                    }
                    .padding(.leading, 16)
                    .padding(.top, 11)
                    Spacer()
                }
                Spacer()
            }

            // Custom folded flowing "F" emblem centered on the exposed upper-middle body
            FolioFoldedFMark()
                .fill(Color.white.opacity(0.95))
                .frame(width: 36, height: 40)
                .offset(y: -2)
        }
        .frame(width: 134, height: 148)
        .shadow(
            color: Color(red: 0.34, green: 0.57, blue: 0.74).opacity(ticketPhase == .tuckedInPocket ? 0.14 : 0.26),
            radius: ticketPhase == .tuckedInPocket ? 8 : 16,
            x: 0,
            y: ticketPhase == .tuckedInPocket ? 4 : 12
        )
    }

    private var confettiSparkles: some View {
        ZStack {
            Circle()
                .fill(sunApricot.opacity(0.85))
                .frame(width: 7, height: 7)
                .offset(x: sparklesBurst ? -68 : -16, y: sparklesBurst ? -48 : 8)

            Circle()
                .fill(skyTop.opacity(0.9))
                .frame(width: 6, height: 6)
                .offset(x: sparklesBurst ? 72 : 18, y: sparklesBurst ? -42 : 6)

            RoundedRectangle(cornerRadius: 2)
                .fill(matchaPocketTop.opacity(0.85))
                .frame(width: 6, height: 6)
                .rotationEffect(.degrees(sparklesBurst ? 45 : 0))
                .offset(x: sparklesBurst ? -42 : -8, y: sparklesBurst ? -72 : 4)

            Circle()
                .fill(peachPeekCard.opacity(0.95))
                .frame(width: 5, height: 5)
                .offset(x: sparklesBurst ? 46 : 10, y: sparklesBurst ? -68 : 4)
        }
        .scaleEffect(sparklesBurst ? 1.0 : 0.2)
        .opacity(sparklesBurst ? 0.0 : (ticketPhase == .tuckedInPocket ? 1.0 : 0.0))
        .allowsHitTesting(false)
    }

    // MARK: - Ticket Keyframes

    private var ticketOffset: CGSize {
        switch ticketPhase {
        case .aboveScreen:
            return CGSize(width: -18, height: -260)
        case .flutterLeft:
            return CGSize(width: -24, height: -145)
        case .flutterRight:
            return CGSize(width: 18, height: -78)
        case .alignOverPocket:
            return CGSize(width: 0, height: -44)
        case .tuckedInPocket:
            return CGSize(width: 2, height: 6)
        }
    }

    private var ticketRotation: Double {
        switch ticketPhase {
        case .aboveScreen: return -16
        case .flutterLeft: return -11
        case .flutterRight: return 8.5
        case .alignOverPocket: return -2.5
        case .tuckedInPocket: return 2.5
        }
    }

    private var ticketScale: CGFloat {
        switch ticketPhase {
        case .aboveScreen: return 0.92
        case .flutterLeft, .flutterRight: return 1.02
        case .alignOverPocket: return 1.0
        case .tuckedInPocket: return 0.97
        }
    }

    // MARK: - Choreography Timeline (~2.65s total, tap anywhere to skip)

    @MainActor
    private func runChoreography() async {
        if reduceMotion {
            pocketVisible = true
            ticketPhase = .tuckedInPocket
            titleVisible = true
            try? await Task.sleep(for: .milliseconds(900))
            dismissNow()
            return
        }

        // Beat 1: Matcha folio pocket rises gently into place
        try? await Task.sleep(for: .milliseconds(70))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.spring(response: 0.52, dampingFraction: 0.78)) {
            pocketVisible = true
        }

        // Beat 2: Sky-blue ticket drifts down from above with a gentle breeze S-flutter
        try? await Task.sleep(for: .milliseconds(200))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.easeOut(duration: 0.36)) {
            ticketPhase = .flutterLeft
        }

        try? await Task.sleep(for: .milliseconds(300))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.easeInOut(duration: 0.34)) {
            ticketPhase = .flutterRight
        }

        try? await Task.sleep(for: .milliseconds(270))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.easeInOut(duration: 0.24)) {
            ticketPhase = .alignOverPocket
        }

        // Beat 3: Ticket slides smoothly into the pocket sleeve & triggers a playful squish bounce + haptic
        try? await Task.sleep(for: .milliseconds(210))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
            ticketPhase = .tuckedInPocket
        }

        try? await Task.sleep(for: .milliseconds(140))
        guard !hasTriggeredDismiss else { return }
        HapticManager.cardTap()
        withAnimation(.spring(response: 0.18, dampingFraction: 0.52)) {
            pocketSquish = 1.0
        }
        withAnimation(.easeOut(duration: 0.65)) {
            sparklesBurst = true
        }

        try? await Task.sleep(for: .milliseconds(130))
        guard !hasTriggeredDismiss else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
            pocketSquish = 0.0
        }

        // Sunlit sheen glides across the pocket & wordmark blooms gracefully
        withAnimation(.easeInOut(duration: 0.68)) {
            sheenProgress = 1.35
        }
        withAnimation(.easeOut(duration: 0.46)) {
            titleVisible = true
        }

        // Beat 4: Relaxed hold to enjoy the composition, then lift cleanly into DeckView
        try? await Task.sleep(for: .milliseconds(980))
        dismissNow()
    }

    @MainActor
    private func dismissNow() {
        guard !hasTriggeredDismiss else { return }
        hasTriggeredDismiss = true
        onBeginReveal()

        let duration = reduceMotion ? 0.24 : 0.44
        withAnimation(.easeInOut(duration: duration)) {
            isDismissing = true
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(duration * 1000) + 20))
            onFinished()
        }
    }
}

/// Rounded card-pocket front sleeve with a gentle central thumb-cutout curve.
private struct FolioPocketFrontShape: InsettableShape {
    var cornerRadius: CGFloat = 26
    var notchWidth: CGFloat = 56
    var notchDepth: CGFloat = 15
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> some InsettableShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let cr = max(0, cornerRadius - insetAmount)
        let topCR = max(0, min(14, cr * 0.55))
        let halfNotch = min(notchWidth * 0.5, r.width * 0.25)
        let midX = r.midX

        var path = Path()
        path.move(to: CGPoint(x: r.minX + topCR, y: r.minY))
        path.addLine(to: CGPoint(x: midX - halfNotch - 10, y: r.minY))
        path.addCurve(
            to: CGPoint(x: midX, y: r.minY + notchDepth),
            control1: CGPoint(x: midX - halfNotch + 4, y: r.minY),
            control2: CGPoint(x: midX - halfNotch * 0.45, y: r.minY + notchDepth)
        )
        path.addCurve(
            to: CGPoint(x: midX + halfNotch + 10, y: r.minY),
            control1: CGPoint(x: midX + halfNotch * 0.45, y: r.minY + notchDepth),
            control2: CGPoint(x: midX + halfNotch - 4, y: r.minY)
        )
        path.addLine(to: CGPoint(x: r.maxX - topCR, y: r.minY))
        path.addArc(
            center: CGPoint(x: r.maxX - topCR, y: r.minY + topCR),
            radius: topCR,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cr))
        path.addArc(
            center: CGPoint(x: r.maxX - cr, y: r.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.minX + cr, y: r.maxY))
        path.addArc(
            center: CGPoint(x: r.minX + cr, y: r.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + topCR))
        path.addArc(
            center: CGPoint(x: r.minX + topCR, y: r.minY + topCR),
            radius: topCR,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

/// Ticket shape with crisp semicircular side notches at a customizable vertical ratio.
private struct SplashNotchedTicketShape: InsettableShape {
    var cornerRadius: CGFloat = 18
    var notchRadius: CGFloat = 7
    var notchPositionRatio: CGFloat = 0.27
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> some InsettableShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let cr = max(0, cornerRadius - insetAmount)
        let nr = max(0, notchRadius)
        let ny = r.minY + r.height * notchPositionRatio

        var path = Path()
        path.move(to: CGPoint(x: r.minX + cr, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - cr, y: r.minY))
        path.addArc(
            center: CGPoint(x: r.maxX - cr, y: r.minY + cr),
            radius: cr,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.maxX, y: ny - nr))
        path.addArc(
            center: CGPoint(x: r.maxX, y: ny),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cr))
        path.addArc(
            center: CGPoint(x: r.maxX - cr, y: r.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.minX + cr, y: r.maxY))
        path.addArc(
            center: CGPoint(x: r.minX + cr, y: r.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: r.minX, y: ny + nr))
        path.addArc(
            center: CGPoint(x: r.minX, y: ny),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + cr))
        path.addArc(
            center: CGPoint(x: r.minX + cr, y: r.minY + cr),
            radius: cr,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

/// Vector recreation of Folio's custom flowing folded-ribbon "F" mark (matching AppIcon Logo 3).
private struct FolioFoldedFMark: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.14, y: h * 0.18))
        path.addCurve(
            to: CGPoint(x: w * 0.94, y: h * 0.12),
            control1: CGPoint(x: w * 0.34, y: h * 0.04),
            control2: CGPoint(x: w * 0.72, y: h * 0.04)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.32),
            control1: CGPoint(x: w * 0.98, y: h * 0.20),
            control2: CGPoint(x: w * 0.90, y: h * 0.32)
        )
        path.addLine(to: CGPoint(x: w * 0.38, y: h * 0.32))
        path.addCurve(
            to: CGPoint(x: w * 0.34, y: h * 0.44),
            control1: CGPoint(x: w * 0.34, y: h * 0.32),
            control2: CGPoint(x: w * 0.34, y: h * 0.38)
        )
        path.addLine(to: CGPoint(x: w * 0.68, y: h * 0.44))
        path.addCurve(
            to: CGPoint(x: w * 0.56, y: h * 0.62),
            control1: CGPoint(x: w * 0.78, y: h * 0.44),
            control2: CGPoint(x: w * 0.74, y: h * 0.62)
        )
        path.addLine(to: CGPoint(x: w * 0.34, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.34, y: h * 0.80))
        path.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.96),
            control1: CGPoint(x: w * 0.34, y: h * 0.92),
            control2: CGPoint(x: w * 0.24, y: h * 0.98)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.84),
            control1: CGPoint(x: w * 0.10, y: h * 0.94),
            control2: CGPoint(x: w * 0.10, y: h * 0.90)
        )
        path.addLine(to: CGPoint(x: w * 0.10, y: h * 0.28))
        path.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.18),
            control1: CGPoint(x: w * 0.10, y: h * 0.22),
            control2: CGPoint(x: w * 0.11, y: h * 0.20)
        )
        path.closeSubpath()
        return path
    }
}

#Preview {
    LaunchSplashView(onBeginReveal: {}, onFinished: {})
}
