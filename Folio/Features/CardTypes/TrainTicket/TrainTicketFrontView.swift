import SwiftUI

struct TrainTicketFrontView: View {
    let card: FolioCard
    let payload: TrainTicketPayload
    var tiltX: Double = 0
    var tiltY: Double = 0
    var motion: MotionManager? = nil
    var isCompact: Bool = false

    // Classic blue ticket thermal-print charcoal ink & crimson serial red
    private var inkColor: Color {
        card.theme == .railwaySunset
            ? Color(red: 0.22, green: 0.16, blue: 0.16)
            : Color(red: 0.13, green: 0.16, blue: 0.20)
    }

    private var serialRed: Color {
        Color(red: 0.72, green: 0.24, blue: 0.28).opacity(0.88)
    }

    private var bandTint: Color {
        card.theme == .railwaySunset
            ? Color(red: 0.74, green: 0.56, blue: 0.54).opacity(0.42)
            : Color(red: 0.42, green: 0.62, blue: 0.74).opacity(0.42)
    }

    private var displaySerial: String {
        let base = payload.orderNumber.trimmingCharacters(in: .whitespaces)
        if base.isEmpty { return "F000001" }
        return String(base.prefix(7))
    }

    private var formattedTicketDate: String {
        payload.formattedTicketDateTime
    }

    private var formattedTicketPrice: String {
        let number = NSDecimalNumber(decimal: payload.price).doubleValue
        return String(format: "￥%.2f元", number)
    }

    private var departurePinyin: String {
        StationPinyinCache.camelPinyin(for: payload.departureStation)
    }

    private var arrivalPinyin: String {
        StationPinyinCache.camelPinyin(for: payload.arrivalStation)
    }

