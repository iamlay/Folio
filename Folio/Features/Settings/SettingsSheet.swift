import CloudKit
import StoreKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsSheet: View {
    let allCards: [FolioCard]
    let activeCount: Int
    let trashedCount: Int
    let isUsingCloudKit: Bool
    var onReplayOnboarding: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var store = FolioStoreManager.shared
    @State private var languageManager = FolioLanguageManager.shared
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var paywallTrigger: ProFeatureTrigger? = nil
    @State private var showOfferCodeSheet = false
    @State private var proRedeemFeedback: String? = nil
    @State private var proRedeemIsError = false

    @State private var iCloudSyncEnabled = FolioSyncPreference.isICloudEnabled
    @State private var printerSoundEnabled = FolioSoundPreference.isPrinterSoundEnabled
    @State private var showRestartHint = false
    @State private var iCloudAccountStatusText: String = "检查中…"

    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDocument: FolioBackupDocument? = nil
    @State private var lastBackupDate: Date? = FolioSyncPreference.lastBackupDate
    @State private var feedbackMessage: String? = nil
    @State private var feedbackIsError = false
    @State private var showPrivacySheet = false

    var body: some View {
        NavigationStack {
            Form {
                // Foliot Pro Section
                Section {
                    Button {
                        HapticManager.cardTap()
                        paywallTrigger = .general
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: store.isProUnlocked ? "checkmark.seal.fill" : "crown.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(
                                    store.isProUnlocked
                                        ? Color(red: 0.48, green: 0.88, blue: 0.72)
                                        : Color(red: 0.96, green: 0.78, blue: 0.45)
                                )
                                .frame(width: 34, height: 34)
                                .background(
                                    (store.isProUnlocked
                                        ? Color(red: 0.48, green: 0.88, blue: 0.72)
                                        : Color(red: 0.96, green: 0.78, blue: 0.45)
                                    ).opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.isProUnlocked ? "Foliot Pro 已永久解锁" : "升级 Foliot Pro（一次买断）")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Text(store.isProUnlocked
                                     ? "已享 A4 拼版打印、iCloud 同步与全部高级海报主题"
                                     : "无订阅费 · 解锁 A4 拼版打印、iCloud 同步与高级海报")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if !store.isProUnlocked {
                                Text(store.effectivePriceText)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color(red: 0.96, green: 0.78, blue: 0.45), in: Capsule())
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    if !store.isProUnlocked {
                        Button {
                            HapticManager.cardTap()
                            proRedeemFeedback = nil
                            showOfferCodeSheet = true
                        } label: {
                            Label("兑换优惠码", systemImage: "ticket")
                        }
                        .disabled(store.isRedeemingCode)
                    }

                    if let proRedeemFeedback {
                        Label(
                            proRedeemFeedback,
                            systemImage: proRedeemIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
                        )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(proRedeemIsError ? Color.orange : Color.green)
                    }

                    #if DEBUG
                    Toggle("开发调试：模拟已解锁 Pro", isOn: $store.debugProOverride)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    #endif
                } header: {
                    Text("Foliot Pro")
                }

                // iCloud Sync Section
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: isUsingCloudKit ? "icloud.fill" : "internaldrive.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(isUsingCloudKit ? Color.accentColor : .secondary)
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isUsingCloudKit ? "iCloud 私有同步已连接" : "当前为本地存储模式")
                                .font(.system(size: 15, weight: .semibold))
                            Text(isUsingCloudKit ? iCloudAccountStatusText : "容器 \(FolioSyncPreference.cloudContainerIdentifier) 未启用时自动降级本地")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    if FolioModelContainerFactory.isCloudKitConfiguredInEntitlements {
                        Toggle(isOn: $iCloudSyncEnabled) {
                            HStack(spacing: 6) {
                                Text("启用 iCloud 私有同步")
                                if !store.isProUnlocked {
                                    Text("PRO")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color(red: 0.96, green: 0.78, blue: 0.45), in: Capsule())
                                }
                            }
                        }
                        .onChange(of: iCloudSyncEnabled) { _, newValue in
                            if newValue && !store.isProUnlocked {
                                iCloudSyncEnabled = false
                                paywallTrigger = .iCloudSync
                                HapticManager.cardTap()
                                return
                            }
                            FolioSyncPreference.isICloudEnabled = newValue
                            showRestartHint = true
                            HapticManager.cardTap()
                        }

                        if showRestartHint {
                            Label("同步开关变更将在重新启动 Foliot 后生效。", systemImage: "arrow.clockwise.circle")
                                .font(.system(size: 12))
                                .foregroundStyle(.orange)
                        }
                    } else {
                        Label("当前版本使用纯本地安全存储，推荐使用下方 JSON 导出进行备份迁移。", systemImage: "lock.shield")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("iCloud 私有同步（CloudKit）")
                } footer: {
                    Text("同步仅使用您个人 Apple 账户的私有 CloudKit 数据库，开发者无法访问任何卡片或兑换码数据。在 Xcode 的 Signing & Capabilities 中开启 iCloud (CloudKit) 后即可自动跨设备同步。")
                }

                // Local JSON Backup & Restore Section
                Section {
                    HStack {
                        Text("当前数据")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("有效 \(activeCount) 张 · 废纸篓 \(trashedCount) 张")
                            .font(.system(size: 14, weight: .medium))
                    }

                    if let lastBackupDate {
                        HStack {
                            Text("上次备份")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(lastBackupDate.formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        HapticManager.cardTap()
                        exportDocument = FolioBackupDocument(cards: allCards)
                        showExporter = true
                    } label: {
                        Label("导出 JSON 备份文件", systemImage: "square.and.arrow.up")
                    }
                    .disabled(allCards.isEmpty)

                    Button {
                        HapticManager.cardTap()
                        showImporter = true
                    } label: {
                        Label("从 JSON 备份恢复", systemImage: "square.and.arrow.down")
                    }

                    if let feedbackMessage {
                        Label(feedbackMessage, systemImage: feedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(feedbackIsError ? Color.orange : Color.green)
                    }
                } header: {
                    Text("本地 JSON 备份与恢复")
                } footer: {
                    Text("导出的 JSON 包含礼品卡兑换码等明文信息，建议保存至受密码保护的 iCloud 云盘或个人安全目录。恢复时按卡片 ID 自动去重合并，不会产生重复卡片。")
                }

                // Appearance & Language
                Section {
                    Picker(selection: $appearanceManager.selectedAppearance) {
                        ForEach(AppAppearance.allCases) { mode in
                            Label(mode.displayName, systemImage: mode.systemImage).tag(mode)
                        }
                    } label: {
                        Label("外观主题", systemImage: appearanceManager.selectedAppearance.systemImage)
                    }
                    .onChange(of: appearanceManager.selectedAppearance) { _, _ in
                        HapticManager.cardTap()
                    }

                    Picker(selection: $languageManager.selectedLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    } label: {
                        Label("应用语言", systemImage: "globe")
                    }

                    Toggle(isOn: $printerSoundEnabled) {
                        Label("电影票打印微音效", systemImage: "speaker.wave.2")
                    }
                    .onChange(of: printerSoundEnabled) { _, newValue in
                        FolioSoundPreference.isPrinterSoundEnabled = newValue
                        HapticManager.cardTap()
                        if newValue {
                            ThermalPrinterAudioEngine.shared.prepareIfNeeded()
                            ThermalPrinterAudioEngine.shared.playStep(index: 0)
                        }
                    }
                } header: {
                    Text("外观与语言")
                } footer: {
                    Text("支持随时手动切换「黑橡暗夜」与「缟白手账」；电影票打印音效遵守系统静音键，不会中断后台音乐。")
                }

                // Privacy & About
                Section("隐私与关于") {
                    Button {
                        HapticManager.cardTap()
                        showPrivacySheet = true
                    } label: {
                        Label("隐私政策与使用条款", systemImage: "hand.raised.fill")
                    }
                    Button {
                        HapticManager.cardTap()
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(260))
                            onReplayOnboarding()
                        }
                    } label: {
                        Label("重新查看功能引导", systemImage: "sparkles.rectangle.stack")
                    }
                    HStack {
                        Text("账号体系")
                        Spacer()
                        Text("无需注册 · 本地优先")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("版本")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: FolioBackupService.defaultBackupFilename()
            ) { result in
                switch result {
                case .success:
                    let now = Date()
                    FolioSyncPreference.lastBackupDate = now
                    lastBackupDate = now
                    feedbackIsError = false
                    feedbackMessage = "已成功导出 \(allCards.count) 张卡片的 JSON 备份。"
                    HapticManager.success()
                case .failure(let error):
                    feedbackIsError = true
                    feedbackMessage = "导出失败：\(error.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    do {
                        let report = try FolioBackupService.restore(from: url, into: modelContext)
                        feedbackIsError = false
                        feedbackMessage = report.summaryText
                        HapticManager.success()
                    } catch {
                        feedbackIsError = true
                        feedbackMessage = error.localizedDescription
                    }
                case .failure(let error):
                    feedbackIsError = true
                    feedbackMessage = "无法打开文件：\(error.localizedDescription)"
                }
            }
            .task {
                await checkICloudAccountStatus()
            }
            .sheet(item: $paywallTrigger) { trigger in
                FolioProPaywallSheet(trigger: trigger) {
                    if trigger == .iCloudSync {
                        iCloudSyncEnabled = true
                        FolioSyncPreference.isICloudEnabled = true
                        showRestartHint = true
                    }
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyAndTermsSheet()
            }
            .offerCodeRedemption(isPresented: $showOfferCodeSheet) { result in
                Task {
                    let unlocked = await store.handleOfferCodeRedemptionResult(result)
                    if unlocked {
                        proRedeemIsError = false
                        proRedeemFeedback = L10n.tr("兑换成功！已永久解锁 Foliot Pro。")
                    } else if let errorMessage = store.errorMessage {
                        proRedeemIsError = true
                        proRedeemFeedback = errorMessage
                    }
                }
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }

    private func checkICloudAccountStatus() async {
        guard isUsingCloudKit else {
            iCloudAccountStatusText = "未启用 CloudKit 容器"
            return
        }
        let container = CKContainer(identifier: FolioSyncPreference.cloudContainerIdentifier)
        do {
            let status = try await container.accountStatus()
            switch status {
            case .available:
                iCloudAccountStatusText = "iCloud 账户已就绪，自动同步中"
            case .noAccount:
                iCloudAccountStatusText = "设备未登录 iCloud 账户"
            case .restricted:
                iCloudAccountStatusText = "iCloud 访问受限"
            case .temporarilyUnavailable:
                iCloudAccountStatusText = "iCloud 暂时不可用"
            case .couldNotDetermine:
                iCloudAccountStatusText = "无法确定 iCloud 状态"
            @unknown default:
                iCloudAccountStatusText = "iCloud 状态未知"
            }
        } catch {
            iCloudAccountStatusText = "等待 iCloud 授权配置"
        }
    }
}

private struct PrivacyAndTermsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var appearanceManager = FolioAppearanceManager.shared

    var body: some View {
        NavigationStack {
            List {
                Section("隐私承诺") {
                    Text("Foliot 是一款本地优先的数字票卡收纳工具，无需注册账号，不集成任何第三方统计、广告或追踪 SDK，也不会将您的礼品卡兑换码、乘车信息或图片上传至开发者服务器。")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                    Text("• 端侧 OCR：图片识别完全在设备本地通过 Apple Vision 框架完成。\n• iCloud 同步：开启后仅同步至您个人 Apple 账户的私有 CloudKit 数据库。\n• 生物识别：面容 ID / 触控 ID 仅用于本机解锁查看敏感兑换码。\n• 相册权限：仅在您主动点击「保存到相册」时写入生成的收藏海报。")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineSpacing(4)
                }

                Section("纪念票据免责声明") {
                    Text("Foliot 中生成的火车票卡面、邮戳与打印版 PDF 仅作个人旅行纪念收藏使用，不具备官方乘车、检票或财务报销凭证效力。")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }

                Section("购买与权益说明") {
                    Text("Foliot Pro 为一次买断非消耗型 App 内购买，无自动续费。您可随时在「设置 → Foliot Pro」中通过同一 Apple ID 免费恢复购买。")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }

                Section("在线文档与技术支持") {
                    Link(destination: URL(string: "https://folio.iamlay.com/privacy")!) {
                        Label("在线查看完整隐私政策", systemImage: "safari")
                    }
                    Link(destination: URL(string: "https://folio.iamlay.com/terms")!) {
                        Label("在线查看使用条款与免责声明", systemImage: "doc.text")
                    }
                    Link(destination: URL(string: "https://folio.iamlay.com/support")!) {
                        Label("技术支持与常见问题", systemImage: "questionmark.circle")
                    }
                }
            }
            .navigationTitle("隐私政策与使用条款")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}
