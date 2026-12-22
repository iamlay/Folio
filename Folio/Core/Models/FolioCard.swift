import Foundation
import SwiftUI

enum CardCategory: String, CaseIterable, Identifiable, Codable {
    case giftCard
    case trainTicket

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .giftCard: return L10n.tr("礼品卡")
        case .trainTicket: return L10n.tr("火车票")
        }
    }

    var systemImage: String {
        switch self {
        case .giftCard: return "giftcard.fill"
        case .trainTicket: return "tram.fill"
        }
    }
}

enum CardStatus: String, CaseIterable, Identifiable, Codable {
    case active
    case used
    case expired
    case archived

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .active: return L10n.tr("待使用")
        case .used: return L10n.tr("已使用")
        case .expired: return L10n.tr("已过期")
        case .archived: return L10n.tr("已归档")
        }
    }

    var stampText: String {
        switch self {
        case .active: return "ACTIVE"
        case .used: return "REDEEMED"
        case .expired: return "EXPIRED"
        case .archived: return "ARCHIVED"
        }
    }
}

enum CardTheme: String, CaseIterable, Codable {
    case graphiteGlass
    case auroraMist
    case solarRose
    case midnightTitanium
    case bordeauxVelvet
    case titianLeather
    case capriRailway
    case ebonySage
    case railwayBlue
    case railwaySunset

    var displayName: String {
        switch self {
        case .graphiteGlass: return L10n.tr("石墨暗影")
        case .auroraMist: return L10n.tr("极光雾蓝")
        case .solarRose: return L10n.tr("玫瑰暗金")
        case .midnightTitanium: return L10n.tr("午夜钛灰")
        case .bordeauxVelvet: return L10n.tr("波尔多丝绒")
        case .titianLeather: return L10n.tr("提香植鞣革")
        case .capriRailway: return L10n.tr("卡布里深蓝")
        case .ebonySage: return L10n.tr("黑橡艾青")
        case .railwayBlue: return L10n.tr("经典蓝票")
        case .railwaySunset: return L10n.tr("晚霞粉票")
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .graphiteGlass:
            return [
                Color(red: 0.16, green: 0.18, blue: 0.22),
                Color(red: 0.08, green: 0.09, blue: 0.12)
            ]
        case .auroraMist:
            return [
                Color(red: 0.18, green: 0.42, blue: 0.68),
                Color(red: 0.28, green: 0.20, blue: 0.56),
                Color(red: 0.09, green: 0.12, blue: 0.22)
            ]
        case .solarRose:
            return [
                Color(red: 0.78, green: 0.34, blue: 0.46),
                Color(red: 0.42, green: 0.20, blue: 0.44),
                Color(red: 0.16, green: 0.12, blue: 0.22)
            ]
        case .midnightTitanium:
            return [
                Color(red: 0.24, green: 0.26, blue: 0.30),
                Color(red: 0.12, green: 0.13, blue: 0.16),
                Color(red: 0.06, green: 0.07, blue: 0.09)
            ]
        case .bordeauxVelvet:
            return [
                Color(red: 0.420, green: 0.055, blue: 0.114),
                Color(red: 0.290, green: 0.004, blue: 0.039),
                Color(red: 0.141, green: 0.012, blue: 0.027)
            ]
        case .titianLeather:
            return [
                Color(red: 0.690, green: 0.357, blue: 0.141),
                Color(red: 0.486, green: 0.239, blue: 0.086),
                Color(red: 0.235, green: 0.114, blue: 0.043)
            ]
        case .capriRailway:
            return [
                Color(red: 0.051, green: 0.404, blue: 0.675),
                Color(red: 0.004, green: 0.337, blue: 0.592),
                Color(red: 0.027, green: 0.161, blue: 0.278)
            ]
        case .ebonySage:
            return [
                Color(red: 0.196, green: 0.286, blue: 0.341),
                Color(red: 0.125, green: 0.184, blue: 0.224),
                Color(red: 0.075, green: 0.110, blue: 0.133)
            ]
        case .railwayBlue:
            return [
                Color(red: 0.66, green: 0.82, blue: 0.94),
                Color(red: 0.78, green: 0.89, blue: 0.97),
                Color(red: 0.58, green: 0.76, blue: 0.90)
            ]
        case .railwaySunset:
            return [
                Color(red: 0.95, green: 0.80, blue: 0.76),
                Color(red: 0.96, green: 0.88, blue: 0.84),
                Color(red: 0.89, green: 0.72, blue: 0.68)
            ]
        }
    }

    /// Paired foreground ink color for Gift Card typography (harmonizes vintage palettes).
    var foregroundTint: Color {
        switch self {
        case .bordeauxVelvet:
            return Color(red: 0.988, green: 0.937, blue: 0.910)
        case .titianLeather:
            return Color(red: 0.949, green: 0.925, blue: 0.871)
        case .capriRailway:
            return Color(red: 0.965, green: 0.894, blue: 0.784)
        case .ebonySage:
            return Color(red: 0.855, green: 0.914, blue: 0.824)
        default:
            return .white
        }
    }

    var isLightSurface: Bool {
        switch self {
        case .railwayBlue, .railwaySunset:
            return true
        default:
            return false
        }
    }
}

struct GiftCardCurrencyOption: Identifiable, Hashable {
    let code: String
    let symbol: String
    let name: String
    let defaultRegion: String

    var id: String { code }
    var displayLabel: String { "\(code) (\(symbol)) · \(name)" }

