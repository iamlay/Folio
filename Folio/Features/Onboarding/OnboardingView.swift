import SwiftUI

enum FolioOnboardingPreference {
    static let completedKey = "folio.hasCompletedOnboarding.v1"

    static var hasCompleted: Bool {
        get { UserDefaults.standard.bool(forKey: completedKey) }
        set { UserDefaults.standard.set(newValue, forKey: completedKey) }
    }
}

struct OnboardingView: View {
    var onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentPage = 0
    @State private var isMovingForward = true
    @State private var motionToken: UUID? = nil
    @State private var auroraDrift = false
    @State private var isDismissing = false

    private let pages = OnboardingPageMeta.all

    private var currentMeta: OnboardingPageMeta {
        pages[currentPage]
    }

    var body: some View {
        ZStack {
            ambientBackdrop

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 22)
                    .padding(.top, 10)

                Spacer(minLength: 8)

                // Interactive Playground Stage
                ZStack {
                    switch currentPage {
                    case 0:
                        DeckPocketPlayground(motion: MotionManager.shared)
                            .id(0)
                            .transition(stageTransition)
                    case 1:
                        ScannerTransformPlayground(motion: MotionManager.shared)
                            .id(1)
                            .transition(stageTransition)
                    case 2:
                        FlipVaultPlayground(motion: MotionManager.shared)
                            .id(2)
                            .transition(stageTransition)
                    default:
                        PostmarkStampPlayground(motion: MotionManager.shared)
                            .id(3)
                            .transition(stageTransition)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 336)

                Spacer(minLength: 10)

                // Copy block (also supports horizontal swipe to switch pages)
                VStack(spacing: 12) {
                    Text(currentMeta.eyebrow)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .tracking(1.6)
                        .foregroundStyle(currentMeta.accentPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(currentMeta.accentPrimary.opacity(0.14), in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(currentMeta.accentPrimary.opacity(0.32), lineWidth: 0.8)
                        )

                    Text(currentMeta.title)
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(currentMeta.subtitle)
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundStyle(.white.opacity(0.66))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                }
                .id("copy-\(currentPage)")
                .transition(copyTransition)
                .padding(.horizontal, 24)
                .contentShape(Rectangle())
                .gesture(pageSwipeGesture)

                Spacer(minLength: 20)

                bottomControls
                    .padding(.horizontal, 24)
                    .padding(.bottom, 22)
            }
        }
        .preferredColorScheme(.dark)
        .scaleEffect(isDismissing ? 1.04 : 1.0)
        .opacity(isDismissing ? 0 : 1)
        .onAppear {
            if motionToken == nil {
                motionToken = MotionManager.shared.beginUpdates()
            }
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 5.5).repeatForever(autoreverses: true)) {
                    auroraDrift = true
                }
            }
        }
        .onDisappear {
            if let token = motionToken {
                MotionManager.shared.endUpdates(token)
                motionToken = nil
            }
        }
    }

    // MARK: - Ambient Aurora Background

    private var ambientBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.07, blue: 0.10),
                    Color(red: 0.035, green: 0.04, blue: 0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Primary dynamic aura orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            currentMeta.accentPrimary.opacity(0.30),
                            currentMeta.accentPrimary.opacity(0.06),
                            .clear
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: 210
                    )
                )
                .frame(width: 420, height: 420)
                .offset(
                    x: (auroraDrift ? 26 : -26) + currentMeta.orbOffset.width,
                    y: (auroraDrift ? -18 : 14) + currentMeta.orbOffset.height
                )
                .blur(radius: 18)
                .animation(.easeInOut(duration: 0.75), value: currentPage)
                .allowsHitTesting(false)

            // Secondary harmonic aura orb
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            currentMeta.accentSecondary.opacity(0.24),
                            currentMeta.accentSecondary.opacity(0.04),
                            .clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 180
                    )
                )
                .frame(width: 340, height: 340)
                .offset(
                    x: (auroraDrift ? -34 : 28) - currentMeta.orbOffset.width * 0.7,
                    y: 120 + (auroraDrift ? 22 : -18)
                )
                .blur(radius: 22)
                .animation(.easeInOut(duration: 0.75), value: currentPage)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .gesture(pageSwipeGesture)
    }

    // MARK: - Top Bar & Bottom Controls

    private var topBar: some View {
        HStack {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.56, green: 0.80, blue: 0.72),
                                    Color(red: 0.44, green: 0.69, blue: 0.61)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)

                    Image(systemName: "ticket.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(-14))
                }

                Text("Foliot")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(.white.opacity(0.92))
            }

            Spacer()

            if currentPage < pages.count - 1 {
                Button {
                    HapticManager.cardTap()
                    finishOnboarding()
                } label: {
                    Text("跳过")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.58))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.06), in: Capsule())
                }
                .transition(.opacity)
            }
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 20) {
            // Morphing capsule page indicators
            HStack(spacing: 8) {
                ForEach(0..<pages.count, id: \.self) { index in
                    let isSelected = index == currentPage
                    Button {
                        guard index != currentPage else { return }
                        HapticManager.cardTap()
                        goToPage(index)
                    } label: {
                        Capsule()
                            .fill(
                                isSelected
                                    ? LinearGradient(
                                        colors: [currentMeta.accentPrimary, currentMeta.accentSecondary],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    : LinearGradient(
                                        colors: [.white.opacity(0.22), .white.opacity(0.22)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                            )
                            .frame(width: isSelected ? 28 : 8, height: 8)
                            .animation(.spring(response: 0.36, dampingFraction: 0.74), value: currentPage)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("第 \(index + 1) 页")
                }
            }

            // Navigation row
            HStack(spacing: 12) {
                if currentPage > 0 {
                    Button {
                        HapticManager.cardTap()
                        goToPage(currentPage - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                            .frame(width: 54, height: 54)
                            .background(.white.opacity(0.09), in: Circle())
                            .overlay(
                                Circle()
                                    .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                            )
                    }
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                    .accessibilityLabel("上一页")
                }

                Button {
                    if currentPage < pages.count - 1 {
                        HapticManager.cardTap()
                        goToPage(currentPage + 1)
                    } else {
                        HapticManager.success()
                        finishOnboarding()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(currentPage == pages.count - 1 ? "开启 Foliot 收藏夹" : "下一步")
                            .font(.system(size: 16.5, weight: .bold, design: .rounded))
                            .contentTransition(.interpolate)

                        Image(systemName: currentPage == pages.count - 1 ? "sparkles" : "arrow.right")
                            .font(.system(size: 15, weight: .bold))
                            .symbolEffect(.bounce, value: currentPage)
                    }
                    .foregroundStyle(currentPage == pages.count - 1 ? Color(red: 0.06, green: 0.08, blue: 0.11) : .black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        currentPage == pages.count - 1
                            ? LinearGradient(
                                colors: [
                                    Color(red: 0.99, green: 0.87, blue: 0.74),
                                    Color(red: 0.74, green: 0.92, blue: 0.85),
                                    Color(red: 0.70, green: 0.87, blue: 0.99)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [.white, Color(white: 0.92)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                        in: Capsule()
                    )
                    .shadow(
                        color: (currentPage == pages.count - 1 ? currentMeta.accentPrimary : .white).opacity(0.24),
                        radius: 16,
                        y: 6
                    )
                }
                .buttonStyle(OnboardingBounceButtonStyle())
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.78), value: currentPage)
        }
    }

    // MARK: - Transitions & Gestures

    private var stageTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let insertionEdge: Edge = isMovingForward ? .trailing : .leading
        let removalEdge: Edge = isMovingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.92)),
            removal: .move(edge: removalEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.92))
        )
    }

    private var copyTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .offset(y: 12).combined(with: .opacity),
            removal: .offset(y: -8).combined(with: .opacity)
        )
    }

    private var pageSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 28)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.15 else { return }
                if value.translation.width < -48 && currentPage < pages.count - 1 {
                    HapticManager.cardTap()
                    goToPage(currentPage + 1)
                } else if value.translation.width > 48 && currentPage > 0 {
                    HapticManager.cardTap()
                    goToPage(currentPage - 1)
                }
            }
    }

    private func goToPage(_ target: Int) {
        let clamped = max(0, min(pages.count - 1, target))
        guard clamped != currentPage else { return }
        isMovingForward = clamped > currentPage
        withAnimation(.spring(response: 0.46, dampingFraction: 0.80)) {
            currentPage = clamped
        }
    }

    private func finishOnboarding() {
        guard !isDismissing else { return }
        FolioOnboardingPreference.hasCompleted = true
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.34)) {
            isDismissing = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 210 : 340))
            onComplete()
        }
    }
}

