import SwiftUI
import WidgetKit

// MARK: - Timeline Entry & Provider

struct FolioWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: FolioWidgetSnapshot
    let isPlaceholder: Bool
}

struct FolioTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> FolioWidgetEntry {
        FolioWidgetEntry(date: Date(), snapshot: .placeholder, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (FolioWidgetEntry) -> Void) {
        let loaded = FolioWidgetStore.load() ?? .placeholder
        completion(FolioWidgetEntry(date: Date(), snapshot: loaded, isPlaceholder: context.isPreview && FolioWidgetStore.load() == nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FolioWidgetEntry>) -> Void) {
        let now = Date()
        let snapshot = FolioWidgetStore.load() ?? FolioWidgetSnapshot(
            updatedAt: now,
            activeGiftCardCount: 0,
            giftCardBalances: [],
            featuredGiftCards: [],
            featuredTickets: [],
            totalTicketCount: 0,
            postmarkCount: 0
        )

        var entries: [FolioWidgetEntry] = [
            FolioWidgetEntry(date: now, snapshot: snapshot, isPlaceholder: false)
        ]

        // Refresh periodically (and near upcoming departure time if any)
        let defaultRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        if let nextUpcoming = snapshot.featuredTickets.first(where: { $0.departureTime > now }),
           nextUpcoming.departureTime < defaultRefresh {
            entries.append(FolioWidgetEntry(date: nextUpcoming.departureTime, snapshot: snapshot, isPlaceholder: false))
        }

        completion(Timeline(entries: entries, policy: .after(defaultRefresh)))
    }
}

// MARK: - Widget 1: Gift Card Balance

struct FolioGiftCardWidget: Widget {
    let kind: String = "FolioGiftCardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FolioTimelineProvider()) { entry in
            GiftCardWidgetView(entry: entry)
        }
        .configurationDisplayName("礼品卡待用余额")
        .description("按币种一览待兑换 Apple 礼品卡余额与卡片数量。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct GiftCardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FolioWidgetEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .accessoryRectangular:
                lockScreenView
            default:
                smallView
            }
        }
        .widgetURL(FolioWidgetStore.giftCardDeepLink)
        .containerBackground(for: .widget) {
            if family == .accessoryRectangular {
                Color.clear
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.14, blue: 0.22),
                        Color(red: 0.05, green: 0.06, blue: 0.09)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallView: some View {
        let primary = entry.snapshot.giftCardBalances.first
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: "giftcard.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.48, green: 0.78, blue: 1.0))
                Spacer()
                Text("FOLIOT")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
            }

            Spacer(minLength: 6)

            if let primary {
                Text("待用余额")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))

                Text(primary.formattedTotal)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.top, 1)

                if entry.snapshot.giftCardBalances.count > 1 {
                    let second = entry.snapshot.giftCardBalances[1]
                    Text("+ \(second.formattedTotal)\(entry.snapshot.giftCardBalances.count > 2 ? " 等" : "")")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.62, green: 0.86, blue: 1.0))
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                HStack(spacing: 4) {
                    Circle()
                        .fill(Color(red: 0.48, green: 0.88, blue: 0.72))
                        .frame(width: 6, height: 6)
                    Text("\(entry.snapshot.activeGiftCardCount) 张待兑换")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.74))
                }
            } else {
                Text("暂无待用卡")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("打开 Foliot 添加礼品卡")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.top, 2)
                Spacer(minLength: 0)
            }
        }
        .padding(2)
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            // Left: Summary
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "giftcard.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.48, green: 0.78, blue: 1.0))
                    Text("礼品卡余额")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }

                if let primary = entry.snapshot.giftCardBalances.first {
                    Text(primary.formattedTotal)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    if entry.snapshot.giftCardBalances.count > 1 {
                        HStack(spacing: 6) {
                            ForEach(entry.snapshot.giftCardBalances.dropFirst().prefix(2)) { extra in
                                Text(extra.formattedTotal)
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color(red: 0.62, green: 0.86, blue: 1.0))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.white.opacity(0.1), in: Capsule())
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    Text("\(entry.snapshot.activeGiftCardCount) 张待用 · \(entry.snapshot.giftCardBalances.count) 种币种")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.56))
                } else {
                    Text("¥0")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer(minLength: 4)
                    Text("暂无待兑换礼品卡")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right: Mini Card List
            VStack(spacing: 7) {
                let cards = entry.snapshot.featuredGiftCards.prefix(2)
                if cards.isEmpty {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.white.opacity(0.06))
                        .overlay {
                            Text("添加卡片后展示")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                } else {
                    ForEach(cards) { card in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(card.regionLabel)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.86))
                                    .lineLimit(1)
                                Text(card.maskedCode)
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.52))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(card.formattedRemaining)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                        )
                    }
                }
            }
            .frame(width: 146)
        }
        .padding(2)
    }

    private var lockScreenView: some View {
        let primary = entry.snapshot.giftCardBalances.first
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "giftcard.fill")
                    .font(.system(size: 11))
                Text("Foliot 礼品卡")
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(primary?.formattedTotal ?? "¥0")
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Text("\(entry.snapshot.activeGiftCardCount) 张待兑换")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Widget 2: Classic Train Ticket Showcase & Countdown

