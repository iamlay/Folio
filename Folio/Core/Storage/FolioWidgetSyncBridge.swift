import Foundation

enum FolioWidgetSyncBridge {
    static func sync(cards: [FolioCard]) {
        let now = Date()

        // 1. Gift Card Balances (active only, ordered by GiftCardCurrencyOption.all)
        var totalsByCurrency: [String: Decimal] = [:]
        var countsByCurrency: [String: Int] = [:]
        var activeGiftCards: [WidgetGiftCardItem] = []

        for card in cards where card.status == .active {
            guard case .giftCard(let p) = card.payload else { continue }
            let code = p.currencyCode.uppercased()
            totalsByCurrency[code, default: 0] += p.remainingAmount
            countsByCurrency[code, default: 0] += 1

            let suffix = String(p.redeemCode.suffix(4))
            activeGiftCards.append(
                WidgetGiftCardItem(
                    id: card.id,
                    brandName: p.brandName,
                    regionLabel: p.regionLabel,
                    formattedRemaining: p.formattedRemaining,
                    maskedCode: suffix.isEmpty ? "••••" : "•••• \(suffix)",
                    themeRawValue: card.theme.rawValue
                )
            )
        }

        let orderedCodes = GiftCardCurrencyOption.all.map(\.code)
        let sortedCurrencyKeys = totalsByCurrency.keys.sorted { a, b in
            let ia = orderedCodes.firstIndex(of: a) ?? Int.max
            let ib = orderedCodes.firstIndex(of: b) ?? Int.max
            return ia < ib
        }

        let balanceSnapshots: [WidgetGiftCardBalance] = sortedCurrencyKeys.map { code in
            let symbol = GiftCardCurrencyOption.symbol(for: code)
            let total = totalsByCurrency[code] ?? 0
            let formatted = "\(symbol)\(NSDecimalNumber(decimal: total).stringValue)"
            return WidgetGiftCardBalance(
                currencyCode: code,
                symbol: symbol,
                formattedTotal: formatted,
                cardCount: countsByCurrency[code] ?? 0
            )
        }

        // 2. Train Tickets (upcoming soonest first, then latest collected)
        var upcomingTickets: [WidgetTrainTicketItem] = []
        var pastTickets: [WidgetTrainTicketItem] = []
        var postmarkCount = 0

        for card in cards {
            guard case .trainTicket(let p) = card.payload else { continue }
            if p.hasPostmark { postmarkCount += 1 }
            let isUpcoming = p.departureTime > now && card.status == .active
            let item = WidgetTrainTicketItem(
                id: card.id,
                trainNumber: p.trainNumber,
                departureStation: p.departureStation,
                arrivalStation: p.arrivalStation,
                departureTime: p.departureTime,
                seatSummary: "\(p.carriage)\(p.seatNumber)",
                seatClass: p.seatClass,
                formattedPrice: p.formattedPrice,
                orderNumber: p.orderNumber,
                hasPostmark: p.hasPostmark,
                isSunsetTheme: card.theme == .railwaySunset,
                isUpcoming: isUpcoming
            )
            if isUpcoming {
                upcomingTickets.append(item)
            } else {
                pastTickets.append(item)
            }
        }

        upcomingTickets.sort { $0.departureTime < $1.departureTime }
        pastTickets.sort { $0.departureTime > $1.departureTime }
        let featuredTickets = Array((upcomingTickets + pastTickets).prefix(5))

        let snapshot = FolioWidgetSnapshot(
            updatedAt: now,
            activeGiftCardCount: activeGiftCards.count,
            giftCardBalances: balanceSnapshots,
            featuredGiftCards: Array(activeGiftCards.prefix(3)),
            featuredTickets: featuredTickets,
            totalTicketCount: upcomingTickets.count + pastTickets.count,
            postmarkCount: postmarkCount
        )

        FolioWidgetStore.save(snapshot)
    }
}