// MARK: - Page Metadata

private struct OnboardingPageMeta {
    let eyebrow: String
    let title: String
    let subtitle: String
    let accentPrimary: Color
    let accentSecondary: Color
    let orbOffset: CGSize

    static let all: [OnboardingPageMeta] = [
        .init(
            eyebrow: "立体票夹 · 3D 质感",
            title: "把每张票根，装进立体收藏夹",
            subtitle: "高铁车票、品牌礼品卡在掌心呈现逼真质感与倾斜流光，轻轻一拨就能自在翻阅。",
            accentPrimary: Color(red: 0.48, green: 0.82, blue: 0.72),
            accentSecondary: Color(red: 0.46, green: 0.76, blue: 0.98),
            orbOffset: CGSize(width: -42, height: -120)
        ),
        .init(
            eyebrow: "智能识别 · 分享即入袋",
            title: "截屏分享，一键识别成票",
            subtitle: "从相册或 12306 直接分享给 Foliot，自动提取车次、站点与座位，瞬间化身精美纪念卡。",
            accentPrimary: Color(red: 0.42, green: 0.76, blue: 1.00),
            accentSecondary: Color(red: 0.62, green: 0.48, blue: 0.98),
            orbOffset: CGSize(width: 48, height: -110)
        ),
        .init(
            eyebrow: "隐私守护 · 翻转解锁",
            title: "翻转看码，本地与 Face ID 守护",
            subtitle: "礼品卡兑换码默认隐藏保护，无需注册账号，仅保存在你的设备与私有 iCloud 中。",
            accentPrimary: Color(red: 0.88, green: 0.47, blue: 0.59),
            accentSecondary: Color(red: 0.44, green: 0.56, blue: 0.96),
            orbOffset: CGSize(width: -30, height: -100)
        ),
        .init(
            eyebrow: "纪念邮戳 · 1:1 实景打印",
            title: "敲下到达邮戳，还能印回现实",
            subtitle: "为每趟旅程盖上专属纪念戳，更支持 86×54mm 真实比例 A4 省纸拼版打印收藏。",
            accentPrimary: Color(red: 0.96, green: 0.68, blue: 0.50),
            accentSecondary: Color(red: 0.86, green: 0.40, blue: 0.42),
            orbOffset: CGSize(width: 36, height: -115)
        )
    ]
}

// MARK: - Playground 1: Interactive Matcha Pocket & Shuffleable 3D Deck

private struct DeckPocketPlayground: View {
    var motion: MotionManager

    private struct DemoCard: Identifiable, Equatable {
        let id: Int
        let badge: String
        let title: String
        let subtitle: String
        let detail: String
        let colors: [Color]
        let isLight: Bool
    }

    @State private var cards: [DemoCard] = [
        .init(
            id: 0,
            badge: "G31 次 · 二等座",
            title: "北京南 → 杭州东",
            subtitle: "04车 06F号 · 靠窗",
            detail: "¥553",
            colors: [
                Color(red: 0.63, green: 0.83, blue: 0.96),
                Color(red: 0.80, green: 0.91, blue: 0.99)
            ],
            isLight: true
        ),
        .init(
            id: 1,
            badge: "APPLE GIFT CARD",
            title: "Apple 礼品卡",
            subtitle: "可用余额 · Face ID 保护",
            detail: "¥500",
            colors: [
                Color(red: 0.78, green: 0.34, blue: 0.48),
                Color(red: 0.38, green: 0.20, blue: 0.44),
                Color(red: 0.16, green: 0.12, blue: 0.22)
            ],
            isLight: false
        ),
        .init(
            id: 2,
            badge: "D169 次 · 纪念票",
            title: "成都东 → 大理",
            subtitle: "苍山洱海 · 温柔一程",
            detail: "¥386",
            colors: [
                Color(red: 0.97, green: 0.81, blue: 0.75),
                Color(red: 0.93, green: 0.71, blue: 0.66)
            ],
            isLight: true
        )
    ]

