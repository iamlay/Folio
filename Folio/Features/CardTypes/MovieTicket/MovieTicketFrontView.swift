import SwiftUI

struct MovieTicketFrontView: View {
    let card: FolioCard
    let payload: MovieTicketPayload
    var tiltX: Double = 0
    var tiltY: Double = 0
    var motion: MotionManager? = nil
    var isCompact: Bool = false
    var hasTornTopEdge: Bool = false

    private var palette: MovieTicketPaperStyle {
        MovieTicketPaperStyle.resolve(for: card.theme)
    }

    private var showStubDetached: Bool {
        payload.isStubTorn && !isCompact
    }

    var body: some View {
        GeometryReader { proxy in
            let totalWidth = proxy.size.width
            let mainWidth = totalWidth * 0.73
            let stubWidth = totalWidth - mainWidth

            HStack(spacing: 0) {
                // MARK: - Main Ticket Body (73%)
                ZStack {
                    MovieTicketMainShape(
                        cornerRadius: 14,
                        notchRadius: 6,
                        hasTornTopEdge: hasTornTopEdge
                    )
                    .fill(
                        LinearGradient(
                            colors: card.theme.gradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                    // Subtle thermal paper roller micro-stripes & paper highlight
                    ThermalPaperTextureOverlay(isDark: palette.isDark)
                        .clipShape(
                            MovieTicketMainShape(
                                cornerRadius: 14,
                                notchRadius: 6,
                                hasTornTopEdge: hasTornTopEdge
                            )
                        )
                        .allowsHitTesting(false)

                    // Pre-printed top micro-ribbon on classic thermal & box-office pink tickets
                    if palette.hasPreprintedTopRibbon {
                        VStack(spacing: 0) {
                            Rectangle()
                                .fill(palette.accent.opacity(palette.isDark ? 0.35 : 0.16))
                                .frame(height: hasTornTopEdge ? 7 : 4)
                            Spacer()
                        }
                        .clipShape(
                            MovieTicketMainShape(
                                cornerRadius: 14,
                                notchRadius: 6,
                                hasTornTopEdge: hasTornTopEdge
                            )
                        )
                        .allowsHitTesting(false)
                    }

                    // Main Content
                    VStack(alignment: .leading, spacing: 0) {
                        // Row 1: Cinema Header + Serial
                        HStack(alignment: .center, spacing: 5) {
                            MovieCircledMark(character: "影", color: palette.accent)
                            Text(payload.cinemaName)
                                .font(.system(size: isCompact ? 9.5 : 11, weight: .semibold))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)

                            Spacer(minLength: 4)

                            Text("NO.\(payload.displaySerial)")
                                .font(.system(size: isCompact ? 8 : 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.accent)
                                .lineLimit(1)
                        }
                        .padding(.bottom, isCompact ? 4 : 6)
                        .overlay(alignment: .bottom) {
                            HorizontalDashedLine()
                                .stroke(palette.divider, style: StrokeStyle(lineWidth: 0.75, dash: [3, 2.5]))
                                .frame(height: 1)
                        }

                        if isCompact {
                            // Keep title pinned tightly inside the top ~84pt visible band when cards are stacked
                            Spacer().frame(height: 5)
                        } else {
                            Spacer(minLength: 4)
                        }

                        // Row 2: Movie Title & Format Pill
                        VStack(alignment: .leading, spacing: isCompact ? 2.5 : 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(payload.movieTitle)
                                    .font(.system(size: isCompact ? 18 : 19.5, weight: .heavy, design: .rounded))
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)

                                Spacer(minLength: 2)

                                Text(payload.primaryFormatBadge)
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(palette.isDark ? palette.accent : palette.ink)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(palette.badgeBg, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .strokeBorder(palette.badgeBorder, lineWidth: 0.7)
                                    )
                                    .lineLimit(1)
                            }

                            if isCompact {
                                // Show glanceable date, time & hall right beneath the title inside the exposed 84pt strip
                                HStack(spacing: 4) {
                                    Text("\(payload.formattedDate) \(payload.formattedTime)")
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    Text("·")
                                    Text(payload.hallName)
                                        .font(.system(size: 9.5, weight: .medium))
                                }
                                .foregroundStyle(palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            } else if !payload.originalTitle.isEmpty {
                                Text("\(payload.originalTitle.uppercased()) · \(payload.formatLabel)")
                                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                                    .foregroundStyle(palette.muted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            } else if !payload.formatLabel.isEmpty {
                                Text(payload.formatLabel)
                                    .font(.system(size: 8.5, weight: .medium))
                                    .foregroundStyle(palette.muted)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: isCompact ? 34 : 6)

                        // Row 3: Dark-Theater High-Legibility Logistics Grid (Hall / Seat / Time)
                        HStack(alignment: .bottom, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text("HALL 影厅")
                                    .font(.system(size: 7, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.muted)
                                Text(payload.hallName)
                                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .bold))
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .leading, spacing: 1.5) {
                                Text("SEAT 座位")
                                    .font(.system(size: 7, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.muted)
                                Text(payload.seatLabel)
                                    .font(.system(size: isCompact ? 12 : 13.5, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(palette.isDark ? palette.accent : palette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .trailing, spacing: 1.5) {
                                Text("TIME")
                                    .font(.system(size: 7, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.muted)
                                Text(payload.formattedTime)
                                    .font(.system(size: isCompact ? 11.5 : 13, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.vertical, isCompact ? 5 : 6.5)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(palette.divider)
                                .frame(height: 0.7)
                        }
                        .overlay(alignment: .bottom) {
                            HorizontalDashedLine()
                                .stroke(palette.divider, style: StrokeStyle(lineWidth: 0.75, dash: [3, 2.5]))
                                .frame(height: 1)
                        }

                        // Row 4: Date, Channel, Price & Compliance Footer
                        HStack(alignment: .center, spacing: 5) {
                            Text(payload.formattedDate)
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.ink.opacity(0.88))

                            if !payload.channel.isEmpty {
                                Text(payload.channel)
                                    .font(.system(size: 8, weight: .medium))
                                    .foregroundStyle(palette.muted)
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1.5)
                                    .background(palette.bandBg, in: RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            Text(payload.formattedTicketPrice)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.ink)

                            MovieCircledMark(character: "网", color: palette.muted)
                        }
                        .padding(.top, isCompact ? 5 : 6)
                    }
                    .padding(.leading, 14)
                    .padding(.trailing, 12)
                    .padding(.top, hasTornTopEdge ? 14 : (isCompact ? 10 : 12))
                    .padding(.bottom, isCompact ? 9 : 11)

                    // Optional Watched Commemorative Stamp
                    if payload.hasWatchedStamp {
                        MovieWatchedStampView(
                            dateText: payload.formattedStampDate,
                            tint: palette.accent,
                            isDarkPaper: palette.isDark
                        )
                        .rotationEffect(.degrees(-14))
                        .offset(x: mainWidth * 0.27, y: isCompact ? 12 : 16)
                    }
                }
                .frame(width: mainWidth, height: proxy.size.height)
                .overlay {
                    MovieTicketMainShape(
                        cornerRadius: 14,
                        notchRadius: 6,
                        hasTornTopEdge: hasTornTopEdge
                    )
                    .stroke(palette.border, lineWidth: 0.7)
                }

                // MARK: - Right Tear-Off Stub (27%)
                ZStack {
                    MovieTicketStubShape(
                        cornerRadius: 14,
                        notchRadius: 6,
                        hasTornTopEdge: hasTornTopEdge
                    )
                    .fill(
                        LinearGradient(
                            colors: card.theme.gradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                    ThermalPaperTextureOverlay(isDark: palette.isDark)
                        .clipShape(
                            MovieTicketStubShape(
                                cornerRadius: 14,
                                notchRadius: 6,
                                hasTornTopEdge: hasTornTopEdge
                            )
                        )
                        .allowsHitTesting(false)

                    if palette.hasPreprintedTopRibbon {
                        VStack(spacing: 0) {
                            Rectangle()
                                .fill(palette.accent.opacity(palette.isDark ? 0.35 : 0.16))
                                .frame(height: hasTornTopEdge ? 7 : 4)
                            Spacer()
                        }
                        .clipShape(
                            MovieTicketStubShape(
                                cornerRadius: 14,
                                notchRadius: 6,
                                hasTornTopEdge: hasTornTopEdge
                            )
                        )
                        .allowsHitTesting(false)
                    }

                    // Vertical Perforation Seam
                    HStack {
                        VerticalDashedLine()
                            .stroke(palette.divider, style: StrokeStyle(lineWidth: 1.1, dash: [3.2, 2.8]))
                            .frame(width: 1.2)
                            .padding(.vertical, 8)
                        Spacer()
                    }
                    .allowsHitTesting(false)

                    // Stub Content
                    VStack(spacing: 0) {
                        VStack(spacing: 1.5) {
                            Text("副券 STUB")
                                .font(.system(size: 7, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.muted)
                            Text(payload.seatLabel)
                                .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                            if isCompact {
                                Text(payload.formattedTime)
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(palette.accent)
                                    .padding(.top, 1)
                            }
                        }

                        Spacer(minLength: 4)

                        // Authentic vertical thermal barcode
                        HStack(spacing: 4) {
                            VerticalThermalBarcodeView(
                                seed: payload.ticketCode.isEmpty ? payload.movieTitle + payload.formattedDate : payload.ticketCode,
                                color: palette.ink
                            )
                            .frame(width: 18, height: isCompact ? 56 : 72)

                            Text(compactStubCode)
                                .font(.system(size: 6.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.muted)
                                .rotationEffect(.degrees(90))
                                .fixedSize()
                                .frame(width: 9, height: isCompact ? 56 : 72)
                        }

                        Spacer(minLength: 4)

                        VStack(spacing: 1) {
                            Text(payload.formattedTime)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.ink)
                            Text(payload.isStubTorn ? "✓ 已检票" : "检票留存")
                                .font(.system(size: 7.5, weight: .semibold))
                                .foregroundStyle(payload.isStubTorn ? palette.accent : palette.muted)
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.trailing, 7)
                    .padding(.top, hasTornTopEdge ? 14 : 11)
                    .padding(.bottom, 10)
                }
                .frame(width: stubWidth, height: proxy.size.height)
                .overlay {
                    MovieTicketStubShape(
                        cornerRadius: 14,
                        notchRadius: 6,
                        hasTornTopEdge: hasTornTopEdge
                    )
                    .stroke(palette.border, lineWidth: 0.7)
                }
                .rotationEffect(.degrees(showStubDetached ? 5.2 : 0), anchor: .topLeading)
                .offset(x: showStubDetached ? 7 : 0, y: showStubDetached ? 5 : 0)
                .opacity(showStubDetached ? 0.84 : 1.0)
                .animation(FolioMotion.stampSpring, value: showStubDetached)
            }
        }
        .aspectRatio(1.586, contentMode: .fit)
        .drawingGroup(opaque: false)
        .overlay {
            MotionSpecularSheenView(
                motion: motion,
                fallbackTiltX: tiltX,
                fallbackTiltY: tiltY,
                cornerRadius: 14,
                intensity: palette.isDark ? 0.22 : 0.14
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill((card.theme.gradientColors.last ?? Color.white).opacity(0.85))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .shadow(color: .black.opacity(palette.isDark ? 0.36 : 0.22), radius: 12, x: 0, y: 7)
        }
    }

    private var compactStubCode: String {
        let cleaned = payload.ticketCode.replacingOccurrences(of: " ", with: "")
        if cleaned.count >= 6 {
            return String(cleaned.prefix(10))
        }
        return payload.displaySerial
    }
}

// MARK: - Paper Theme Palette

private struct MovieTicketPaperStyle {
    let ink: Color
    let muted: Color
    let accent: Color
    let badgeBg: Color
    let badgeBorder: Color
    let divider: Color
    let bandBg: Color
    let border: Color
    let isDark: Bool
    let hasPreprintedTopRibbon: Bool

    static func resolve(for theme: CardTheme) -> MovieTicketPaperStyle {
        switch theme {
        case .cinemaThermal:
            return MovieTicketPaperStyle(
                ink: Color(red: 0.10, green: 0.11, blue: 0.13),
                muted: Color(red: 0.10, green: 0.11, blue: 0.13).opacity(0.56),
                accent: Color(red: 0.73, green: 0.17, blue: 0.16),
                badgeBg: Color.black.opacity(0.065),
                badgeBorder: Color.black.opacity(0.22),
                divider: Color.black.opacity(0.22),
                bandBg: Color.black.opacity(0.06),
                border: Color.black.opacity(0.11),
                isDark: false,
                hasPreprintedTopRibbon: true
            )
        case .cinemaBoxOfficePink:
            return MovieTicketPaperStyle(
                ink: Color(red: 0.15, green: 0.11, blue: 0.12),
                muted: Color(red: 0.22, green: 0.13, blue: 0.14).opacity(0.62),
                accent: Color(red: 0.76, green: 0.16, blue: 0.21),
                badgeBg: Color(red: 0.76, green: 0.16, blue: 0.21).opacity(0.10),
                badgeBorder: Color(red: 0.76, green: 0.16, blue: 0.21).opacity(0.32),
                divider: Color(red: 0.45, green: 0.16, blue: 0.18).opacity(0.24),
                bandBg: Color(red: 0.76, green: 0.16, blue: 0.21).opacity(0.09),
                border: Color(red: 0.50, green: 0.18, blue: 0.20).opacity(0.16),
                isDark: false,
                hasPreprintedTopRibbon: true
            )
        case .cinemaAmber:
            return MovieTicketPaperStyle(
                ink: Color(red: 0.18, green: 0.12, blue: 0.07),
                muted: Color(red: 0.18, green: 0.12, blue: 0.07).opacity(0.60),
                accent: Color(red: 0.64, green: 0.16, blue: 0.12),
                badgeBg: Color(red: 0.64, green: 0.16, blue: 0.12).opacity(0.10),
                badgeBorder: Color(red: 0.64, green: 0.16, blue: 0.12).opacity(0.34),
                divider: Color(red: 0.24, green: 0.16, blue: 0.09).opacity(0.26),
                bandBg: Color(red: 0.64, green: 0.16, blue: 0.12).opacity(0.09),
                border: Color(red: 0.24, green: 0.16, blue: 0.09).opacity(0.16),
                isDark: false,
                hasPreprintedTopRibbon: false
            )
        case .cinemaIMAX:
            return MovieTicketPaperStyle(
                ink: Color(red: 0.92, green: 0.96, blue: 1.0),
                muted: Color(red: 0.84, green: 0.92, blue: 1.0).opacity(0.64),
                accent: Color(red: 0.36, green: 0.76, blue: 1.0),
                badgeBg: Color(red: 0.36, green: 0.76, blue: 1.0).opacity(0.16),
                badgeBorder: Color(red: 0.36, green: 0.76, blue: 1.0).opacity(0.46),
                divider: Color.white.opacity(0.22),
                bandBg: Color(red: 0.36, green: 0.76, blue: 1.0).opacity(0.14),
                border: Color(red: 0.58, green: 0.82, blue: 1.0).opacity(0.24),
                isDark: true,
                hasPreprintedTopRibbon: false
            )
        case .cinemaFestival:
            return MovieTicketPaperStyle(
                ink: Color(red: 0.97, green: 0.90, blue: 0.76),
                muted: Color(red: 0.97, green: 0.90, blue: 0.76).opacity(0.64),
                accent: Color(red: 0.94, green: 0.78, blue: 0.45),
                badgeBg: Color(red: 0.94, green: 0.78, blue: 0.45).opacity(0.15),
                badgeBorder: Color(red: 0.94, green: 0.78, blue: 0.45).opacity(0.45),
                divider: Color(red: 0.97, green: 0.90, blue: 0.76).opacity(0.22),
                bandBg: Color(red: 0.94, green: 0.78, blue: 0.45).opacity(0.13),
                border: Color(red: 0.94, green: 0.78, blue: 0.45).opacity(0.24),
                isDark: true,
                hasPreprintedTopRibbon: false
            )
        default:
            return MovieTicketPaperStyle.resolve(for: .cinemaThermal)
        }
    }
}

// MARK: - Supporting Shapes & Micro-Components

private struct ThermalPaperTextureOverlay: View {
    let isDark: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    .white.opacity(isDark ? 0.08 : 0.32),
                    .clear,
                    .black.opacity(isDark ? 0.14 : 0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                let step: CGFloat = 4
                let lineColor = isDark ? Color.white.opacity(0.018) : Color.black.opacity(0.016)
                var y: CGFloat = 2
                while y < size.height {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.6)), with: .color(lineColor))
                    y += step
                }
            }
        }
    }
}

private struct MovieTicketMainShape: Shape {
    var cornerRadius: CGFloat = 14
    var notchRadius: CGFloat = 6
    var hasTornTopEdge: Bool = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cr = cornerRadius
        let nr = notchRadius

        if hasTornTopEdge {
            // Serrated torn top paper edge (freshly pulled from cutter bar)
            let toothWidth: CGFloat = 7
            let toothHeight: CGFloat = 3.2
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + toothHeight))
            var x = rect.minX
            while x < rect.maxX - nr {
                let peakX = min(x + toothWidth * 0.5, rect.maxX - nr)
                let nextX = min(x + toothWidth, rect.maxX - nr)
                path.addLine(to: CGPoint(x: peakX, y: rect.minY))
                path.addLine(to: CGPoint(x: nextX, y: rect.minY + toothHeight))
                x += toothWidth
            }
        } else {
            path.move(to: CGPoint(x: rect.minX + cr, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - nr, y: rect.minY))
        }

        // Top-right half notch at perforation seam
        path.addArc(
            center: CGPoint(x: rect.maxX, y: rect.minY),
            radius: nr,
            startAngle: .degrees(180),
            endAngle: .degrees(90),
            clockwise: true
        )

        // Right seam down to bottom-right half notch
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - nr))
        path.addArc(
            center: CGPoint(x: rect.maxX, y: rect.maxY),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(-180),
            clockwise: true
        )

        // Bottom edge to bottom-left corner
        path.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        // Left edge back to top-left
        if hasTornTopEdge {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + 3.2))
        } else {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cr))
            path.addArc(
                center: CGPoint(x: rect.minX + cr, y: rect.minY + cr),
                radius: cr,
                startAngle: .degrees(180),
                endAngle: .degrees(270),
                clockwise: false
            )
        }
        path.closeSubpath()
        return path
    }
}

