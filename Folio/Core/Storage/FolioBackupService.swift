import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct FolioBackupArchive: Codable {
    var schemaVersion: Int
    var appVersion: String
    var exportedAt: Date
    var cards: [FolioCard]
}

struct FolioBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(cards: [FolioCard]) {
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let archive = FolioBackupArchive(
            schemaVersion: 1,
            appVersion: appVersion,
            exportedAt: Date(),
            cards: cards
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.data = (try? encoder.encode(archive)) ?? Data()
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum FolioBackupError: LocalizedError {
    case unreadableFile
    case invalidFormat

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "无法读取所选备份文件，请检查文件权限后重试。"
        case .invalidFormat:
            return "备份文件格式无效，请选择由 Foliot 导出的 JSON 备份文件。"
        }
    }
}

struct FolioRestoreReport {
    let insertedCount: Int
    let updatedCount: Int
    let totalInArchive: Int

    var summaryText: String {
        if insertedCount == 0 && updatedCount == 0 {
            return "备份中的 \(totalInArchive) 张卡片均已在本地存在。"
        }
        return "恢复完成：新增 \(insertedCount) 张，更新 \(updatedCount) 张卡片。"
    }
}

@MainActor
enum FolioBackupService {
    private static let filenameDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func defaultBackupFilename() -> String {
        "Foliot-Backup-\(filenameDateFormatter.string(from: Date()))"
    }

    /// Parses a Folio JSON backup file and merges cards into SwiftData without creating duplicates.
    static func restore(from fileURL: URL, into context: ModelContext) throws -> FolioRestoreReport {
        let didAccess = fileURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        guard let data = try? Data(contentsOf: fileURL) else {
            throw FolioBackupError.unreadableFile
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let cards: [FolioCard]
        if let archive = try? decoder.decode(FolioBackupArchive.self, from: data) {
            cards = archive.cards
        } else if let plainCards = try? decoder.decode([FolioCard].self, from: data) {
            cards = plainCards
        } else {
            throw FolioBackupError.invalidFormat
        }

        let existingEntities = (try? context.fetch(FetchDescriptor<FolioCardEntity>())) ?? []
        var existingByID: [UUID: FolioCardEntity] = [:]
        for entity in existingEntities {
            existingByID[entity.id] = entity
        }

        var inserted = 0
        var updated = 0

        for card in cards {
            if let existing = existingByID[card.id] {
                existing.apply(from: card)
                updated += 1
            } else {
                let newEntity = FolioCardEntity(from: card)
                context.insert(newEntity)
                existingByID[card.id] = newEntity
                inserted += 1
            }
        }

        try? context.save()
        return FolioRestoreReport(insertedCount: inserted, updatedCount: updated, totalInArchive: cards.count)
    }
}