    @State private var topDrag: CGSize = .zero
    @State private var isFlyingOut = false
    @State private var pocketSquish: CGFloat = 0
    @State private var burstTrigger = 0
    @State private var shuffleCount = 0
    @State private var idleFloat = false

    private let matchaTop = Color(red: 0.56, green: 0.79, blue: 0.70)
    private let matchaBottom = Color(red: 0.42, green: 0.66, blue: 0.57)
    private let matchaBack = Color(red: 0.32, green: 0.52, blue: 0.45)

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                // Confetti sparkle burst
                OnboardingSparkleBurst(
                    trigger: burstTrigger,
                    colors: [
                        Color(red: 0.98, green: 0.69, blue: 0.50),
                        Color(red: 0.56, green: 0.82, blue: 0.98),
                        Color(red: 0.62, green: 0.84, blue: 0.74),
                        Color(red: 0.98, green: 0.78, blue: 0.70)
                    ]
                )
                .offset(y: -30)

                // Back wall of the pocket
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(matchaBack)
                    .frame(width: 248, height: 126)
                    .offset(y: 66 + pocketSquish * 5)
                    .scaleEffect(x: 1 + pocketSquish * 0.04, y: 1 - pocketSquish * 0.06, anchor: .bottom)

                // Shuffleable 3D cards emerging from the pocket
                ForEach(Array(cards.enumerated().reversed()), id: \.element.id) { index, item in
                    let isTop = index == 0
                    let yBase: CGFloat = CGFloat(index) * -17 - 12 + (idleFloat ? -4 : 4) * (isTop ? 1.0 : 0.4)
                    let scale: CGFloat = 1.0 - CGFloat(index) * 0.06
                    let baseRotation: Double = index == 0 ? 0 : (index == 1 ? -4.2 : 4.6)

                    demoCardView(item, isTop: isTop)
                        .frame(width: 224, height: 138)
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(baseRotation + (isTop ? Double(topDrag.width / 14) : 0)))
                        .rotation3DEffect(
                            .degrees(isTop ? Double(topDrag.width / 18) : 0),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.6
                        )
                        .offset(
                            x: isTop ? topDrag.width : CGFloat(index == 1 ? -10 : 12),
                            y: yBase + (isTop ? topDrag.height : 0) + pocketSquish * 4
                        )
                        .zIndex(Double(cards.count - index) + (isFlyingOut && isTop ? -10 : 0))
                        .opacity(isFlyingOut && isTop ? 0.5 : 1.0)
                        .onTapGesture {
                            if isTop {
                                cycleTopCard(direction: 1)
                            }
                        }
                        .gesture(
                            isTop
                                ? DragGesture(minimumDistance: 6)
                                    .onChanged { value in
                                        topDrag = CGSize(
                                            width: value.translation.width * 0.9,
                                            height: value.translation.height * 0.65
                                        )
                                    }
                                    .onEnded { value in
                                        let magnitude = hypot(value.translation.width, value.translation.height)
                                        if magnitude > 62 {
                                            let dir: CGFloat = value.translation.width >= 0 ? 1 : -1
                                            cycleTopCard(direction: dir)
                                        } else {
                                            withAnimation(.spring(response: 0.36, dampingFraction: 0.68)) {
                                                topDrag = .zero
                                            }
                                        }
                                    }
                                : nil
                        )
                }
                .modifier(MotionTiltModifier(motion: motion, maxYaw: 5.0, maxPitch: 4.0))

                // Front pocket sleeve with signature thumb-notch and stitching
                ZStack {
                    OnboardingPocketFrontShape(cornerRadius: 28, notchWidth: 70, notchDepth: 17)
                        .fill(
                            LinearGradient(
                                colors: [matchaTop, matchaBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            OnboardingPocketFrontShape(cornerRadius: 28, notchWidth: 70, notchDepth: 17)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.48), .white.opacity(0.10)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.2
                                )
                        )

                    OnboardingPocketFrontShape(cornerRadius: 22, notchWidth: 64, notchDepth: 15)
                        .stroke(
                            Color.white.opacity(0.32),
                            style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3.5, 4.5])
                        )
                        .padding(8)

                    VStack(spacing: 3) {
                        Spacer()
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10, weight: .semibold))
                            Text("FOLIOT POCKET")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(2.0)
                        }
                        .foregroundStyle(.white.opacity(0.76))
                        .padding(.bottom, 16)
                    }
                }
                .frame(width: 248, height: 112)
                .shadow(color: Color(red: 0.16, green: 0.36, blue: 0.29).opacity(0.45), radius: 22, y: 12)
                .scaleEffect(x: 1 + pocketSquish * 0.045, y: 1 - pocketSquish * 0.065, anchor: .bottom)
                .offset(y: 74 + pocketSquish * 5)
                .zIndex(20)
                .onTapGesture {
                    cycleTopCard(direction: 1)
                }
            }
            .frame(height: 274)

            // Interactive nudge badge
            InteractiveHintPill(
                icon: shuffleCount == 0 ? "hand.draw.fill" : "sparkles",
                text: shuffleCount == 0
                    ? "试着左右拨动或轻点卡片"
                    : (shuffleCount < 3 ? "手感不错！已切换 \(shuffleCount) 张纪念卡" : "✨ 3 张卡片都翻阅过啦，继续体验"),
                highlighted: shuffleCount > 0,
                tint: Color(red: 0.56, green: 0.84, blue: 0.74)
            )
            .onTapGesture {
                cycleTopCard(direction: 1)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                idleFloat = true
            }
        }
    }

    private func demoCardView(_ item: DemoCard, isTop: Bool) -> some View {
        let fg: Color = item.isLight ? Color(red: 0.14, green: 0.22, blue: 0.30) : .white
        return ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: item.colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Subtle ticket perforation line for light ticket cards
            if item.isLight {
                VStack {
                    Spacer()
                    Rectangle()
                        .fill(fg.opacity(0.08))
                        .frame(height: 1)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 34)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.badge)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(fg.opacity(0.74))
                    Spacer()
                    Text(item.detail)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(fg)
                }

                Spacer(minLength: 4)

                Text(item.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(fg)
                    .lineLimit(1)

                Text(item.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(fg.opacity(0.68))
                    .lineLimit(1)
            }
            .padding(16)

            if isTop {
                SpecularSheenView(
                    tiltX: motion.tiltX + Double(topDrag.width / 160),
                    tiltY: motion.tiltY + Double(topDrag.height / 160),
                    cornerRadius: 18,
                    intensity: 0.26
                )
            } else {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 1)
            }
        }
        .shadow(color: .black.opacity(0.32), radius: 14, y: 8)
    }

    private func cycleTopCard(direction: CGFloat) {
        guard !isFlyingOut else { return }
        HapticManager.cardTap()
        isFlyingOut = true

        withAnimation(.easeOut(duration: 0.18)) {
            topDrag = CGSize(width: direction * 150, height: -54)
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.spring(response: 0.44, dampingFraction: 0.74)) {
                if let first = cards.first {
                    cards.removeFirst()
                    cards.append(first)
                }
                topDrag = .zero
                isFlyingOut = false
                shuffleCount += 1
            }

            // Pocket squish bounce + sparkles
            burstTrigger += 1
            withAnimation(.spring(response: 0.16, dampingFraction: 0.5)) {
                pocketSquish = 1.0
            }
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.spring(response: 0.36, dampingFraction: 0.6)) {
                pocketSquish = 0.0
            }
        }
    }
}

