import Foundation

enum SampleData {
    static let cards: [FolioCard] = [
        FolioCard(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            category: .giftCard,
            title: "Apple Gift Card",
            subtitle: "国区 · App Store & iCloud+",
            status: .active,
            theme: .auroraMist,
            issuedDate: Date().addingTimeInterval(-86400 * 6),
            redeemedDate: nil,
            isFavorite: true,
            notes: "双十一活动购入，用于续费 iCloud+ 与购买独立 App。",
            payload: .giftCard(
                GiftCardPayload(
                    brandName: "Apple",
                    amount: 500,
                    remainingAmount: 500,
                    currencyCode: "CNY",
                    regionLabel: "中国大陆",
                    redeemCode: "X4K9-PL2M-7Q8R-DEMO",
                    purchaseChannel: "天猫官方旗舰店",
                    purchaseDate: Date().addingTimeInterval(-86400 * 6)
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            category: .trainTicket,
            title: "上海虹桥 → 北京南",
            subtitle: "G12 · 复兴号智能动车组",
            status: .active,
            theme: .railwayBlue,
            issuedDate: Date().addingTimeInterval(86400 * 2),
            redeemedDate: nil,
            isFavorite: true,
            notes: "周末出差，靠窗席位。",
            payload: .trainTicket(
                TrainTicketPayload(
                    passengerName: "林远航",
                    trainNumber: "G12",
                    departureStation: "上海虹桥",
                    departureCode: "SHA",
                    arrivalStation: "北京南",
                    arrivalCode: "BJP",
                    departureTime: Date().addingTimeInterval(86400 * 2 + 3600 * 3),
                    arrivalTime: Date().addingTimeInterval(86400 * 2 + 3600 * 7.5),
                    carriage: "05车",
                    seatNumber: "08F号",
                    seatClass: "一等座",
                    gate: "12A",
                    price: 1060,
                    orderNumber: "E829401293",
                    hasPostmark: false
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            category: .giftCard,
            title: "Apple Gift Card",
            subtitle: "美区 · 备用余额",
            status: .active,
            theme: .solarRose,
            issuedDate: Date().addingTimeInterval(-86400 * 18),
            redeemedDate: nil,
            isFavorite: false,
            notes: "购买 Mac 工具软件预留。",
            payload: .giftCard(
                GiftCardPayload(
                    brandName: "Apple",
                    amount: 50,
                    remainingAmount: 22.5,
                    currencyCode: "USD",
                    regionLabel: "United States",
                    redeemCode: "M9B3-TY7W-4C1N-DEMO",
                    purchaseChannel: "Apple Online Store",
                    purchaseDate: Date().addingTimeInterval(-86400 * 18)
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            category: .trainTicket,
            title: "杭州东 → 南京南",
            subtitle: "G7564 · 春日短途纪念",
            status: .used,
            theme: .railwaySunset,
            issuedDate: Date().addingTimeInterval(-86400 * 34),
            redeemedDate: Date().addingTimeInterval(-86400 * 34),
            isFavorite: false,
            notes: "和朋友去梧桐大道散步。",
            payload: .trainTicket(
                TrainTicketPayload(
                    passengerName: "林远航",
                    trainNumber: "G7564",
                    departureStation: "杭州东",
                    departureCode: "HGH",
                    arrivalStation: "南京南",
                    arrivalCode: "NKG",
                    departureTime: Date().addingTimeInterval(-86400 * 34),
                    arrivalTime: Date().addingTimeInterval(-86400 * 34 + 3600 * 1.4),
                    carriage: "03车",
                    seatNumber: "06A号",
                    seatClass: "二等座",
                    gate: "8B",
                    price: 117.5,
                    orderNumber: "E710293844",
                    hasPostmark: true
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            category: .giftCard,
            title: "Apple Gift Card",
            subtitle: "日区 · 已核销存档",
            status: .used,
            theme: .midnightTitanium,
            issuedDate: Date().addingTimeInterval(-86400 * 75),
            redeemedDate: Date().addingTimeInterval(-86400 * 60),
            isFavorite: false,
            notes: "已兑换至日区账户。",
            payload: .giftCard(
                GiftCardPayload(
                    brandName: "Apple",
                    amount: 3000,
                    remainingAmount: 0,
                    currencyCode: "JPY",
                    regionLabel: "Japan",
                    redeemCode: "J2P8-KZ5D-9H3V-DEMO",
                    purchaseChannel: "Convenience Store",
                    purchaseDate: Date().addingTimeInterval(-86400 * 75)
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            category: .movieTicket,
            title: "沙丘2",
            subtitle: "北京万达影城 · CBD店 · IMAX 2D",
            status: .active,
            theme: .cinemaThermal,
            issuedDate: Date().addingTimeInterval(3600 * 8),
            redeemedDate: nil,
            isFavorite: true,
            notes: "激光 IMAX 画幅与汉斯季默配乐震撼人心。",
            payload: .movieTicket(
                MovieTicketPayload(
                    movieTitle: "沙丘2",
                    originalTitle: "DUNE: PART TWO",
                    cinemaName: "北京万达影城 · CBD店",
                    hallName: "3号激光IMAX厅",
                    seatLabel: "07排 12座",
                    showtime: Date().addingTimeInterval(3600 * 8),
                    formatLabel: "IMAX 2D · 英语原版",
                    price: 68,
                    currencyCode: "CNY",
                    channel: "淘票票",
                    ticketCode: "8492 3019 5521",
                    hasWatchedStamp: false,
                    isStubTorn: false,
                    rating: 5
                )
            )
        ),
        FolioCard(
            id: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
            category: .movieTicket,
            title: "千与千寻",
            subtitle: "中国电影资料馆 · 艺术影院 · 修复版",
            status: .used,
            theme: .cinemaBoxOfficePink,
            issuedDate: Date().addingTimeInterval(-86400 * 21),
            redeemedDate: Date().addingTimeInterval(-86400 * 21),
            isFavorite: true,
            notes: "周末下午的经典重映，走出影院正好遇见北京秋日日落。",
            payload: .movieTicket(
                MovieTicketPayload(
                    movieTitle: "千与千寻",
                    originalTitle: "SPIRITED AWAY",
                    cinemaName: "中国电影资料馆 · 艺术影院",
                    hallName: "1号学术报告厅",
                    seatLabel: "05排 16座",
                    showtime: Date().addingTimeInterval(-86400 * 21),
                    formatLabel: "2D 修复版 · 日语",
                    price: 50,
                    currencyCode: "CNY",
                    channel: "淘票票",
                    ticketCode: "1049 2201 7741",
                    hasWatchedStamp: true,
                    isStubTorn: true,
                    rating: 5
                )
            )
        )
    ]
}