    var body: some View {
        ZStack {
            // Classic matte blue / sunset paper gradient
            TicketCardShape(cornerRadius: 16, notchRadius: 6)
                .fill(
                    LinearGradient(
                        colors: card.theme.gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Very soft paper highlight sweep
            LinearGradient(
                colors: [
                    .white.opacity(0.28),
                    .clear,
                    .black.opacity(0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .allowsHitTesting(false)

            // Subtle security-style bottom decorative micro-band (Folio tribute, non-official)
            VStack(spacing: 0) {
                Spacer()
                ZStack {
                    Rectangle()
                        .fill(bandTint)
                        .frame(height: 11)
                    Text("FOLIOT • MEMORABILIA • FOLIOT • MEMORABILIA • FOLIOT • MEMORABILIA • FOLIOT")
                        .font(.system(size: 5.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.58))
                        .lineLimit(1)
                }
                .padding(.bottom, 26)
            }
            .allowsHitTesting(false)

            // Ticket Content
            VStack(alignment: .leading, spacing: 0) {
                // Row 1: Red Serial Number & Issuing Station + Circled 售
                HStack(alignment: .center) {
                    Text(displaySerial)
                        .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(serialRed)

                    Spacer()

                    HStack(spacing: 3) {
                        Text(payload.departureStation)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(inkColor.opacity(0.88))
                        CircledCharMark(character: "售", color: inkColor.opacity(0.75))
                    }
                }

                Spacer(minLength: 4)

                // Row 2: Station Names + Pinyin + Train Number & Tapered Arrow
                HStack(alignment: .top, spacing: 6) {
                    VStack(spacing: 1) {
                        Text(payload.departureStation)
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(inkColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(departurePinyin)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(inkColor.opacity(0.76))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(minWidth: 74)

                    Spacer(minLength: 4)

                    VStack(spacing: 2) {
                        Text("\(payload.trainNumber)次")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(inkColor)
                            .lineLimit(1)
                        TaperedTicketArrow()
                            .fill(inkColor.opacity(0.82))
                            .frame(width: 58, height: 6)
                    }
                    .padding(.top, 2)

                    Spacer(minLength: 4)

                    VStack(spacing: 1) {
                        Text(payload.arrivalStation)
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(inkColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(arrivalPinyin)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(inkColor.opacity(0.76))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(minWidth: 74)
                }

                Spacer(minLength: isCompact ? 26 : 6)

                // Row 3: Departure Date/Time & Carriage/Seat
                HStack(alignment: .firstTextBaseline) {
                    Text(formattedTicketDate)
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(inkColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 8)

                    Text("\(payload.carriage)\(payload.seatNumber)")
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(inkColor)
                        .lineLimit(1)
                }

                // Row 4: Price + Circled 网 & Seat Class
                HStack(alignment: .center) {
                    HStack(spacing: 8) {
                        Text(formattedTicketPrice)
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .foregroundStyle(inkColor)
                        CircledCharMark(character: "网", color: inkColor.opacity(0.78))
                    }

                    Spacer()

                    Text(payload.seatClass)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(inkColor)
                }
                .padding(.top, 3)

                // Row 5: Validity note & gate
                HStack {
                    Text("限乘当日当次车")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundStyle(inkColor.opacity(0.84))
                    Spacer()
                    if !payload.gate.isEmpty && payload.gate != "--" {
                        Text("检票口 \(payload.gate)")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(inkColor.opacity(0.72))
                    }
                }
                .padding(.top, 2)

                Spacer(minLength: 10)

                // Row 6: Masked Passenger & Notice above band
                HStack {
                    Text("\(payload.maskedPassenger) · 纪念收藏")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(inkColor.opacity(0.84))
                    Spacer()
                    StatusPillView(status: card.status, isLightSurface: true)
                        .scaleEffect(0.86, anchor: .trailing)
                }
                .padding(.bottom, 15)

                // Row 7: Bottom serial & compliance disclaimer below band
                HStack {
                    Text(payload.orderNumber.isEmpty ? "FOLIOT-MEMO-\(payload.trainNumber)" : payload.orderNumber)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(inkColor.opacity(0.84))
                        .lineLimit(1)
                    Spacer()
                    Text("仅作个人纪念 · 非乘车/报销凭证")
                        .font(.system(size: 7.5, weight: .medium))
                        .foregroundStyle(inkColor.opacity(0.62))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, isCompact ? 12 : 14)

            // Station Postmark Stamp
            if payload.hasPostmark {
                StationPostmarkView(
                    station: payload.arrivalStation,
                    date: payload.formattedPostmarkDate
                )
                .rotationEffect(.degrees(-12))
                .offset(x: 92, y: isCompact ? 8 : -14)
            }
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(TicketCardShape(cornerRadius: 16, notchRadius: 6))
        .overlay(
            TicketCardShape(cornerRadius: 16, notchRadius: 6)
                .stroke(Color.black.opacity(0.08), lineWidth: 0.7)
        )
        .drawingGroup(opaque: false)
        .overlay {
            // Subtle specular sheen kept outside drawingGroup so gyro updates never re-rasterize the ticket
            MotionSpecularSheenView(
                motion: motion,
                fallbackTiltX: tiltX,
                fallbackTiltY: tiltY,
                cornerRadius: 16,
                intensity: 0.16
            )
            .clipShape(TicketCardShape(cornerRadius: 16, notchRadius: 6))
        }
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(card.theme.gradientColors.last ?? Color.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 8)
        }
    }
}

/// Classic Chinese railway paper ticket silhouette with gentle side notches.
private struct TicketCardShape: Shape {
    var cornerRadius: CGFloat = 16
    var notchRadius: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cr = cornerRadius
        let nr = notchRadius
        let midY = rect.height * 0.44

        path.move(to: CGPoint(x: rect.minX + cr, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cr, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )

        // Right notch
        path.addLine(to: CGPoint(x: rect.maxX, y: midY - nr))
        path.addArc(
            center: CGPoint(x: rect.maxX, y: midY),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )

        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        // Left notch
        path.addLine(to: CGPoint(x: rect.minX, y: midY + nr))
        path.addArc(
            center: CGPoint(x: rect.minX, y: midY),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )

        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cr))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

private struct TaperedTicketArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - 18, y: midY - rect.height * 0.48))
        path.addLine(to: CGPoint(x: rect.maxX, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - 18, y: midY + rect.height * 0.14))
        path.closeSubpath()
        return path
    }
}

private struct CircledCharMark: View {
    let character: String
    let color: Color

    var body: some View {
        Text(character)
            .font(.system(size: 8.5, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 14, height: 14)
            .overlay(
                Circle()
                    .strokeBorder(color, lineWidth: 0.9)
            )
    }
}

struct StationPostmarkView: View {
    let station: String
    let date: String

    private let stampColor = Color(red: 0.72, green: 0.22, blue: 0.24).opacity(0.76)

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(stampColor, lineWidth: 2)
                .frame(width: 68, height: 68)
            Circle()
                .strokeBorder(stampColor.opacity(0.65), lineWidth: 0.9)
                .frame(width: 58, height: 58)

            VStack(spacing: 1) {
                Text("到达纪念")
                    .font(.system(size: 7.5, weight: .bold))
                Text(station)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(date)
                    .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(stampColor)
            .padding(.horizontal, 6)
        }
    }
}