// MARK: - Playground 2: Laser OCR Scanner -> Real Ticket Morph

private struct ScannerTransformPlayground: View {
    var motion: MotionManager

    private enum ScanPhase {
        case rawScreenshot
        case scanning
        case transformed
    }

    @State private var phase: ScanPhase = .rawScreenshot
    @State private var beamPosition: CGFloat = -0.45
    @State private var chipStates: [Bool] = [false, false, false]
    @State private var flipDegrees: Double = 0
    @State private var sparkleTrigger = 0

    private let extractedChips: [(icon: String, text: String)] = [
        ("tram.fill", "G21 次"),
        ("arrow.left.arrow.right", "北京南 → 上海虹桥"),
        ("chair.lounge.fill", "04车 06F")
    ]

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                OnboardingSparkleBurst(
                    trigger: sparkleTrigger,
                    colors: [
                        Color(red: 0.44, green: 0.78, blue: 1.0),
                        Color(red: 0.66, green: 0.54, blue: 1.0),
                        .white,
                        Color(red: 0.54, green: 0.90, blue: 0.80)
                    ]
                )
                .offset(y: -16)

                VStack(spacing: 14) {
                    // Morphing Card Stage with exact 90-degree 3D face swap
                    OnboardingCardFlip3D(
                        degrees: flipDegrees,
                        front: { rawScreenshotCard },
                        back: { parsedTicketCard }
                    )
                    .frame(width: 274, height: 170)
                    .modifier(MotionTiltModifier(motion: motion, maxYaw: 5.5, maxPitch: 4.5))
                    .onTapGesture {
                        triggerScanOrReset()
                    }

                    // Extracted OCR tags popping out
                    HStack(spacing: 7) {
                        ForEach(0..<extractedChips.count, id: \.self) { idx in
                            let chip = extractedChips[idx]
                            let active = chipStates[idx]
                            HStack(spacing: 4) {
                                Image(systemName: active ? "checkmark.circle.fill" : chip.icon)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(active ? Color(red: 0.46, green: 0.92, blue: 0.74) : .white.opacity(0.6))
                                Text(chip.text)
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(active ? .white : .white.opacity(0.55))
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(
                                active
                                    ? Color(red: 0.36, green: 0.68, blue: 0.98).opacity(0.24)
                                    : Color.white.opacity(0.06),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        active
                                            ? Color(red: 0.52, green: 0.82, blue: 1.0).opacity(0.55)
                                            : Color.white.opacity(0.10),
                                        lineWidth: 0.9
                                    )
                            )
                            .scaleEffect(active ? 1.0 : 0.92)
                            .offset(y: active ? 0 : 4)
                            .animation(.spring(response: 0.36, dampingFraction: 0.64), value: active)
                        }
                    }
                }
            }
            .frame(height: 274)

            InteractiveHintPill(
                icon: phase == .transformed ? "arrow.counterclockwise" : "viewfinder.circle.fill",
                text: phase == .scanning
                    ? "正在智能识别车次与座位…"
                    : (phase == .transformed ? "识别成功！点一下重放变身动画" : "点一下截图，体验一键识别成票"),
                highlighted: phase != .rawScreenshot,
                tint: Color(red: 0.46, green: 0.78, blue: 1.0)
            )
            .onTapGesture {
                triggerScanOrReset()
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                beamPosition = 0.45
            }
        }
    }

    private var rawScreenshotCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 0.13, green: 0.15, blue: 0.21))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            phase == .scanning
                                ? Color(red: 0.44, green: 0.78, blue: 1.0).opacity(0.7)
                                : Color.white.opacity(0.16),
                            lineWidth: phase == .scanning ? 1.5 : 1
                        )
                )

            // Faux screenshot content
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Label("购票成功通知 · 截图", systemImage: "photo.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Text("OCR 就绪")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.50, green: 0.82, blue: 1.0))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color(red: 0.44, green: 0.76, blue: 1.0).opacity(0.16), in: Capsule())
                }

                Divider().overlay(.white.opacity(0.10))

                VStack(alignment: .leading, spacing: 6) {
                    screenshotTextRow("车次", "G21 次 · 复兴号智能动车组", highlight: chipStates[0])
                    screenshotTextRow("区间", "北京南 09:00 → 上海虹桥 13:28", highlight: chipStates[1])
                    screenshotTextRow("席位", "04车 06F号 · 二等座 · ¥553.0", highlight: chipStates[2])
                }

                Spacer(minLength: 0)

                HStack {
                    Text("订单号 E826491025")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.38))
                    Spacer()
                    Text("轻触扫描")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color(red: 0.52, green: 0.82, blue: 1.0))
                }
            }
            .padding(16)

            // Animated laser scan beam
            GeometryReader { geo in
                ZStack {
                    LinearGradient(
                        colors: [
                            .clear,
                            Color(red: 0.42, green: 0.78, blue: 1.0).opacity(phase == .scanning ? 0.42 : 0.18),
                            Color(red: 0.64, green: 0.88, blue: 1.0).opacity(phase == .scanning ? 0.95 : 0.65),
                            Color(red: 0.42, green: 0.78, blue: 1.0).opacity(phase == .scanning ? 0.36 : 0.14),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: phase == .scanning ? 34 : 22)

                    Rectangle()
                        .fill(Color(red: 0.70, green: 0.92, blue: 1.0))
                        .frame(height: phase == .scanning ? 2.2 : 1.4)
                        .shadow(color: Color(red: 0.40, green: 0.78, blue: 1.0), radius: 8)
                }
                .offset(y: geo.size.height * (0.5 + beamPosition) - 16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .allowsHitTesting(false)
        }
        .shadow(color: Color(red: 0.26, green: 0.52, blue: 0.92).opacity(0.28), radius: 18, y: 10)
    }

    private func screenshotTextRow(_ key: String, _ value: String, highlight: Bool) -> some View {
        HStack(spacing: 8) {
            Text(key)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
                .frame(width: 28, alignment: .leading)
            Text(value)
                .font(.system(size: 12, weight: highlight ? .bold : .medium, design: .rounded))
                .foregroundStyle(highlight ? Color(red: 0.64, green: 0.90, blue: 1.0) : .white.opacity(0.84))
                .padding(.horizontal, highlight ? 6 : 0)
                .padding(.vertical, highlight ? 2 : 0)
                .background(
                    highlight ? Color(red: 0.36, green: 0.72, blue: 1.0).opacity(0.22) : .clear,
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: highlight)
    }

    private var parsedTicketCard: some View {
        let ink = Color(red: 0.14, green: 0.22, blue: 0.31)
        return ZStack {
            OnboardingNotchedTicketShape(cornerRadius: 16, notchRadius: 6)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.66, green: 0.83, blue: 0.95),
                            Color(red: 0.80, green: 0.91, blue: 0.98),
                            Color(red: 0.59, green: 0.78, blue: 0.91)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Decorative micro-band
            VStack {
                Spacer()
                ZStack {
                    Rectangle()
                        .fill(Color(red: 0.24, green: 0.45, blue: 0.64).opacity(0.32))
                        .frame(height: 11)
                    Text("FOLIOT • MEMORABILIA • FOLIOT • MEMORABILIA • FOLIOT")
                        .font(.system(size: 5.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.68))
                }
                .padding(.bottom, 22)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("K082649")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.76, green: 0.24, blue: 0.26))
                    Spacer()
                    Text("北京南 售")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.8))
                }

                HStack(alignment: .center) {
                    VStack(spacing: 1) {
                        Text("北京南")
                            .font(.system(size: 19, weight: .bold))
                        Text("BeiJingNan")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .opacity(0.7)
                    }
                    Spacer()
                    VStack(spacing: 3) {
                        Text("G21次")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        Capsule()
                            .fill(ink.opacity(0.75))
                            .frame(width: 48, height: 2.2)
                    }
                    Spacer()
                    VStack(spacing: 1) {
                        Text("上海虹桥")
                            .font(.system(size: 19, weight: .bold))
                        Text("ShangHaiHongQiao")
                            .font(.system(size: 8.5, weight: .medium, design: .rounded))
                            .opacity(0.7)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(ink)

                HStack {
                    Text("09:00 开 · 二等座")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("04车 06F号 · ¥553")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(ink.opacity(0.86))

                Spacer(minLength: 0)

                HStack {
                    Text("FOLIOT-MEMO-G21")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(ink.opacity(0.68))
                    Spacer()
                    Text("已智能入袋")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color(red: 0.14, green: 0.44, blue: 0.34))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            MotionSpecularSheenView(motion: motion, cornerRadius: 16, intensity: 0.22)
        }
        .clipShape(OnboardingNotchedTicketShape(cornerRadius: 16, notchRadius: 6))
        .shadow(color: Color(red: 0.36, green: 0.68, blue: 0.96).opacity(0.35), radius: 20, y: 10)
    }

    private func triggerScanOrReset() {
        if phase == .scanning { return }

        if phase == .transformed {
            HapticManager.cardTap()
            withAnimation(FolioMotion.flipSpring) {
                flipDegrees = 0
                phase = .rawScreenshot
                chipStates = [false, false, false]
            }
            return
        }

        phase = .scanning
        HapticManager.copy()

        Task { @MainActor in
            for i in 0..<chipStates.count {
                try? await Task.sleep(for: .milliseconds(170))
                guard phase == .scanning else { return }
                HapticManager.copy()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.68)) {
                    chipStates[i] = true
                }
            }

            try? await Task.sleep(for: .milliseconds(210))
            guard phase == .scanning else { return }
            HapticManager.success()
            sparkleTrigger += 1
            withAnimation(FolioMotion.flipSpring) {
                flipDegrees = 180
                phase = .transformed
            }
        }
    }
}

