import Foundation
import Observation
import StoreKit

enum ProFeatureTrigger: String, Identifiable {
    case general
    case a4Imposition
    case iCloudSync
    case posterThemes

    var id: String { rawValue }

    var headline: String {
        switch self {
        case .general:
            return L10n.tr("一次买断，永久珍藏")
        case .a4Imposition:
            return L10n.tr("解锁 A4 省纸多张拼版打印")
        case .iCloudSync:
            return L10n.tr("解锁 iCloud 私有跨设备同步")
        case .posterThemes:
            return L10n.tr("解锁高级海报主题与票根长图")
        }
    }

    var subtitle: String {
        switch self {
        case .general:
            return L10n.tr("告别按月订阅，一次性解锁 Foliot 全部专业收藏与导出工具。")
        case .a4Imposition:
            return L10n.tr("单张 1:1 打印永久免费；升级 Pro 即可将多张火车票拼入单页 A4（每页最多 8 张）并批量导出。")
        case .iCloudSync:
            return L10n.tr("本地存储与 JSON 备份永久免费；升级 Pro 即可通过您个人的私有 CloudKit 自动跨设备同步。")
        case .posterThemes:
            return L10n.tr("暗夜美术馆年度海报永久免费；升级 Pro 解锁复古手账纸、经典铁路蓝与票根收藏长图导出。")
        }
    }
}

@Observable
@MainActor
final class FolioStoreManager {
    static let shared = FolioStoreManager()

    static let proLifetimeProductID = "com.iamlay.folio.pro.lifetime"
    private static let cachedProKey = "folio.pro.lifetime.cached.v1"

    private(set) var proProduct: Product? = nil
    private(set) var isProUnlocked: Bool
    private(set) var isLoadingProduct = false
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    private(set) var isRedeemingCode = false
    var statusMessage: String? = nil
    var errorMessage: String? = nil

    #if DEBUG
    var debugProOverride: Bool = false {
        didSet {
            Task { await refreshEntitlements() }
        }
    }
    #endif

    private var updatesTask: Task<Void, Never>? = nil

    private init() {
        self.isProUnlocked = UserDefaults.standard.bool(forKey: Self.cachedProKey)
        startListeningForTransactions()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    var effectivePriceText: String {
        proProduct?.displayPrice ?? "¥18"
    }

    func loadProducts() async {
        guard !isLoadingProduct else { return }
        isLoadingProduct = true
        defer { isLoadingProduct = false }

        do {
            let products = try await Product.products(for: [Self.proLifetimeProductID])
            proProduct = products.first(where: { $0.id == Self.proLifetimeProductID })
        } catch {
            // Keep graceful fallback; user can retry on paywall
        }
    }

    func refreshEntitlements() async {
        var unlocked = false

        for await verificationResult in Transaction.currentEntitlements {
            if case .verified(let transaction) = verificationResult,
               transaction.productID == Self.proLifetimeProductID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }

        #if DEBUG
        if debugProOverride {
            unlocked = true
        }
        #endif

        isProUnlocked = unlocked
        UserDefaults.standard.set(unlocked, forKey: Self.cachedProKey)
    }

    @discardableResult
    func purchasePro() async -> Bool {
        errorMessage = nil
        statusMessage = nil

        if proProduct == nil {
            await loadProducts()
        }

        guard let product = proProduct else {
            errorMessage = "暂未获取到 App Store 商品信息。请检查网络连接，或在 Xcode Scheme 中挂载 FolioProducts.storekit 进行本地测试。"
            return false
        }

        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await refreshEntitlements()
                    statusMessage = "已成功解锁 Foliot Pro，感谢支持！"
                    HapticManager.success()
                    return true
                case .unverified(_, let verificationError):
                    errorMessage = "购买凭证校验失败：\(verificationError.localizedDescription)"
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                statusMessage = "购买正在等待审批（例如家人共享请求），通过后将自动解锁。"
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = "购买未能完成：\(error.localizedDescription)"
            return false
        }
    }

    func restorePurchases() async {
        errorMessage = nil
        statusMessage = nil
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if isProUnlocked {
                statusMessage = "已恢复你的 Foliot Pro 永久权益。"
                HapticManager.success()
            } else {
                statusMessage = "当前 Apple ID 下未找到历史购买记录。"
            }
        } catch {
            errorMessage = "恢复购买失败：\(error.localizedDescription)"
        }
    }

    @discardableResult
    func handleOfferCodeRedemptionResult(_ result: Result<Void, any Error>) async -> Bool {
        errorMessage = nil
        statusMessage = nil
        isRedeemingCode = true
        defer { isRedeemingCode = false }

        switch result {
        case .success:
            await refreshEntitlements()
            if isProUnlocked {
                statusMessage = L10n.tr("兑换成功！已永久解锁 Foliot Pro。")
                HapticManager.success()
                return true
            }
            return false
        case .failure(let error):
            errorMessage = String(
                format: L10n.tr("无法打开兑换码页面：%@"),
                error.localizedDescription
            )
            return false
        }
    }

    private func startListeningForTransactions() {
        updatesTask?.cancel()
        updatesTask = Task.detached(priority: .background) { [weak self] in
            for await verificationResult in Transaction.updates {
                if case .verified(let transaction) = verificationResult {
                    await transaction.finish()
                    await MainActor.run {
                        guard let self else { return }
                        let wasUnlocked = self.isProUnlocked
                        Task {
                            await self.refreshEntitlements()
                            if !wasUnlocked && self.isProUnlocked {
                                self.statusMessage = L10n.tr("兑换成功！已永久解锁 Foliot Pro。")
                                HapticManager.success()
                            }
                        }
                    }
                }
            }
        }
    }
}
