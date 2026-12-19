import SwiftUI
import UIKit
import UniformTypeIdentifiers

@objc(ShareViewController)
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()

        let rootView = ShareExtensionRootView(
            extensionContext: extensionContext,
            onOpenHostApp: { [weak self] url in
                self?.openHostApp(url: url)
            },
            onCancel: { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil)
            }
        )

        let hosting = UIHostingController(rootView: rootView)
        addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        hosting.view.backgroundColor = .clear
        view.addSubview(hosting.view)

        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        hosting.didMove(toParent: self)
    }

    private func openHostApp(url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                break
            }
            responder = current.next
        }
        extensionContext?.completeRequest(returningItems: nil)
    }
}

private struct ShareExtensionRootView: View {
    let extensionContext: NSExtensionContext?
    let onOpenHostApp: (URL) -> Void
    let onCancel: () -> Void

    @State private var sharedImage: UIImage? = nil
    @State private var sharedImageData: Data? = nil
    @State private var sharedText: String? = nil
    @State private var isLoading = true
    @State private var statusMessage: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if isLoading {
                    Spacer()
                    ProgressView("正在读取分享内容…")
                    Spacer()
                } else {
                    if let sharedImage {
                        Image(uiImage: sharedImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                            )
                            .padding(.horizontal, 20)
                    } else if let sharedText {
                        ScrollView {
                            Text(sharedText)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                        }
                        .frame(maxHeight: 180)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 20)
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 30))
                                .foregroundStyle(.orange)
                            Text("未检测到支持的图片或文本内容")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 36)
                    }

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.system(size: 12))
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }

                    Spacer()

                    Button {
                        importIntoFolio()
                    } label: {
                        Label("导入到 Foliot 并智能识别", systemImage: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(sharedImageData == nil && sharedText == nil)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
                }
            }
            .padding(.top, 16)
            .background(Color(red: 0.08, green: 0.09, blue: 0.12).ignoresSafeArea())
            .navigationTitle("导入到 Foliot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        onCancel()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            await loadSharedAttachments()
        }
    }

    private func importIntoFolio() {
        let item = PendingSharedImport(text: sharedText, imageData: sharedImageData)
        if FolioSharedInbox.savePendingImport(item) {
            onOpenHostApp(FolioSharedInbox.importURL)
            return
        }

        // Fallback when App Group capability is not yet enabled: pass text via URL query
        if let text = sharedText,
           var components = URLComponents(url: FolioSharedInbox.importURL, resolvingAgainstBaseURL: false) {
            components.queryItems = [URLQueryItem(name: "text", value: String(text.prefix(1500)))]
            if let fallbackURL = components.url {
                onOpenHostApp(fallbackURL)
                return
            }
        }

        statusMessage = "请先在 Xcode 为 Foliot 与 Share Extension 开启 App Group（\(FolioSharedInbox.appGroupID)）以传输图片。"
    }

    private func loadSharedAttachments() async {
        defer { isLoading = false }
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else { return }

        for item in items {
            guard let providers = item.attachments else { continue }
            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    if let data = await loadImageData(from: provider),
                       let image = UIImage(data: data) {
                        sharedImage = image
                        sharedImageData = image.jpegData(compressionQuality: 0.9) ?? data
                        return
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    if let text = await loadText(from: provider), !text.isEmpty {
                        sharedText = text
                        return
                    }
                }
            }
        }
    }

    private func loadImageData(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { item, _ in
                if let url = item as? URL, let data = try? Data(contentsOf: url) {
                    continuation.resume(returning: data)
                } else if let image = item as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
                    continuation.resume(returning: data)
                } else if let data = item as? Data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadText(from provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                if let text = item as? String {
                    continuation.resume(returning: text.trimmingCharacters(in: .whitespacesAndNewlines))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
