import Foundation
import SwiftUI

struct TrainTripRecord: Identifiable {
    let id: UUID
    let card: FolioCard
    let payload: TrainTicketPayload

    var year: Int {
        Calendar.current.component(.year, from: payload.departureTime)
    }

    var yearMonthKey: String {
        FootprintDateFormatters.yearMonth(from: payload.departureTime)
    }

    var departureCity: String {
        RailwayCityNormalizer.cityName(from: payload.departureStation)
    }

    var arrivalCity: String {
        RailwayCityNormalizer.cityName(from: payload.arrivalStation)
    }

    var trainTypeLabel: String {
        guard let prefix = payload.trainNumber.uppercased().first else { return L10n.tr("其他") }
        switch prefix {
        case "G": return L10n.tr("高铁")
        case "D", "C": return L10n.tr("动车/城际")
        case "Z": return L10n.tr("直达")
        case "T": return L10n.tr("特快")
        case "K": return L10n.tr("快速")
        default: return L10n.tr("普速/其他")
        }
    }
}

struct PostmarkStampItem: Identifiable {
    let id: String
    let station: String
    let city: String
    let latestDateText: String
    let visitCount: Int
    let latestTrip: TrainTripRecord
    let inkStyle: PostmarkInkStyle
    let tiltDegrees: Double
}

enum PostmarkInkStyle: CaseIterable {
    case vermilion
    case prussianBlue
    case pineInk
    case ochreGold

    var color: Color {
        switch self {
        case .vermilion:
            return Color(red: 0.78, green: 0.25, blue: 0.26)
        case .prussianBlue:
            return Color(red: 0.20, green: 0.44, blue: 0.68)
        case .pineInk:
            return Color(red: 0.22, green: 0.52, blue: 0.44)
        case .ochreGold:
            return Color(red: 0.76, green: 0.54, blue: 0.22)
        }
    }

    static func deterministic(for text: String) -> PostmarkInkStyle {
        let hash = text.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        let all = PostmarkInkStyle.allCases
        return all[abs(hash) % all.count]
    }
}

struct CityVisitSummary: Identifiable {
    let id: String
    let city: String
    let visitCount: Int
    let stations: [String]
}

struct TrainTypeSummary: Identifiable {
    let id: String
    let label: String
    let count: Int
    let ratio: Double
}

struct MonthlyTripGroup: Identifiable {
    let id: String
    let title: String
    let trips: [TrainTripRecord]
}

struct RailwayFootprintStats {
    let selectedYear: Int?
    let availableYears: [Int]
    let trips: [TrainTripRecord]
    let postmarks: [PostmarkStampItem]
    let unstampedTrips: [TrainTripRecord]
    let citySummaries: [CityVisitSummary]
    let stationCount: Int
    let totalSpend: Decimal
    let trainTypeSummaries: [TrainTypeSummary]
    let monthlyGroups: [MonthlyTripGroup]

    var tripCount: Int { trips.count }
    var cityCount: Int { citySummaries.count }
    var postmarkCount: Int { postmarks.count }

    var formattedTotalSpend: String {
        let number = NSDecimalNumber(decimal: totalSpend).doubleValue
        if number == floor(number) {
            return String(format: "¥%.0f", number)
        }
        return String(format: "¥%.1f", number)
    }

    var scopeTitle: String {
        if let selectedYear {
            return L10n.fmt("%lld 年度铁路足迹", selectedYear)
        }
        return L10n.tr("全部铁路足迹")
    }

