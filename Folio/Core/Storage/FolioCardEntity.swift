import CloudKit
import Foundation
import SwiftData

/// CloudKit-compatible SwiftData entity:
/// - No `@Attribute(.unique)` constraints (required by CloudKit private DB sync)
/// - Every non-optional property has a default value
@Model
final class FolioCardEntity {
    var id: UUID = UUID()
    var categoryRaw: String = CardCategory.giftCard.rawValue
    var title: String = ""
    var subtitle: String = ""
    var statusRaw: String = CardStatus.active.rawValue
    var themeRaw: String = CardTheme.auroraMist.rawValue
    var issuedDate: Date = Date()
    var redeemedDate: Date? = nil
    var isFavorite: Bool = false
    var notes: String = ""
    var payloadData: Data = Data()
    var deletedAt: Date? = nil
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Transient private var cachedPayloadData: Data? = nil
    @Transient private var cachedPayload: CardPayload? = nil

    private static let payloadEncoder = JSONEncoder()
    private static let payloadDecoder = JSONDecoder()

    init(from card: FolioCard) {
        self.id = card.id
        self.categoryRaw = card.category.rawValue
        self.title = card.title
        self.subtitle = card.subtitle
        self.statusRaw = card.status.rawValue
        self.themeRaw = card.theme.rawValue
        self.issuedDate = card.issuedDate
        self.redeemedDate = card.redeemedDate
        self.isFavorite = card.isFavorite
        self.notes = card.notes
        let encoded = (try? Self.payloadEncoder.encode(card.payload)) ?? Data()
        self.payloadData = encoded
        self.cachedPayloadData = encoded
        self.cachedPayload = card.payload
        self.deletedAt = card.deletedAt
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    func apply(from card: FolioCard) {
        self.categoryRaw = card.category.rawValue
        self.title = card.title
        self.subtitle = card.subtitle
        self.statusRaw = card.status.rawValue
        self.themeRaw = card.theme.rawValue
        self.issuedDate = card.issuedDate
        self.redeemedDate = card.redeemedDate
        self.isFavorite = card.isFavorite
        self.notes = card.notes
        if let encoded = try? Self.payloadEncoder.encode(card.payload) {
            self.payloadData = encoded
            self.cachedPayloadData = encoded
            self.cachedPayload = card.payload
        }
        self.deletedAt = card.deletedAt
        self.updatedAt = Date()
    }

    func toDomain() -> FolioCard? {
        guard
            let category = CardCategory(rawValue: categoryRaw),
            let status = CardStatus(rawValue: statusRaw),
            let theme = CardTheme(rawValue: themeRaw)
        else {
            return nil
        }

        let payload: CardPayload
        if let cachedPayload, cachedPayloadData == payloadData {
            payload = cachedPayload
        } else {
            guard let decoded = try? Self.payloadDecoder.decode(CardPayload.self, from: payloadData) else {
                return nil
            }
            self.cachedPayloadData = payloadData
            self.cachedPayload = decoded
            payload = decoded
        }

        return FolioCard(
            id: id,
            category: category,
            title: title,
            subtitle: subtitle,
            status: status,
            theme: theme,
            issuedDate: issuedDate,
            redeemedDate: redeemedDate,
            isFavorite: isFavorite,
            notes: notes,
            payload: payload,
            deletedAt: deletedAt
        )
    }
}

enum FolioSyncPreference {
    static let iCloudEnabledKey = "folio.iCloudSyncEnabled.v2"
    static let lastBackupDateKey = "folio.lastBackupDate.v1"
    static let cloudContainerIdentifier = "iCloud.com.iamlay.folio"

    /// Opt-in by default so builds without CloudKit entitlements never hit CKContainer's startup assertion.
    static var isICloudEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: iCloudEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: iCloudEnabledKey)
        }
    }

    static var lastBackupDate: Date? {
        get { UserDefaults.standard.object(forKey: lastBackupDateKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastBackupDateKey) }
    }
}

enum FolioModelContainerFactory {
    struct BuildResult {
        let container: ModelContainer
        let isUsingCloudKit: Bool
    }

    /// Creates a SwiftData ModelContainer with CloudKit private sync when enabled and entitled,
    /// gracefully falling back to local-only persistence if CloudKit is unavailable.
    static func makeContainer() -> BuildResult {
        let schema = Schema([FolioCardEntity.self])

        if FolioSyncPreference.isICloudEnabled {
            let cloudConfig = ModelConfiguration(
                "FolioStore",
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .private(FolioSyncPreference.cloudContainerIdentifier)
            )
            if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
                return BuildResult(container: container, isUsingCloudKit: true)
            }
        }

        let localConfig = ModelConfiguration(
            "FolioStore",
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )
        do {
            let container = try ModelContainer(for: schema, configurations: [localConfig])
            return BuildResult(container: container, isUsingCloudKit: false)
        } catch {
            // Last-resort in-memory container to guarantee zero launch crashes
            let fallback = try! ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
            )
            return BuildResult(container: fallback, isUsingCloudKit: false)
        }
    }
}

@MainActor
enum FolioTrashService {
    static let retentionDays = 30

    /// Permanently removes cards that have stayed in Trash longer than 30 days.
    static func purgeExpired(in context: ModelContext) {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) else {
            return
        }
        let descriptor = FetchDescriptor<FolioCardEntity>(
            predicate: #Predicate { entity in
                entity.deletedAt != nil
            }
        )
        guard let trashed = try? context.fetch(descriptor) else { return }

        var removedAny = false
        for item in trashed {
            if let deletedAt = item.deletedAt, deletedAt <= cutoff {
                context.delete(item)
                removedAny = true
            }
        }
        if removedAny {
            try? context.save()
        }
    }
}

@MainActor
enum FolioSeedService {
    private static let seededKey = "folio.hasSeededInitialSampleData.v1"

    static func seedIfNeeded(in context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: seededKey) else { return }

        let descriptor = FetchDescriptor<FolioCardEntity>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else {
            defaults.set(true, forKey: seededKey)
            return
        }

        for card in SampleData.cards {
            context.insert(FolioCardEntity(from: card))
        }
        try? context.save()
        defaults.set(true, forKey: seededKey)
    }
}
