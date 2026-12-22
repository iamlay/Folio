import SwiftData
import SwiftUI

@main
struct FolioApp: App {
    private let storage = FolioModelContainerFactory.makeContainer()
    @State private var languageManager = FolioLanguageManager.shared
    @State private var appearanceManager = FolioAppearanceManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView(isUsingCloudKit: storage.isUsingCloudKit)
                .environment(\.locale, languageManager.effectiveLocale)
                .preferredColorScheme(appearanceManager.effectiveColorScheme)
                .id(languageManager.selectedLanguage.rawValue)
        }
        .modelContainer(storage.container)
    }
}
