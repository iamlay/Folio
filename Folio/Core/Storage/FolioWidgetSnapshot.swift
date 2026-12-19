import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

struct WidgetGiftCardBalance: Codable, Hashable, Identifiable {
    let currencyCode: String
    let symbol: String
    let formattedTotal: String
    let cardCount: Int

    var id: String { currencyCode }
}

struct WidgetGiftCardItem: Codable, Hashable, Identifiable {
    let id: UUID
    let brandName: String
    let regionLabel: String
    let formattedRemaining: String
    let maskedCode: String
    let themeRawValue: String
}

struct WidgetTrainTicketItem: Codable, Hashable, Identifiable {
    let id: UUID
    let trainNumber: String
    let departureStation: String
    let arrivalStation: String
    let departureTime: Date
    let seatSummary: String
    let seatClass: String
    let formattedPrice: String
    let orderNumber: String
    let hasPostmark: Bool
    let isSunsetTheme: Bool
    let isUpcoming: Bool
}

struct FolioWidgetSnapshot: Codable {
    let updatedAt: Date
    let activeGiftCardCount: Int
    let giftCardBalances: [WidgetGiftCardBalance]
    let featuredGiftCards: [WidgetGiftCardItem]
    let featuredTickets: [WidgetTrainTicketItem]
    let totalTicketCount: Int
    let postmarkCount: Int

    static var placeholder: FolioWidgetSnapshot {
        let upcomingDate = Calendar.current.date(byAdding: .hour, value: 26, to: Date()) ?? Date()
        return FolioWidgetSnapshot(
            updatedAt: Date(),
            activeGiftCardCount: 2,
            giftCardBalances: [
                WidgetGiftCardBalance(currencyCode: "CNY", symbol: "¥", formattedTotal: "¥500", cardCount: 1),
                WidgetGiftCardBalance(currencyCode: "USD", symbol: "$", formattedTotal: "$50", cardCount: 1)
            ],
            featuredGiftCards: [
                WidgetGiftCardItem(
                    id: UUID(),
                    brandName: "Apple 礼品卡",
                    regionLabel: "中国大陆",
                    formattedRemaining: "¥500",
                    maskedCode: "•••• 8F2A",
                    themeRawValue: "auroraMist"
                ),
                WidgetGiftCardItem(
                    id: UUID(),
                    brandName: "Apple Gift Card",
                    regionLabel: "United States",
                    formattedRemaining: "$50",
                    maskedCode: "•••• K93M",
                    themeRawValue: "graphiteGlass"
                )
            ],
            featuredTickets: [
                WidgetTrainTicketItem(
                    id: UUID(),
                    trainNumber: "G12",
                    departureStation: "上海虹桥",
                    arrivalStation: "北京南",
                    departureTime: upcomingDate,
                    seatSummary: "05车 06F号",
                    seatClass: "二等座",
                    formattedPrice: "¥662",
                    orderNumber: "E618798262",
                    hasPostmark: true,
                    isSunsetTheme: false,
                    isUpcoming: true
                )
            ],
            totalTicketCount: 6,
            postmarkCount: 4
        )
    }
}

enum FolioWidgetStore {
    static let appGroupID = "group.com.iamlay.folio"
    private static let fileName = "widget_snapshot.json"

    static var giftCardDeepLink: URL {
        URL(string: "folio://deck?category=giftCard")!
    }

    static var trainTicketDeepLink: URL {
        URL(string: "folio://deck?category=trainTicket")!
    }

    private static func snapshotFileURL() -> URL? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            return nil
        }
        return container.appendingPathComponent(fileName)
    }

    static func save(_ snapshot: FolioWidgetSnapshot) {
        guard let url = snapshotFileURL() else { return }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: url, options: .atomic)
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        } catch {
            // Silently ignore if App Group is unavailable in preview/simulator without entitlements
        }
    }

    static func load() -> FolioWidgetSnapshot? {
        guard let url = snapshotFileURL(),
              FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FolioWidgetSnapshot.self, from: data)
    }
}