struct FolioTrainTicketWidget: Widget {
    let kind: String = "FolioTrainTicketWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FolioTimelineProvider()) { entry in
            TrainTicketWidgetView(entry: entry)
        }
        .configurationDisplayName("经典火车票摆件")
        .description("在桌面与待机模式陈列你的蓝色纪念车票，并提醒即将出发的车次。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct TrainTicketWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FolioWidgetEntry

    private var ticket: WidgetTrainTicketItem? {
        entry.snapshot.featuredTickets.first
    }

    private var inkColor: Color {
        (ticket?.isSunsetTheme ?? false)
            ? Color(red: 0.22, green: 0.16, blue: 0.16)
            : Color(red: 0.13, green: 0.16, blue: 0.20)
    }

    private var serialRed: Color {
        Color(red: 0.72, green: 0.24, blue: 0.28).opacity(0.9)
    }

    private var paperGradient: [Color] {
        if ticket?.isSunsetTheme == true {
            return [
                Color(red: 0.95, green: 0.80, blue: 0.76),
                Color(red: 0.96, green: 0.88, blue: 0.84),
                Color(red: 0.89, green: 0.72, blue: 0.68)
            ]
        }
        return [
            Color(red: 0.66, green: 0.82, blue: 0.94),
            Color(red: 0.78, green: 0.89, blue: 0.97),
            Color(red: 0.58, green: 0.76, blue: 0.90)
        ]
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallTicketView
            case .systemMedium:
                mediumTicketView
            case .accessoryRectangular:
                lockScreenTicketView
            default:
                mediumTicketView
            }
        }
        .widgetURL(FolioWidgetStore.trainTicketDeepLink)
        .containerBackground(for: .widget) {
            if family == .accessoryRectangular {
                Color.clear
            } else if ticket != nil {
                LinearGradient(
                    colors: paperGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.10, green: 0.16, blue: 0.24),
                        Color(red: 0.05, green: 0.07, blue: 0.11)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallTicketView: some View {
        Group {
            if let ticket {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(shortSerial(for: ticket))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(serialRed)
                        Spacer()
                        if ticket.departureTime > entry.date {
                            Text("待出发")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(inkColor.opacity(0.82), in: Capsule())
                        } else if ticket.hasPostmark {
                            Image(systemName: "seal.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(serialRed)
                        }
                    }

                    Spacer(minLength: 2)

                    Text("\(ticket.trainNumber)次")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(inkColor.opacity(0.8))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(ticket.departureStation)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(inkColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(inkColor.opacity(0.65))
                            Text(ticket.arrivalStation)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(inkColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }

                    Spacer(minLength: 4)

                    if ticket.departureTime > entry.date {
                        Text(ticket.departureTime, style: .relative)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(serialRed)
                            .lineLimit(1)
                    } else {
                        Text(formattedShortDate(ticket.departureTime))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(inkColor.opacity(0.78))
                    }

                    Text("\(ticket.seatSummary) · \(ticket.seatClass)")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(inkColor.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(2)
            } else {
                emptyTicketView
            }
        }
    }

    private var mediumTicketView: some View {
        Group {
            if let ticket {
                ZStack {
                    VStack(alignment: .leading, spacing: 0) {
                        // Top serial & badge
                        HStack {
                            Text(shortSerial(for: ticket))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(serialRed)
                            Spacer()
                            if ticket.departureTime > entry.date {
                                HStack(spacing: 4) {
                                    Image(systemName: "clock.fill")
                                        .font(.system(size: 9))
                                    Text("距发车 ")
                                    Text(ticket.departureTime, style: .relative)
                                }
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(inkColor.opacity(0.84), in: Capsule())
                            } else {
                                Text("\(ticket.departureStation) 售")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(inkColor.opacity(0.78))
                            }
                        }

                        Spacer(minLength: 6)

                        // Stations & Train Number
                        HStack(alignment: .center, spacing: 8) {
                            Text(ticket.departureStation)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(inkColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)

                            Spacer(minLength: 4)

                            VStack(spacing: 2) {
                                Text("\(ticket.trainNumber)次")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(inkColor)
                                Rectangle()
                                    .fill(inkColor.opacity(0.75))
                                    .frame(width: 54, height: 1.6)
                            }

                            Spacer(minLength: 4)

                            Text(ticket.arrivalStation)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(inkColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }

                        Spacer(minLength: 6)

                        // Date + Seat
                        HStack {
                            Text(formattedTicketDateTime(ticket.departureTime))
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(inkColor)
                            Spacer()
                            Text(ticket.seatSummary)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(inkColor)
                        }

                        // Price + Seat Class
                        HStack {
                            Text(ticket.formattedPrice)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundStyle(inkColor)
                            Spacer()
                            Text(ticket.seatClass)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(inkColor.opacity(0.86))
                        }
                        .padding(.top, 2)

                        Spacer(minLength: 6)

                        // Footer
                        HStack {
                            Text("已收藏 \(entry.snapshot.totalTicketCount) 张 · \(entry.snapshot.postmarkCount) 枚邮戳")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(inkColor.opacity(0.72))
                            Spacer()
                            Text("仅作个人纪念")
                                .font(.system(size: 8.5, weight: .medium))
                                .foregroundStyle(inkColor.opacity(0.58))
                        }
                    }

                    // Subtle Postmark stamp
                    if ticket.hasPostmark {
                        ZStack {
                            Circle()
                                .strokeBorder(serialRed.opacity(0.72), lineWidth: 1.8)
                                .frame(width: 56, height: 56)
                            Circle()
                                .strokeBorder(serialRed.opacity(0.45), lineWidth: 0.8)
                                .frame(width: 48, height: 48)
                            VStack(spacing: 1) {
                                Text("到达纪念")
                                    .font(.system(size: 6.5, weight: .bold))
                                Text(ticket.arrivalStation)
                                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                            .foregroundStyle(serialRed.opacity(0.78))
                            .padding(.horizontal, 4)
                        }
                        .rotationEffect(.degrees(-12))
                        .offset(x: 96, y: 4)
                    }
                }
                .padding(2)
            } else {
                emptyTicketView
            }
        }
    }

    private var lockScreenTicketView: some View {
        Group {
            if let ticket {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: "tram.fill")
                            .font(.system(size: 10))
                        Text("\(ticket.trainNumber)次")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    Text("\(ticket.departureStation) → \(ticket.arrivalStation)")
                        .font(.system(size: 14, weight: .bold))
                        .lineLimit(1)
                    Text("\(formattedShortDate(ticket.departureTime)) · \(ticket.seatSummary)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Foliot 车票")
                        .font(.system(size: 12, weight: .bold))
                    Text("暂无收藏车票")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var emptyTicketView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "tram.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.72))
            Spacer(minLength: 4)
            Text("经典火车票摆件")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("在 Foliot 添加火车票后，这里将展示你的蓝票藏品")
                .font(.system(size: 10.5))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(2)
    }

    private func shortSerial(for ticket: WidgetTrainTicketItem) -> String {
        let trimmed = ticket.orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "F000001" : String(trimmed.prefix(7))
    }

    private func formattedShortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM月dd日 HH:mm"
        return f.string(from: date)
    }

    private func formattedTicketDateTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年MM月dd日 HH:mm开"
        return f.string(from: date)
    }
}

// MARK: - Widget Bundle

@main
struct FolioWidgetBundle: WidgetBundle {
    var body: some Widget {
        FolioGiftCardWidget()
        FolioTrainTicketWidget()
    }
}