    static func build(from cards: [FolioCard], selectedYear: Int?) -> RailwayFootprintStats {
        let allTrips: [TrainTripRecord] = cards.compactMap { card in
            guard case .trainTicket(let payload) = card.payload else { return nil }
            return TrainTripRecord(id: card.id, card: card, payload: payload)
        }
        .sorted { $0.payload.departureTime > $1.payload.departureTime }

        let years = Array(Set(allTrips.map(\.year))).sorted(by: >)
        let filteredTrips: [TrainTripRecord]
        if let selectedYear {
            filteredTrips = allTrips.filter { $0.year == selectedYear }
        } else {
            filteredTrips = allTrips
        }

        // Stations & Cities
        var stationSet = Set<String>()
        var cityCounts: [String: Int] = [:]
        var cityStations: [String: Set<String>] = [:]

        for trip in filteredTrips {
            let depStation = trip.payload.departureStation.trimmingCharacters(in: .whitespacesAndNewlines)
            let arrStation = trip.payload.arrivalStation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !depStation.isEmpty {
                stationSet.insert(depStation)
                let depCity = trip.departureCity
                cityCounts[depCity, default: 0] += 1
                cityStations[depCity, default: []].insert(depStation)
            }
            if !arrStation.isEmpty {
                stationSet.insert(arrStation)
                let arrCity = trip.arrivalCity
                cityCounts[arrCity, default: 0] += 1
                cityStations[arrCity, default: []].insert(arrStation)
            }
        }

        let citySummaries = cityCounts.map { city, count in
            CityVisitSummary(
                id: city,
                city: city,
                visitCount: count,
                stations: Array(cityStations[city] ?? []).sorted()
            )
        }
        .sorted { lhs, rhs in
            if lhs.visitCount != rhs.visitCount { return lhs.visitCount > rhs.visitCount }
            return lhs.city < rhs.city
        }

        // Postmarks (aggregated by arrival station for stamped tickets)
        var stampedByStation: [String: [TrainTripRecord]] = [:]
        var unstamped: [TrainTripRecord] = []

        for trip in filteredTrips {
            if trip.payload.hasPostmark {
                let key = trip.payload.arrivalStation.trimmingCharacters(in: .whitespacesAndNewlines)
                let safeKey = key.isEmpty ? "纪念站" : key
                stampedByStation[safeKey, default: []].append(trip)
            } else {
                unstamped.append(trip)
            }
        }

        let postmarks: [PostmarkStampItem] = stampedByStation.compactMap { station, records in
            guard let latest = records.sorted(by: { $0.payload.departureTime > $1.payload.departureTime }).first else {
                return nil
            }
            let hash = station.unicodeScalars.reduce(0) { ($0 &* 17) &+ Int($1.value) }
            let tilt = Double((hash % 15) - 7) // -7° ... +7°
            return PostmarkStampItem(
                id: station,
                station: station,
                city: RailwayCityNormalizer.cityName(from: station),
                latestDateText: latest.payload.formattedPostmarkDate,
                visitCount: records.count,
                latestTrip: latest,
                inkStyle: PostmarkInkStyle.deterministic(for: station),
                tiltDegrees: tilt
            )
        }
        .sorted { $0.latestTrip.payload.departureTime > $1.latestTrip.payload.departureTime }

        // Total spend
        let totalSpend = filteredTrips.reduce(Decimal(0)) { $0 + $1.payload.price }

        // Train type breakdown
        var typeCounts: [String: Int] = [:]
        for trip in filteredTrips {
            typeCounts[trip.trainTypeLabel, default: 0] += 1
        }
        let totalCount = max(1, filteredTrips.count)
        let trainTypeSummaries = typeCounts.map { label, count in
            TrainTypeSummary(
                id: label,
                label: label,
                count: count,
                ratio: Double(count) / Double(totalCount)
            )
        }
        .sorted { $0.count > $1.count }

        // Monthly groups
        var grouped: [String: [TrainTripRecord]] = [:]
        var monthOrder: [String] = []
        for trip in filteredTrips {
            let key = trip.yearMonthKey
            if grouped[key] == nil {
                monthOrder.append(key)
            }
            grouped[key, default: []].append(trip)
        }
        let monthlyGroups = monthOrder.map { key in
            MonthlyTripGroup(id: key, title: key, trips: grouped[key] ?? [])
        }

        return RailwayFootprintStats(
            selectedYear: selectedYear,
            availableYears: years,
            trips: filteredTrips,
            postmarks: postmarks,
            unstampedTrips: unstamped,
            citySummaries: citySummaries,
            stationCount: stationSet.count,
            totalSpend: totalSpend,
            trainTypeSummaries: trainTypeSummaries,
            monthlyGroups: monthlyGroups
        )
    }
}

enum RailwayCityNormalizer {
    private static let compoundSuffixes = [
        "虹桥", "丰台", "朝阳", "大兴", "清河", "松江南", "浦东", "白云", "天河",
        "龙华", "光明城", "坪山", "滨海", "新塘", "机场", "高铁"
    ]
    private static let directionalSuffixes = ["东", "西", "南", "北", "中"]

    static func cityName(from rawStation: String) -> String {
        var name = rawStation.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.hasSuffix("站") && name.count > 2 {
            name.removeLast()
        }
        for suffix in compoundSuffixes {
            if name.hasSuffix(suffix) && name.count > suffix.count + 1 {
                name = String(name.dropLast(suffix.count))
                return name
            }
        }
        for dir in directionalSuffixes {
            if name.hasSuffix(dir) && name.count > 2 {
                let candidate = String(name.dropLast(dir.count))
                // Preserve cities whose real name ends with direction (e.g. 济南/淮南/北京 -> 2 chars handled by count > 2)
                if candidate.count >= 2 {
                    return candidate
                }
            }
        }
        return name
    }
}

private enum FootprintDateFormatters {
    private static let lock = NSLock()
    private static let yearMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy年 M月"
        return f
    }()

    static func yearMonth(from date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return yearMonthFormatter.string(from: date)
    }
}
