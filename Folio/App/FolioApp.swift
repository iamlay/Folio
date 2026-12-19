import SwiftData
import SwiftUI

@main
struct FolioApp: App {
    private let storage = FolioModelContainerFactory.makeContainer()

    var body: some Scene {
        WindowGroup {
            ContentView(isUsingCloudKit: storage.isUsingCloudKit)
        }
        .modelContainer(storage.container)
    }
}