// MARK: - Playground 3: 3D Flippable Gift Card & Privacy Unlock

private struct FlipVaultPlayground: View {
    var motion: MotionManager

    @State private var isFlipped = false
    @State private var isUnlocked = false
    @State private var unlockRipple = false
    @State private var revealedChars = 0
    @State private var dragTiltX: Double = 0
    @State private var copiedFeedback = false

    private let fullCode = "FOLI-OT26-GIFT-8F9A"

    private var displayedCode: String {
        if !isUnlocked {
            return "•••• •••• •••• 8F9A"
        }
        let prefix = String(fullCode.prefix(revealedChars))
        let remaining = max(0, fullCode.count - revealedChars)
        let maskTail = String(repeating: "•", count: remaining)
        return prefix + maskTail
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                // Unlock emerald pulse ring
                Circle()
                    .stroke(Color(red: 0.42, green: 0.90, blue: 0.68).opacity(unlockRipple ? 0 : 0.72), lineWidth: 2.5)
                    .frame(width: unlockRipple ? 290 : 80, height: unlockRipple ? 290 : 80)
                    .allowsHitTesting(false)

                OnboardingCardFlip3D(
                    degrees: (isFlipped ? 180 : 0) + dragTiltX,
                    front: { giftCardFront },
                    back: { giftCardBack }
                )
                .frame(width: 274, height: 174)
                .modifier(MotionTiltModifier(motion: motion, maxYaw: 6.0, maxPitch: 4.5))
                .onTapGesture {
                    toggleFlip()
                }
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            dragTiltX = max(-38, min(38, Double(value.translation.width) * 0.28))
                        }
                        .onEnded { value in
                            if abs(value.translation.width) > 46 {
                                dragTiltX = 0
                                toggleFlip()
                            } else {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                    dragTiltX = 0
                                }
                            }
                        }
                )
            }
            .frame(height: 274)

            InteractiveHintPill(
                icon: !isFlipped ? "arrow.triangle.2.circlepath" : (isUnlocked ? "checkmark.shield.fill" : "faceid"),
                text: !isFlipped
                    ? "点一下或左右滑动，把礼品卡翻个面"
                    : (isUnlocked ? "✨ 已安全解锁！再点卡片可翻回正面" : "点一下卡背 Face ID 锁，解锁兑换码"),
                highlighted: isFlipped || isUnlocked,
                tint: isUnlocked
                    ? Color(red: 0.46, green: 0.90, blue: 0.72)
                    : Color(red: 0.90, green: 0.52, blue: 0.64)
            )
            .onTapGesture {
                if !isFlipped {
                    toggleFlip()
                } else if !isUnlocked {
                    unlockCode()
                } else {
                    toggleFlip()
                }
            }
        }
    }

    private var giftCardFront: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.76, green: 0.34, blue: 0.48),
                            Color(red: 0.38, green: 0.21, blue: 0.45),
                            Color(red: 0.13, green: 0.11, blue: 0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            MotionAmbientOrbView(motion: motion)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            VStack(alignment: .leading) {
                HStack {
                    HStack(spacing: 7) {
                        Image(systemName: "giftcard.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("APPLE GIFT CARD")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.3)
                    }
                    .foregroundStyle(.white.opacity(0.9))

                    Spacer()

                    Text("正面")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.76))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.14), in: Capsule())
                }

                Spacer()

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("可用余额")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.66))
                        Text("¥500")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 10))
                        Text("点击翻转")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.84))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .padding(18)

            MotionSpecularSheenView(motion: motion, cornerRadius: 22, intensity: 0.28)
        }
        .shadow(color: Color(red: 0.56, green: 0.22, blue: 0.40).opacity(0.42), radius: 22, y: 12)
    }

    private var giftCardBack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.16, green: 0.18, blue: 0.24),
                            Color(red: 0.09, green: 0.10, blue: 0.14)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 0) {
                // Magnetic stripe
                Rectangle()
                    .fill(Color.black.opacity(0.55))
                    .frame(height: 28)
                    .padding(.top, 16)

                Spacer()

                VStack(spacing: 10) {
                    HStack {
                        Label(
                            isUnlocked ? "Face ID 已验证" : "兑换码已加密隐藏",
                            systemImage: isUnlocked ? "checkmark.seal.fill" : "lock.fill"
                        )
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isUnlocked ? Color(red: 0.44, green: 0.92, blue: 0.72) : .white.opacity(0.68))

                        Spacer()

                        if isUnlocked {
                            Button {
                                HapticManager.copy()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    copiedFeedback = true
                                }
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(1200))
                                    withAnimation { copiedFeedback = false }
                                }
                            } label: {
                                Text(copiedFeedback ? "已复制 ✓" : "复制")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color(red: 0.52, green: 0.92, blue: 0.76), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Code vault pill
                    Button {
                        if !isUnlocked {
                            unlockCode()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isUnlocked ? "lock.open.fill" : "faceid")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(
                                    isUnlocked
                                        ? Color(red: 0.44, green: 0.92, blue: 0.72)
                                        : Color(red: 0.96, green: 0.72, blue: 0.78)
                                )
                                .contentTransition(.symbolEffect(.replace))

                            Text(displayedCode)
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .blur(radius: isUnlocked ? 0 : 1.2)

                            Spacer(minLength: 0)

                            if !isUnlocked {
                                Text("解锁")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(.white, in: Capsule())
                            }
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 11)
                        .background(.white.opacity(isUnlocked ? 0.11 : 0.08), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(
                                    isUnlocked
                                        ? Color(red: 0.44, green: 0.92, blue: 0.72).opacity(0.55)
                                        : Color.white.opacity(0.18),
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }

            MotionSpecularSheenView(motion: motion, cornerRadius: 22, intensity: 0.2)
        }
        .shadow(color: .black.opacity(0.45), radius: 22, y: 12)
    }

    private func toggleFlip() {
        HapticManager.cardFlip()
        withAnimation(FolioMotion.flipSpring) {
            isFlipped.toggle()
        }
    }

    private func unlockCode() {
        guard !isUnlocked else { return }
        HapticManager.success()
        unlockRipple = false
        withAnimation(.easeOut(duration: 0.65)) {
            unlockRipple = true
        }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) {
            isUnlocked = true
        }

        Task { @MainActor in
            for i in 1...fullCode.count {
                try? await Task.sleep(for: .milliseconds(26))
                revealedChars = i
            }
        }
    }
}

