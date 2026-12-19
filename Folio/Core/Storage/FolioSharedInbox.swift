import Foundation

struct PendingSharedImport: Codable, Identifiable {
    let id: UUID
    let createdAt: Date
    let text: String?
    let imageData: Data?

    init(text: String? = nil, imageData: Data? = nil) {
        self.id = UUID()
        self.createdAt = Date()
        self.text = text
        self.imageData = imageData
    }
}

enum FolioSharedInbox {
    static let appGroupID = "group.com.iamlay.folio"
    static let urlScheme = "folio"
    static let importURL = URL(string: "folio://import")!

    private static let fileName = "pending_shared_import.json"

    static var isAppGroupAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil
    }

    private static func inboxFileURL() -> URL? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            return nil
        }
        return container.appendingPathComponent(fileName)
    }

    @discardableResult
    static func savePendingImport(_ item: PendingSharedImport) -> Bool {
        guard let url = inboxFileURL() else { return false }
        do {
            let data = try JSONEncoder().encode(item)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func consumePendingImport() -> PendingSharedImport? {
        guard let url = inboxFileURL(),
              FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: url)
        }
        guard let data = try? Data(contentsOf: url),
              let item = try? JSONDecoder().decode(PendingSharedImport.self, from: data) else {
            return nil
        }
        return item
    }
}