private struct MovieTicketStubShape: Shape {
    var cornerRadius: CGFloat = 14
    var notchRadius: CGFloat = 6
    var hasTornTopEdge: Bool = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cr = cornerRadius
        let nr = notchRadius

        // Top-left half notch at perforation seam
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + nr))
        path.addArc(
            center: CGPoint(x: rect.minX, y: rect.minY),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(0),
            clockwise: true
        )

        if hasTornTopEdge {
            let toothWidth: CGFloat = 7
            let toothHeight: CGFloat = 3.2
            var x = rect.minX + nr
            path.addLine(to: CGPoint(x: x, y: rect.minY + toothHeight))
            while x < rect.maxX {
                let peakX = min(x + toothWidth * 0.5, rect.maxX)
                let nextX = min(x + toothWidth, rect.maxX)
                path.addLine(to: CGPoint(x: peakX, y: rect.minY))
                path.addLine(to: CGPoint(x: nextX, y: rect.minY + toothHeight))
                x += toothWidth
            }
        } else {
            path.addLine(to: CGPoint(x: rect.maxX - cr, y: rect.minY))
            path.addArc(
                center: CGPoint(x: rect.maxX - cr, y: rect.minY + cr),
                radius: cr,
                startAngle: .degrees(-90),
                endAngle: .degrees(0),
                clockwise: false
            )
        }

        // Right edge down to bottom-right corner
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        path.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )

        // Bottom edge to bottom-left half notch
        path.addLine(to: CGPoint(x: rect.minX + nr, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX, y: rect.maxY),
            radius: nr,
            startAngle: .degrees(0),
            endAngle: .degrees(-90),
            clockwise: true
        )

        path.closeSubpath()
        return path
    }
}

