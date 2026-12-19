import SwiftUI

struct TrainTicketBackView: View {
    let card: FolioCard
    let payload: TrainTicketPayload
    var onTogglePostmark: () -> Void
    var onPrintPreview: () -> Void

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.10, green: 0.13, blue: 0.18))

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("行程详情与打印", systemImage: "printer.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))
                    Spacer()
                    Text("订单 \(payload.orderNumber)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.56))
                }

                // Detail grid
                HStack(spacing: 16) {
                    TicketMeta(label: "车次", value: payload.trainNumber)
                    TicketMeta(label: "席位", value: "\(payload.carriage) \(payload.seatNumber)")
                    TicketMeta(label: "席别", value: payload.seatClass)
                    TicketMeta(label: "检票口", value: payload.gate)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if !card.notes.isEmpty {
                    Text(card.notes)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                HStack(spacing: 10) {
                    Button {
                        onTogglePostmark()
                    } label: {
                        Label(
                            payload.hasPostmark ? "移除邮戳" : "加盖纪念邮戳",
                            systemImage: "seal.fill"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.15), in: Capsule())
                    }

                    Spacer()

                    Button {
                        onPrintPreview()
                    } label: {
                        Label("1:1 打印预览", systemImage: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(.white, in: Capsule())
                    }
                }
            }
            .padding(20)
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.10, green: 0.13, blue: 0.18))
                .shadow(color: .black.opacity(0.32), radius: 18, x: 0, y: 10)
        }
    }
}

private struct TicketMeta: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
        }
    }
}
