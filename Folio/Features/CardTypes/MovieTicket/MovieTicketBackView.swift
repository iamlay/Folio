import SwiftUI
import UIKit

struct MovieTicketBackView: View {
    let card: FolioCard
    let payload: MovieTicketPayload
    var onToggleStamp: () -> Void
    var onToggleStubTear: () -> Void
    var onUpdateRating: (Int) -> Void
    var onReplayPrint: () -> Void
    var onPrintPreview: () -> Void
    var onCopyTicketCode: () -> Void

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 0.09, green: 0.11, blue: 0.15))

            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)

            VStack(alignment: .leading, spacing: 10) {
                // Header
                HStack(spacing: 8) {
                    Label("观影档案与票根背面", systemImage: "film.stack.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))

                    Spacer()

                    if !payload.ticketCode.isEmpty {
                        Button {
                            UIPasteboard.general.string = payload.ticketCode
                            HapticManager.copy()
                            onCopyTicketCode()
                        } label: {
                            HStack(spacing: 4) {
                                Text(payload.ticketCode)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .lineLimit(1)
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 9.5))
                            }
                            .foregroundStyle(.white.opacity(0.68))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Detail & Rating Grid
                HStack(spacing: 12) {
                    MovieMetaColumn(label: "制式", value: payload.formatLabel.isEmpty ? "2D" : payload.formatLabel)
                    MovieMetaColumn(label: "渠道", value: payload.channel.isEmpty ? "影院出票" : payload.channel)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("观影评分")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.46))
                        HStack(spacing: 2) {
                            ForEach(1...5, id: \.self) { star in
                                Button {
                                    HapticManager.cardTap()
                                    let newRating = (payload.rating == star) ? 0 : star
                                    onUpdateRating(newRating)
                                } label: {
                                    Image(systemName: star <= payload.rating ? "star.fill" : "star")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(
                                            star <= payload.rating
                                                ? Color(red: 0.98, green: 0.78, blue: 0.34)
                                                : .white.opacity(0.28)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                if !card.notes.isEmpty {
                    Text("“\(card.notes)”")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(2)
                }

                Spacer(minLength: 2)

                // Quick Actions Row
                HStack(spacing: 7) {
                    Button {
                        onToggleStamp()
                    } label: {
                        Label(
                            payload.hasWatchedStamp ? "已盖戳" : "观影戳",
                            systemImage: payload.hasWatchedStamp ? "seal.fill" : "seal"
                        )
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(
                            payload.hasWatchedStamp ? Color(red: 0.78, green: 0.24, blue: 0.25).opacity(0.65) : .white.opacity(0.14),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        onToggleStubTear()
                    } label: {
                        Label(
                            payload.isStubTorn ? "复原副券" : "撕副券",
                            systemImage: "scissors"
                        )
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(.white.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    Button {
                        onReplayPrint()
                    } label: {
                        Image(systemName: "printer.dotmatrix.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("重播打印出票动画")

                    Button {
                        onPrintPreview()
                    } label: {
                        Label("1:1 打印", systemImage: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 0.09, green: 0.11, blue: 0.15))
                .shadow(color: .black.opacity(0.32), radius: 18, x: 0, y: 10)
        }
    }
}

private struct MovieMetaColumn: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
