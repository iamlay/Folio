import LocalAuthentication
import SwiftUI
import UIKit

struct GiftCardBackView: View {
    let card: FolioCard
    let payload: GiftCardPayload
    @Binding var isUnlocked: Bool
    var onCopy: () -> Void
    var onToggleUsed: () -> Void

    @State private var authError: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.11, green: 0.12, blue: 0.15))

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)

            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack {
                    Label("卡片凭证与兑换码", systemImage: "lock.shield.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    Text(payload.purchaseChannel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }

                // Redeem Code Box
                HStack(spacing: 10) {
                    Text(isUnlocked ? payload.redeemCode : payload.maskedCode)
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer()

                    if isUnlocked {
                        Button {
                            UIPasteboard.general.string = payload.redeemCode
                            HapticManager.copy()
                            onCopy()
                        } label: {
                            Image(systemName: "doc.on.doc.fill")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(.white.opacity(0.14), in: Circle())
                        }
                        .accessibilityLabel("复制兑换码")
                    } else {
                        Button {
                            authenticateToReveal()
                        } label: {
                            Label("解锁", systemImage: "faceid")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.accentColor, in: Capsule())
                        }
                        .accessibilityLabel("使用面容ID解锁兑换码")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let authError {
                    Text(authError)
                        .font(.system(size: 11))
                        .foregroundStyle(.orange.opacity(0.9))
                }

                // Meta info
                HStack(spacing: 18) {
                    MetaItem(title: "区域", value: payload.regionLabel)
                    MetaItem(title: "面值", value: payload.formattedAmount)
                    MetaItem(title: "购买日期", value: payload.purchaseDate.formatted(date: .abbreviated, time: .omitted))
                }

                Spacer(minLength: 4)

                // Quick action footer
                HStack {
                    Text("数据仅保存在本地设备")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.42))

                    Spacer()

                    Button {
                        onToggleUsed()
                    } label: {
                        Label(
                            card.status == .used ? "恢复为待使用" : "标记已核销",
                            systemImage: card.status == .used ? "arrow.uturn.backward.circle.fill" : "checkmark.seal.fill"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(card.status == .used ? .white.opacity(0.9) : .black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            card.status == .used ? Color.white.opacity(0.16) : Color.white,
                            in: Capsule()
                        )
                    }
                }
            }
            .padding(20)
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.11, green: 0.12, blue: 0.15))
                .shadow(color: .black.opacity(0.32), radius: 18, x: 0, y: 10)
        }
    }

    private func authenticateToReveal() {
        authError = nil
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "验证身份以查看礼品卡兑换码") { success, evalError in
                Task { @MainActor in
                    if success {
                        withAnimation(FolioMotion.deckSpring) {
                            isUnlocked = true
                        }
                        HapticManager.success()
                    } else if let evalError {
                        authError = evalError.localizedDescription
                    }
                }
            }
        } else {
            // Fallback for simulator without passcode/biometrics enrolled
            withAnimation(FolioMotion.deckSpring) {
                isUnlocked = true
            }
            HapticManager.success()
        }
    }
}

private struct MetaItem: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.90))
                .lineLimit(1)
        }
    }
}
