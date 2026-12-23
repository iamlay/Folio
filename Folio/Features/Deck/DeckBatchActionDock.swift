import SwiftUI

// MARK: - Batch Undo Snapshot

struct BatchUndoSnapshot: Identifiable {
    let id = UUID()
    let message: String
    let previousCards: [FolioCard]
    let wasDeletion: Bool
}

// MARK: - Smart Quick-Select Rule

enum DeckSmartSelectRule: Identifiable {
    case unstamped
    case active
    case used
    case expired

    var id: String {
        switch self {
        case .unstamped: return "unstamped"
        case .active: return "active"
        case .used: return "used"
        case .expired: return "expired"
        }
    }
}

// MARK: - Card Corner Selection Checkbox (visible inside top 84pt stacked band)

struct DeckSelectionCheckBadge: View {
    let isSelected: Bool
    let accentColor: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? accentColor : Color.black.opacity(0.42))
                .frame(width: 24, height: 24)
            Circle()
                .strokeBorder(Color.white.opacity(isSelected ? 0.96 : 0.78), lineWidth: 1.8)
                .frame(width: 24, height: 24)

            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(.white)
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
        .scaleEffect(isSelected ? 1.06 : 1.0)
        .animation(FolioMotion.deckSpring, value: isSelected)
    }
}

// MARK: - Smart Quick-Select Strip (Multi-Select Header Extension)

struct DeckSmartSelectBar: View {
    let items: [FolioCard]
    let supportsStamp: Bool
    let palette: FolioThemePalette
    let onSelectRule: (DeckSmartSelectRule) -> Void

    private var unstampedCount: Int {
        items.filter { card in
            switch card.payload {
            case .trainTicket(let p): return !p.hasPostmark
            case .movieTicket(let p): return !p.hasWatchedStamp
            case .giftCard: return false
            }
        }.count
    }

    private var activeCount: Int {
        items.filter { $0.status == .active }.count
    }

    private var usedCount: Int {
        items.filter { $0.status == .used }.count
    }

    private var expiredCount: Int {
        items.filter { $0.status == .expired }.count
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("快选")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.tertiaryText)

                if supportsStamp && unstampedCount > 0 {
                    smartPill(L10n.fmt("未盖印章 (%lld)", unstampedCount)) {
                        onSelectRule(.unstamped)
                    }
                }

                if activeCount > 0 {
                    smartPill(L10n.fmt("待使用 (%lld)", activeCount)) {
                        onSelectRule(.active)
                    }
                }

                if usedCount > 0 {
                    smartPill(L10n.fmt("已使用 (%lld)", usedCount)) {
                        onSelectRule(.used)
                    }
                }

                if expiredCount > 0 {
                    smartPill(L10n.fmt("已过期 (%lld)", expiredCount)) {
                        onSelectRule(.expired)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .background(palette.canvasTop.opacity(0.92))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.border.opacity(0.45))
                .frame(height: 0.5)
        }
    }

    private func smartPill(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticManager.cardTap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText.opacity(0.88))
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .background(palette.surfaceStrong, in: Capsule())
                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Foliot-Native Floating Batch Action Dock

struct DeckBatchActionDock: View {
    let selectedCards: [FolioCard]
    let palette: FolioThemePalette
    let onBatchStamp: (Bool) -> Void
    let onBatchStatus: (CardStatus) -> Void
    let onBatchToggleMovieStubTear: (Bool) -> Void
    let onBatchDelete: () -> Void

    private var isDisabled: Bool { selectedCards.isEmpty }

    private var stampableCards: [FolioCard] {
        selectedCards.filter { $0.category == .trainTicket || $0.category == .movieTicket }
    }

    private var supportsStamp: Bool {
        !stampableCards.isEmpty
    }

    private var allStampableAreStamped: Bool {
        guard !stampableCards.isEmpty else { return false }
        return stampableCards.allSatisfy { card in
            switch card.payload {
            case .trainTicket(let p): return p.hasPostmark
            case .movieTicket(let p): return p.hasWatchedStamp
            case .giftCard: return false
            }
        }
    }

    private var selectedMovieCards: [FolioCard] {
        selectedCards.filter { $0.category == .movieTicket }
    }

    private var allSelectedMoviesTorn: Bool {
        guard !selectedMovieCards.isEmpty else { return false }
        return selectedMovieCards.allSatisfy { card in
            guard case .movieTicket(let p) = card.payload else { return false }
            return p.isStubTorn
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            if supportsStamp {
                let shouldAddStamp = !allStampableAreStamped
                dockActionButton(
                    icon: shouldAddStamp ? "seal.fill" : "seal",
                    title: shouldAddStamp ? L10n.tr("加盖印章") : L10n.tr("移除印章"),
                    tint: shouldAddStamp ? palette.accentCrimson : palette.secondaryText,
                    fill: shouldAddStamp ? palette.accentCrimson.opacity(palette.isLight ? 0.12 : 0.18) : palette.surfaceStrong
                ) {
                    onBatchStamp(shouldAddStamp)
                }
            }

            dockActionButton(
                icon: "checkmark.circle.fill",
                title: L10n.tr("已使用"),
                tint: palette.accentMint,
                fill: palette.accentMint.opacity(palette.isLight ? 0.12 : 0.16)
            ) {
                onBatchStatus(.used)
            }

            dockActionButton(
                icon: "clock.badge.exclamationmark.fill",
                title: L10n.tr("已过期"),
                tint: palette.accentGold,
                fill: palette.accentGold.opacity(palette.isLight ? 0.14 : 0.16)
            ) {
                onBatchStatus(.expired)
            }

            Menu {
                Button {
                    onBatchStatus(.active)
                } label: {
                    Label("恢复为待使用", systemImage: "arrow.uturn.backward.circle")
                }

                Button {
                    onBatchStatus(.archived)
                } label: {
                    Label("统一设为已归档", systemImage: "archivebox")
                }

                if supportsStamp {
                    Button {
                        onBatchStamp(false)
                    } label: {
                        Label("统一移除印章", systemImage: "seal")
                    }
                }

                if !selectedMovieCards.isEmpty {
                    let shouldTear = !allSelectedMoviesTorn
                    Button {
                        onBatchToggleMovieStubTear(shouldTear)
                    } label: {
                        Label(
                            shouldTear ? "统一撕离电影票副券" : "统一复原电影票副券",
                            systemImage: "scissors"
                        )
                    }
                }

                Divider()

                Button(role: .destructive) {
                    onBatchDelete()
                } label: {
                    Label(L10n.fmt("批量移入废纸篓 (%lld)", selectedCards.count), systemImage: "trash")
                }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .bold))
                    Text("更多")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(palette.primaryText)
                .frame(width: 54, height: 50)
                .background(palette.surfaceStrong, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .disabled(isDisabled)
            .opacity(isDisabled ? 0.36 : 1.0)
        }
        .padding(8)
        .background(palette.chromePillFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(palette.chromePillBorder, lineWidth: 0.9)
        )
        .shadow(color: palette.pocketShadow, radius: 18, y: 10)
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private func dockActionButton(
        icon: String,
        title: String,
        tint: Color,
        fill: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(fill, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.36 : 1.0)
    }
}
