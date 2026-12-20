import SwiftData
import SwiftUI

struct ContentView: View {
    var isUsingCloudKit: Bool = false

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \FolioCardEntity.createdAt, order: .reverse) private var entities: [FolioCardEntity]
    @State private var incomingSharedImport: PendingSharedImport? = nil
    @State private var requestedCategory: CardCategory? = nil
    @State private var showLaunchSplash = true
    @State private var showOnboarding = !FolioOnboardingPreference.hasCompleted
    @State private var deckRevealed = false

    private var activeCards: [FolioCard] {
        var seen = Set<UUID>()
        return entities
            .filter { $0.deletedAt == nil }
            .compactMap { $0.toDomain() }
            .filter { seen.insert($0.id).inserted }
    }

    private var trashedCards: [FolioCard] {
        var seen = Set<UUID>()
        return entities
            .filter { $0.deletedAt != nil }
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
            .compactMap { $0.toDomain() }
            .filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        ZStack {
            DeckView(
                cards: activeCards,
                trashedCards: trashedCards,
                isUsingCloudKit: isUsingCloudKit,
                incomingSharedImport: $incomingSharedImport,
                requestedCategory: $requestedCategory,
                onCreateCard: { card in
                    modelContext.insert(FolioCardEntity(from: card))
                    try? modelContext.save()
                    syncWidgets()
                },
                onUpdateCard: { card in
                    if let entity = entities.first(where: { $0.id == card.id }) {
                        entity.apply(from: card)
                        try? modelContext.save()
                        syncWidgets()
                    }
                },
                onMoveToTrash: { card in
                    if let entity = entities.first(where: { $0.id == card.id }) {
                        entity.deletedAt = Date()
                        entity.updatedAt = Date()
                        try? modelContext.save()
                        syncWidgets()
                    }
                },
                onRestoreCard: { card in
                    if let entity = entities.first(where: { $0.id == card.id }) {
                        entity.deletedAt = nil
                        entity.updatedAt = Date()
                        try? modelContext.save()
                        syncWidgets()
                    }
                },
                onPermanentDeleteCard: { card in
                    if let entity = entities.first(where: { $0.id == card.id }) {
                        modelContext.delete(entity)
                        try? modelContext.save()
                        syncWidgets()
                    }
                },
                onEmptyTrash: {
                    for entity in entities where entity.deletedAt != nil {
                        modelContext.delete(entity)
                    }
                    try? modelContext.save()
                    syncWidgets()
                },
                onReplayOnboarding: {
                    withAnimation(.easeInOut(duration: 0.32)) {
                        showOnboarding = true
                    }
                }
            )
            .scaleEffect((deckRevealed || !showLaunchSplash) && !showOnboarding ? 1.0 : 0.965)
            .allowsHitTesting(!showOnboarding && !showLaunchSplash)
            .animation(FolioMotion.deckSpring, value: deckRevealed)
            .animation(FolioMotion.deckSpring, value: showOnboarding)

            if showOnboarding {
                OnboardingView {
                    withAnimation(FolioMotion.deckSpring) {
                        showOnboarding = false
                        deckRevealed = true
                    }
                }
                .transition(.opacity)
                .zIndex(50)
            }

            if showLaunchSplash {
                LaunchSplashView(
                    onBeginReveal: {
                        deckRevealed = true
                    },
                    onFinished: {
                        showLaunchSplash = false
                    }
                )
                .zIndex(100)
            }
        }
        .task {
            FolioDeduplicationService.deduplicateIfNeeded(in: modelContext)
            FolioTrashService.purgeExpired(in: modelContext)
            FolioSeedService.seedIfNeeded(in: modelContext)
            checkPendingSharedImport()
            syncWidgets()
        }
        .onChange(of: entities.count) { _, _ in
            FolioDeduplicationService.deduplicateIfNeeded(in: modelContext)
            syncWidgets()
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                checkPendingSharedImport()
                syncWidgets()
            }
        }
    }

    private func syncWidgets() {
        FolioWidgetSyncBridge.sync(cards: activeCards)
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == FolioSharedInbox.urlScheme else { return }
        if url.host?.lowercased() == "deck",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let categoryRaw = components.queryItems?.first(where: { $0.name == "category" })?.value,
           let category = CardCategory(rawValue: categoryRaw) {
            requestedCategory = category
            return
        }
        if let pending = FolioSharedInbox.consumePendingImport() {
            incomingSharedImport = pending
            return
        }
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let text = components.queryItems?.first(where: { $0.name == "text" })?.value,
           !text.isEmpty {
            incomingSharedImport = PendingSharedImport(text: text)
        }
    }

    private func checkPendingSharedImport() {
        if incomingSharedImport == nil, let pending = FolioSharedInbox.consumePendingImport() {
            incomingSharedImport = pending
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: FolioCardEntity.self, inMemory: true)
}