// MARK: - Playground 4: Tactile Postmark Stamp & 1:1 Print Scale

private struct PostmarkStampPlayground: View {
    var motion: MotionManager

    private struct StampDestination {
        let station: String
        let pinyin: String
        let train: String
        let color: Color
    }

    private let destinations: [StampDestination] = [
        .init(station: "杭州东", pinyin: "HangZhouDong", train: "G31次", color: Color(red: 0.78, green: 0.23, blue: 0.25)),
        .init(station: "大理", pinyin: "DaLi", train: "D169次", color: Color(red: 0.20, green: 0.52, blue: 0.44)),
        .init(station: "苏州", pinyin: "SuZhou", train: "G7012次", color: Color(red: 0.24, green: 0.40, blue: 0.70)),
        .init(station: "青岛", pinyin: "QingDao", train: "G205次", color: Color(red: 0.78, green: 0.44, blue: 0.20))
    ]

    @State private var stampCount = 0
    @State private var currentDestinationIndex = 0
    @State private var stamperState: StamperState = .hovering
    @State private var ticketDip: CGFloat = 0
    @State private var stampVisible = false
    @State private var sparkleTrigger = 0
    @State private var stamperFloat = false

    private enum StamperState {
        case hovering
        case lifting
        case pressing
    }

    private var currentDest: StampDestination {
        destinations[currentDestinationIndex]
    }

