import SwiftUI

struct TrashSheet: View {
    let trashedCards: [FolioCard]
    var onRestore: (FolioCard) -> Void
    var onPermanentDelete: (FolioCard) -> Void
    var onEmptyTrash: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var appearanceManager = FolioAppearanceManager.shared
    @State private var showEmptyConfirm = false
    @State private var pendingPermanentDelete: FolioCard? = nil

    var body: some View {
        NavigationStack {
            Group {
                if trashedCards.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "trash.slash")
                            .font(.system(size: 38, weight: .light))
                            .foregroundStyle(.secondary)
                        Text("废纸篓是空的")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                        Text("删除的卡片会在这里保留 30 天，期间随时可以恢复。")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            ForEach(trashedCards) { card in
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: card.theme.gradientColors,
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 48, height: 32)
                                        Image(systemName: card.category.systemImage)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(card.theme.isLightSurface ? Color.black.opacity(0.65) : .white.opacity(0.9))
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(card.title)
                                            .font(.system(size: 15, weight: .semibold))
                                            .lineLimit(1)
                                        Text("\(card.subtitle) · 剩余 \(card.daysUntilPermanentDeletion) 天")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    Button {
                                        HapticManager.success()
                                        withAnimation(FolioMotion.deckSpring) {
                                            onRestore(card)
                                        }
                                    } label: {
                                        Text("恢复")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Color.accentColor)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.accentColor.opacity(0.16), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 4)
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        HapticManager.success()
                                        onRestore(card)
                                    } label: {
                                        Label("恢复", systemImage: "arrow.uturn.backward")
                                    }
                                    .tint(.green)
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        pendingPermanentDelete = card
                                    } label: {
                                        Label("彻底删除", systemImage: "trash.fill")
                                    }
                                }
                            }
                        } footer: {
                            Text("卡片在废纸篓保留 30 天后将自动彻底清除。右滑可快速恢复，左滑可彻底删除。")
                        }
                    }
                }
            }
            .navigationTitle("废纸篓")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !trashedCards.isEmpty {
                        Button("清空", role: .destructive) {
                            showEmptyConfirm = true
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "彻底删除「\(pendingPermanentDelete?.title ?? "")」？",
                isPresented: Binding(
                    get: { pendingPermanentDelete != nil },
                    set: { if !$0 { pendingPermanentDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("彻底删除", role: .destructive) {
                    if let card = pendingPermanentDelete {
                        HapticManager.stampImpact()
                        onPermanentDelete(card)
                    }
                    pendingPermanentDelete = nil
                }
                Button("取消", role: .cancel) {
                    pendingPermanentDelete = nil
                }
            } message: {
                Text("彻底删除后将无法恢复。")
            }
            .confirmationDialog(
                "清空废纸篓中的所有 \(trashedCards.count) 张卡片？",
                isPresented: $showEmptyConfirm,
                titleVisibility: .visible
            ) {
                Button("全部彻底删除", role: .destructive) {
                    HapticManager.stampImpact()
                    onEmptyTrash()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("清空后所有已删除卡片将无法恢复。")
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }
}