    static let all: [GiftCardCurrencyOption] = [
        .init(code: "CNY", symbol: "¥", name: "人民币", defaultRegion: "中国大陆"),
        .init(code: "USD", symbol: "$", name: "美元", defaultRegion: "United States"),
        .init(code: "JPY", symbol: "¥", name: "日元", defaultRegion: "Japan"),
        .init(code: "HKD", symbol: "HK$", name: "港币", defaultRegion: "中国香港"),
        .init(code: "TWD", symbol: "NT$", name: "新台币", defaultRegion: "中国台湾"),
        .init(code: "GBP", symbol: "£", name: "英镑", defaultRegion: "United Kingdom"),
        .init(code: "EUR", symbol: "€", name: "欧元", defaultRegion: "Europe"),
        .init(code: "CAD", symbol: "CA$", name: "加元", defaultRegion: "Canada"),
        .init(code: "AUD", symbol: "A$", name: "澳元", defaultRegion: "Australia"),
        .init(code: "SGD", symbol: "S$", name: "新加坡元", defaultRegion: "Singapore"),
        .init(code: "KRW", symbol: "₩", name: "韩元", defaultRegion: "South Korea"),
        .init(code: "TRY", symbol: "₺", name: "土耳其里拉", defaultRegion: "Türkiye"),
        .init(code: "INR", symbol: "₹", name: "印度卢比", defaultRegion: "India"),
        .init(code: "MYR", symbol: "RM", name: "马来西亚林吉特", defaultRegion: "Malaysia"),
        .init(code: "THB", symbol: "฿", name: "泰铢", defaultRegion: "Thailand")
    ]

    static func symbol(for code: String) -> String {
        let upper = code.uppercased()
        if let match = all.first(where: { $0.code == upper }) {
            return match.symbol
        }
        return upper + " "
    }

    static func defaultCurrency(for region: String) -> String? {
        all.first(where: { $0.defaultRegion == region })?.code
    }
}

struct GiftCardPayload: Codable, Hashable {
    var brandName: String
    var amount: Decimal
    var remainingAmount: Decimal
    var currencyCode: String
    var regionLabel: String
    var redeemCode: String
    var purchaseChannel: String
    var purchaseDate: Date

    var formattedAmount: String {
        let symbol = GiftCardCurrencyOption.symbol(for: currencyCode)
        return "\(symbol)\(NSDecimalNumber(decimal: amount).stringValue)"
    }

    var formattedRemaining: String {
        let symbol = GiftCardCurrencyOption.symbol(for: currencyCode)
        return "\(symbol)\(NSDecimalNumber(decimal: remainingAmount).stringValue)"
    }

    var maskedCode: String {
        let suffix = redeemCode.suffix(4)
        return "•••• •••• •••• \(suffix)"
    }
}

struct TrainTicketPayload: Codable, Hashable {
    var passengerName: String
    var trainNumber: String
    var departureStation: String
    var departureCode: String
    var arrivalStation: String
    var arrivalCode: String
    var departureTime: Date
    var arrivalTime: Date
    var carriage: String
    var seatNumber: String
    var seatClass: String
    var gate: String
    var price: Decimal
    var orderNumber: String
    var hasPostmark: Bool = false

    var formattedPrice: String {
        "¥\(NSDecimalNumber(decimal: price).stringValue)"
    }

    var maskedPassenger: String {
        guard let first = passengerName.first else { return "" }
        return "\(first)**"
    }

    var formattedDate: String {
        TrainTicketFormatters.date(from: departureTime)
    }

    var formattedTime: String {
        TrainTicketFormatters.time(from: departureTime)
    }

    var formattedPostmarkDate: String {
        TrainTicketFormatters.postmarkDate(from: departureTime)
    }

    var formattedTicketDateTime: String {
        TrainTicketFormatters.ticketDateTime(from: departureTime)
    }
}

private enum TrainTicketFormatters {
    private static let lock = NSLock()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年MM月dd日"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let postmarkDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    private static let ticketDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年 MM月dd日 HH:mm"
        return formatter
    }()

    static func date(from value: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return dateFormatter.string(from: value)
    }

    static func time(from value: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return timeFormatter.string(from: value)
    }

    static func postmarkDate(from value: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return postmarkDateFormatter.string(from: value)
    }

    static func ticketDateTime(from value: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return "\(ticketDateTimeFormatter.string(from: value))开"
    }
}

enum StationPinyinCache {
    private static let lock = NSLock()
    private static var cache: [String: String] = [:]

    static func camelPinyin(for chinese: String) -> String {
        guard !chinese.isEmpty else { return "" }

        lock.lock()
        if let hit = cache[chinese] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let mutable = NSMutableString(string: chinese) as CFMutableString
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let parts = (mutable as String)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        let result = parts.map { part in
            guard let first = part.first else { return part }
            return first.uppercased() + part.dropFirst().lowercased()
        }.joined()

        lock.lock()
        if cache.count > 256 {
            cache.removeAll(keepingCapacity: true)
        }
        cache[chinese] = result
        lock.unlock()

        return result
    }
}

enum CardPayload: Codable, Hashable {
    case giftCard(GiftCardPayload)
    case trainTicket(TrainTicketPayload)
}

struct FolioCard: Identifiable, Codable, Hashable {
    let id: UUID
    var category: CardCategory
    var title: String
    var subtitle: String
    var status: CardStatus
    var theme: CardTheme
    var issuedDate: Date
    var redeemedDate: Date?
    var isFavorite: Bool
    var notes: String
    var payload: CardPayload
    var deletedAt: Date? = nil

    var isSensitive: Bool {
        category == .giftCard
    }

    var daysUntilPermanentDeletion: Int {
        guard let deletedAt else { return 30 }
        let elapsed = Calendar.current.dateComponents([.day], from: deletedAt, to: Date()).day ?? 0
        return max(0, 30 - elapsed)
    }
}
