import SwiftUI

struct GiftCardFrontView: View {
    let card: FolioCard
    let payload: GiftCardPayload
    var tiltX: Double = 0
    var tiltY: Double = 0
    var motion: MotionManager? = nil
    var isCompact: Bool = false

    var body: some View {
        ZStack {
            // Rich Wallet-style metallic gradient background
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: card.theme.gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Soft ambient glass orb (isolated so tilt updates don't re-render the card)
            MotionAmbientOrbView(
                motion: motion,
                fallbackTiltX: tiltX,
                fallbackTiltY: tiltY
            )

            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(alignment: .center) {
                    HStack(spacing: 8) {
                        Image(systemName: "giftcard.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                        Text(payload.brandName)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Text(payload.regionLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
                }

                Spacer(minLength: isCompact ? 12 : 28)

                // Balance
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(card.status == .used ? payload.formattedAmount : payload.formattedRemaining)
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    if card.status == .active && payload.remainingAmount != payload.amount {
                        Text("面值 \(payload.formattedAmount)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }

                Spacer(minLength: isCompact ? 8 : 16)

                // Footer
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Gift Card")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.70))
                        Text(payload.maskedCode)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.90))
                    }

                    Spacer()

                    StatusPillView(status: card.status, isLightSurface: false)
                }
            }
            .padding(22)

            // Redeemed Stamp Overlay
            if card.status == .used {
                RedeemedStampBadge(text: "已使用", subtext: "REDEEMED")
                    .rotationEffect(.degrees(-14))
                    .offset(x: 68, y: 10)
            }

            // Specular metallic sheen (isolated from card layout)
            MotionSpecularSheenView(
                motion: motion,
                fallbackTiltX: tiltX,
                fallbackTiltY: tiltY,
                cornerRadius: 24,
                intensity: 0.28
            )
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .compositingGroup()
        .drawingGroup(opaque: false)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(card.theme.gradientColors.last ?? Color.black)
                .shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 8)
        }
    }
}

struct StatusPillView: View {
    let status: CardStatus
    let isLightSurface: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(status.displayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isLightSurface ? Color.black.opacity(0.78) : .white.opacity(0.92))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            isLightSurface ? Color.white.opacity(0.65) : Color.black.opacity(0.28),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    isLightSurface ? Color.black.opacity(0.08) : Color.white.opacity(0.18),
                    lineWidth: 0.8
                )
        )
    }

    private var dotColor: Color {
        switch status {
        case .active: return Color(red: 0.25, green: 0.86, blue: 0.48)
        case .used: return Color(red: 0.65, green: 0.68, blue: 0.74)
        case .expired: return Color(red: 0.96, green: 0.42, blue: 0.36)
        case .archived: return Color(red: 0.56, green: 0.60, blue: 0.68)
        }
    }
}

struct RedeemedStampBadge: View {
    let text: String
    let subtext: String

    var body: some View {
        VStack(spacing: 1) {
            Text(text)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
            Text(subtext)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(1.6)
        }
        .foregroundStyle(Color(red: 0.98, green: 0.92, blue: 0.92).opacity(0.88))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color(red: 0.98, green: 0.92, blue: 0.92).opacity(0.75), lineWidth: 1.8)
        )
    }
}