    private static let stampDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    private var todayStampDate: String {
        Self.stampDateFormatter.string(from: Date())
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                OnboardingSparkleBurst(
                    trigger: sparkleTrigger,
                    colors: [
                        currentDest.color,
                        Color(red: 0.98, green: 0.76, blue: 0.52),
                        .white,
                        Color(red: 0.96, green: 0.56, blue: 0.48)
                    ]
                )
                .offset(x: 68, y: -32)

                VStack(spacing: 10) {
                    // 1:1 physical print dimension ruler cue
                    HStack(spacing: 8) {
                        dashedRule
                        Text("86 × 54 mm · 1:1 实景打印")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.54))
                        dashedRule
                    }
                    .frame(width: 266)

                    // Ticket canvas + stamp impact target
                    ZStack {
                        warmMemorabiliaTicket
                            .scaleEffect(1.0 - ticketDip * 0.035)
                            .offset(y: ticketDip * 5)
                            .modifier(MotionTiltModifier(motion: motion, maxYaw: 5.0, maxPitch: 4.0))
                            .onTapGesture {
                                performStamp()
                            }

                        // Floating wooden/wax stamper tool
                        stamperTool
                            .offset(x: stamperOffset.width, y: stamperOffset.height)
                            .scaleEffect(stamperScale)
                            .rotationEffect(.degrees(stamperRotation))
                            .onTapGesture {
                                performStamp()
                            }
                    }
                    .frame(width: 274, height: 172)

                    // Capability pills
                    HStack(spacing: 8) {
                        capabilityChip(icon: "printer.fill", text: "A4 省纸拼版")
                        capabilityChip(icon: "icloud.fill", text: "iCloud 私有同步")
                    }
                }
            }
            .frame(height: 274)

            InteractiveHintPill(
                icon: stampCount == 0 ? "seal.fill" : "sparkles",
                text: stampCount == 0
                    ? "点击车票或印章，“咚”地盖上纪念戳"
                    : "已盖章「\(currentDest.station)」· 再点一下换座城市",
                highlighted: stampCount > 0,
                tint: Color(red: 0.96, green: 0.68, blue: 0.50)
            )
            .onTapGesture {
                performStamp()
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                stamperFloat = true
            }
        }
    }

    private var dashedRule: some View {
        Rectangle()
            .fill(.clear)
            .frame(height: 1)
            .overlay(
                GeometryReader { geo in
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 0.5))
                        p.addLine(to: CGPoint(x: geo.size.width, y: 0.5))
                    }
                    .stroke(.white.opacity(0.24), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            )
    }

    private func capabilityChip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color(red: 0.96, green: 0.72, blue: 0.54))
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.74))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.white.opacity(0.07), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 0.8))
    }

    private var warmMemorabiliaTicket: some View {
        let ink = Color(red: 0.24, green: 0.16, blue: 0.15)
        return ZStack {
            OnboardingNotchedTicketShape(cornerRadius: 16, notchRadius: 6)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.96, green: 0.82, blue: 0.77),
                            Color(red: 0.97, green: 0.89, blue: 0.84),
                            Color(red: 0.90, green: 0.73, blue: 0.68)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("M202612")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.76, green: 0.24, blue: 0.25))
                    Spacer()
                }

                HStack(alignment: .center) {
                    VStack(spacing: 1) {
                        Text("出发地")
                            .font(.system(size: 18, weight: .bold))
                        Text("Departure")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .opacity(0.68)
                    }

                    Spacer()

                    VStack(spacing: 3) {
                        Text(currentDest.train)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .contentTransition(.interpolate)
                        Capsule()
                            .fill(ink.opacity(0.7))
                            .frame(width: 44, height: 2)
                    }

                    Spacer()

                    VStack(spacing: 1) {
                        Text(currentDest.station)
                            .font(.system(size: 18, weight: .bold))
                            .contentTransition(.interpolate)
                        Text(currentDest.pinyin)
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .opacity(0.68)
                    }
                }
                .foregroundStyle(ink)

                Spacer(minLength: 4)

                HStack {
                    Text("收藏每一程温柔记忆")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(ink.opacity(0.75))
                    Spacer()
                    Text("仅作个人纪念")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(ink.opacity(0.54))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)

            // Printed postmark stamp on ticket
            if stampVisible {
                ZStack {
                    Circle()
                        .strokeBorder(currentDest.color.opacity(0.82), lineWidth: 2.2)
                        .frame(width: 68, height: 68)
                    Circle()
                        .strokeBorder(currentDest.color.opacity(0.55), lineWidth: 0.9)
                        .frame(width: 58, height: 58)
                    VStack(spacing: 1) {
                        Text("到达纪念")
                            .font(.system(size: 7.5, weight: .bold))
                        Text(currentDest.station)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                        Text(todayStampDate)
                            .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(currentDest.color.opacity(0.84))
                }
                .rotationEffect(.degrees(-13))
                .offset(x: 74, y: -24)
                .transition(.scale(scale: 1.35).combined(with: .opacity))
            }

            MotionSpecularSheenView(motion: motion, cornerRadius: 16, intensity: 0.18)
        }
        .clipShape(OnboardingNotchedTicketShape(cornerRadius: 16, notchRadius: 6))
        .shadow(color: Color(red: 0.56, green: 0.28, blue: 0.24).opacity(0.32), radius: 20, y: 10)
    }

    private var stamperTool: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            currentDest.color,
                            currentDest.color.opacity(0.78)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 52, height: 52)
                .overlay(
                    Circle()
                        .strokeBorder(.white.opacity(0.45), lineWidth: 1.4)
                )
                .shadow(color: currentDest.color.opacity(0.55), radius: 12, y: 6)

            VStack(spacing: 1) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 15, weight: .bold))
                Text("盖章")
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
            }
            .foregroundStyle(.white)
        }
    }

    private var stamperOffset: CGSize {
        switch stamperState {
        case .hovering:
            return CGSize(width: 114, height: -76 + (stamperFloat ? -5 : 4))
        case .lifting:
            return CGSize(width: 82, height: -92)
        case .pressing:
            return CGSize(width: 74, height: -24)
        }
    }

    private var stamperScale: CGFloat {
        switch stamperState {
        case .hovering: return 1.0
        case .lifting: return 1.22
        case .pressing: return 0.90
        }
    }

    private var stamperRotation: Double {
        switch stamperState {
        case .hovering: return 14
        case .lifting: return -6
        case .pressing: return -13
        }
    }

    private func performStamp() {
        guard stamperState == .hovering else { return }

        let nextIndex = stampCount == 0 ? 0 : (currentDestinationIndex + 1) % destinations.count

        // Lift anticipation
        withAnimation(.easeOut(duration: 0.14)) {
            stamperState = .lifting
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(130))

            // Impact slam
            withAnimation(.spring(response: 0.16, dampingFraction: 0.56)) {
                stamperState = .pressing
                ticketDip = 1.0
            }

            try? await Task.sleep(for: .milliseconds(75))
            HapticManager.stampImpact()
            sparkleTrigger += 1

            withAnimation(FolioMotion.stampSpring) {
                currentDestinationIndex = nextIndex
                stampVisible = true
                stampCount += 1
            }

            try? await Task.sleep(for: .milliseconds(140))
            withAnimation(.spring(response: 0.36, dampingFraction: 0.68)) {
                ticketDip = 0
                stamperState = .hovering
            }
        }
    }
}