private struct HorizontalDashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

private struct VerticalDashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

private struct MovieCircledMark: View {
    let character: String
    let color: Color

    var body: some View {
        Text(character)
            .font(.system(size: 7.5, weight: .bold))
            .foregroundStyle(color)
            .frame(width: 13.5, height: 13.5)
            .overlay(
                Circle()
                    .strokeBorder(color, lineWidth: 0.9)
            )
    }
}

private struct VerticalThermalBarcodeView: View {
    let seed: String
    let color: Color

    var body: some View {
        Canvas { context, size in
            var hash: UInt32 = 2_166_136_261
            for scalar in seed.unicodeScalars {
                hash ^= scalar.value
                hash = hash &* 16_777_619
            }

            var y: CGFloat = 0
            var index: UInt32 = 0
            while y < size.height && index < 42 {
                hash = (hash ^ (index &+ 19)) &* 2_246_822_519
                let barHeight = CGFloat((hash % 3) + 1) * 1.35
                let gap = CGFloat(((hash >> 3) % 2) + 1) * 1.25
                if y + barHeight <= size.height {
                    let rect = CGRect(x: 0, y: y, width: size.width, height: barHeight)
                    context.fill(Path(rect), with: .color(color.opacity(0.86)))
                }
                y += barHeight + gap
                index += 1
            }
        }
    }
}

struct MovieWatchedStampView: View {
    let dateText: String
    let tint: Color
    let isDarkPaper: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isDarkPaper ? Color.black.opacity(0.24) : Color.white.opacity(0.26))
                .frame(width: 58, height: 58)
            Circle()
                .strokeBorder(tint.opacity(0.85), lineWidth: 1.9)
                .frame(width: 58, height: 58)
            Circle()
                .strokeBorder(tint.opacity(0.55), lineWidth: 0.85)
                .frame(width: 50, height: 50)

            VStack(spacing: 1) {
                Text("已观影纪念")
                    .font(.system(size: 6.8, weight: .bold))
                Text("WATCHED")
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .tracking(0.3)
                Text(dateText)
                    .font(.system(size: 6.8, weight: .bold, design: .monospaced))
            }
            .foregroundStyle(tint.opacity(0.9))
        }
    }
}
