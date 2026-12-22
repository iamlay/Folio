import StoreKit
import SwiftUI

struct FolioProPaywallSheet: View {
    var trigger: ProFeatureTrigger = .general
    var onUnlocked: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var store = FolioStoreManager.shared
    @State private var showOfferCodeSheet = false

    private var palette: FolioThemePalette {
        FolioThemePalette.resolve(for: colorScheme)
    }

    private struct ProPerk: Identifiable {
        let id: ProFeatureTrigger
        let icon: String
        let title: String
        let detail: String
        let tint: Color
    }

    private let perks: [ProPerk] = [
        ProPerk(
            id: .a4Imposition,
            icon: "rectangle.grid.2x2.fill",
            title: "A4 省纸拼版与批量打印",
            detail: "每页自动排版 8 张 86×54mm 实体比例纪念票，支持批量导出全部车票 PDF。",
            tint: Color(red: 0.48, green: 0.78, blue: 1.0)
        ),
        ProPerk(
            id: .iCloudSync,
            icon: "icloud.fill",
            title: "iCloud 私有跨设备同步",
            detail: "使用您个人 Apple 账户的私有 CloudKit 自动同步卡包，零第三方服务器。",
            tint: Color(red: 0.48, green: 0.88, blue: 0.72)
        ),
        ProPerk(
            id: .posterThemes,
            icon: "photo.artframe",
            title: "高级收藏海报主题与票根长图",
            detail: "解锁复古手账纸、经典铁路蓝海报皮肤，以及展示多张蓝票的票根长图版式。",
            tint: Color(red: 0.96, green: 0.76, blue: 0.42)
        ),
        ProPerk(
            id: .general,
            icon: "sparkles",
            title: "一次买断，覆盖未来新票种材质",
            detail: "无任何订阅费，支持家庭共享；后续新增电影票、演出票等高级材质永久包含。",
            tint: Color(red: 0.86, green: 0.60, blue: 1.0)
        )
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        palette.canvasTop,
                        palette.canvasBottom
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        heroBadge
                        perksList
                        purchaseCard
                        legalFooter
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 34)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(palette.tertiaryText)
                    }
                }
            }
            .preferredColorScheme(appearanceManager.effectiveColorScheme)
            .offerCodeRedemption(isPresented: $showOfferCodeSheet) { result in
                Task {
                    let unlocked = await store.handleOfferCodeRedemptionResult(result)
                    if unlocked {
                        onUnlocked?()
                        dismiss()
                    }
                }
            }
            .onChange(of: store.isProUnlocked) { oldValue, newValue in
                if !oldValue && newValue && !store.isPurchasing && !store.isRedeemingCode {
                    onUnlocked?()
                    dismiss()
                }
            }
            .task {
                if store.proProduct == nil {
                    await store.loadProducts()
                }
            }
        }
    }

    private var heroBadge: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.96, green: 0.78, blue: 0.45).opacity(0.32),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 6,
                            endRadius: 54
                        )
                    )
                    .frame(width: 108, height: 108)

                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.96, green: 0.82, blue: 0.52),
                                Color(red: 0.80, green: 0.58, blue: 0.28)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 68, height: 68)
                    .overlay {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(Color(red: 0.14, green: 0.10, blue: 0.04))
                    }
                    .shadow(color: Color(red: 0.96, green: 0.78, blue: 0.45).opacity(0.35), radius: 18, y: 8)
            }

            HStack(spacing: 6) {
                Text("FOLIOT PRO")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(palette.accentGold)
                Text("·")
                    .foregroundStyle(palette.tertiaryText)
                Text("一次买断 · 永久有效")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
            }

            Text(trigger.headline)
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryText)
                .multilineTextAlignment(.center)

            Text(trigger.subtitle)
                .font(.system(size: 13.5))
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
    }

    private var perksList: some View {
        VStack(spacing: 10) {
            ForEach(perks) { perk in
                let isHighlighted = perk.id == trigger && trigger != .general
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: perk.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(perk.tint)
                        .frame(width: 36, height: 36)
                        .background(perk.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(L10n.tr(perk.title))
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(palette.primaryText)
                            if isHighlighted {
                                Text("当前功能")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(perk.tint, in: Capsule())
                            }
                        }
                        Text(L10n.tr(perk.detail))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(
                    isHighlighted ? palette.surfaceStrong : palette.surface,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            isHighlighted ? perk.tint.opacity(0.55) : palette.border,
                            lineWidth: isHighlighted ? 1.1 : 0.8
                        )
                )
            }
        }
    }

    private var purchaseCard: some View {
        VStack(spacing: 12) {
            if store.isProUnlocked {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(palette.accentMint)
                    Text("已永久解锁 Foliot Pro")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(palette.accentMint.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                Button {
                    Task {
                        let success = await store.purchasePro()
                        if success {
                            onUnlocked?()
                            dismiss()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if store.isPurchasing {
                            ProgressView()
                                .tint(.black)
                        } else {
                            Text("一次买断解锁 Pro · \(store.effectivePriceText)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.98, green: 0.86, blue: 0.60),
                                Color(red: 0.92, green: 0.72, blue: 0.38)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: Capsule()
                    )
                    .shadow(color: Color(red: 0.96, green: 0.78, blue: 0.45).opacity(0.32), radius: 14, y: 6)
                }
                .disabled(store.isPurchasing || store.isRestoring || store.isRedeemingCode)
            }

            if let statusMessage = store.statusMessage {
                Text(statusMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.accentMint)
                    .multilineTextAlignment(.center)
            }

            if let errorMessage = store.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 14) {
                Button {
                    Task { await store.restorePurchases() }
                } label: {
                    HStack(spacing: 6) {
                        if store.isRestoring {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(palette.secondaryText)
                        }
                        Text("恢复购买")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText.opacity(0.80))
                    }
                    .padding(.vertical, 6)
                }
                .disabled(store.isPurchasing || store.isRestoring || store.isRedeemingCode)

                if !store.isProUnlocked {
                    Text("·")
                        .foregroundStyle(palette.tertiaryText)

                    Button {
                        HapticManager.cardTap()
                        showOfferCodeSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            if store.isRedeemingCode {
                                ProgressView()
                                    .scaleEffect(0.8)
                                    .tint(palette.secondaryText)
                            } else {
                                Image(systemName: "ticket")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            Text("输入兑换码")
                                .font(.system(size: 13.5, weight: .semibold))
                        }
                        .foregroundStyle(palette.primaryText.opacity(0.80))
                        .padding(.vertical, 6)
                    }
                    .disabled(store.isPurchasing || store.isRestoring || store.isRedeemingCode)
                }
            }
        }
    }

    private var legalFooter: some View {
        VStack(spacing: 10) {
            Text("一次买断非消耗型内购，无自动续费，支持同一 Apple ID 与家人共享免费恢复。免费版核心卡片管理、离线 OCR 与单张 1:1 打印永久免费。")
                .font(.system(size: 11))
                .foregroundStyle(palette.tertiaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            HStack(spacing: 14) {
                Link("隐私政策", destination: URL(string: "https://folio.iamlay.com/privacy")!)
                Text("·").foregroundStyle(palette.tertiaryText)
                Link("使用条款", destination: URL(string: "https://folio.iamlay.com/terms")!)
                Text("·").foregroundStyle(palette.tertiaryText)
                Link("技术支持", destination: URL(string: "https://folio.iamlay.com/support")!)
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(palette.secondaryText)
        }
    }
}