// MARK: - Shared Onboarding Micro-Components & Shapes

private struct OnboardingBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

/// Animatable 3D card flipper that swaps front and back cleanly at exactly 90 degrees.
private struct OnboardingCardFlip3D<Front: View, Back: View>: View, Animatable {
    var degrees: Double
    @ViewBuilder var front: () -> Front
    @ViewBuilder var back: () -> Back

    var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }

    private var normalizedAngle: Double {
        let mod = degrees.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }

    private var showingBack: Bool {
        normalizedAngle >= 90 && normalizedAngle < 270
    }

    var body: some View {
        ZStack {
            front()
                .opacity(showingBack ? 0 : 1)
                .allowsHitTesting(!showingBack)

            back()
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(showingBack ? 1 : 0)
                .allowsHitTesting(showingBack)
        }
        .rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
    }
}

private struct InteractiveHintPill: View {
    let icon: String
    let text: String
    let highlighted: Bool
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(highlighted ? tint : .white.opacity(0.74))
            Text(text)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(highlighted ? .white : .white.opacity(0.76))
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            highlighted ? tint.opacity(0.16) : Color.white.opacity(0.08),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    highlighted ? tint.opacity(0.42) : Color.white.opacity(0.14),
                    lineWidth: 0.9
                )
        )
        .animation(.spring(response: 0.34, dampingFraction: 0.76), value: highlighted)
    }
}

private struct OnboardingSparkleBurst: View {
    let trigger: Int
    let colors: [Color]

    @State private var expanded = false
    @State private var visible = false

    private let vectors: [(dx: CGFloat, dy: CGFloat, size: CGFloat, isSquare: Bool)] = [
        (-86, -54, 7, false),
        (92, -48, 6.5, true),
        (-58, -88, 6, true),
        (60, -84, 7.5, false),
        (-102, 10, 5.5, false),
        (104, 14, 6, true),
        (-28, -96, 5, false),
        (26, -92, 6, false)
    ]

    var body: some View {
        ZStack {
            ForEach(0..<vectors.count, id: \.self) { i in
                let v = vectors[i]
                let color = colors[i % max(1, colors.count)]
                Group {
                    if v.isSquare {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(color)
                            .rotationEffect(.degrees(expanded ? 58 : 0))
                    } else {
                        Circle()
                            .fill(color)
                    }
                }
                .frame(width: v.size, height: v.size)
                .offset(
                    x: expanded ? v.dx : v.dx * 0.14,
                    y: expanded ? v.dy : v.dy * 0.14
                )
                .scaleEffect(expanded ? 0.55 : 1.15)
                .opacity(visible ? (expanded ? 0 : 0.95) : 0)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            expanded = false
            visible = true
            withAnimation(.easeOut(duration: 0.62)) {
                expanded = true
            }
        }
    }
}

private struct OnboardingPocketFrontShape: InsettableShape {
    var cornerRadius: CGFloat = 28
    var notchWidth: CGFloat = 70
    var notchDepth: CGFloat = 17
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

private struct OnboardingNotchedTicketShape: Shape {
    var cornerRadius: CGFloat = 16
    var notchRadius: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cr = cornerRadius
        let nr = notchRadius
        let midY = rect.height * 0.46

        path.move(to: CGPoint(x: rect.minX + cr, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cr, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: midY - nr))
        path.addArc(
            center: CGPoint(x: rect.maxX, y: midY),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX, y: midY + nr))
        path.addArc(
            center: CGPoint(x: rect.minX, y: midY),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cr))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

#Preview {
    OnboardingView(onComplete: {})
}
