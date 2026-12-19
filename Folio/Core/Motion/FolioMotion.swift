import SwiftUI

enum FolioMotion {
    static let deckSpring = Animation.spring(response: 0.44, dampingFraction: 0.82, blendDuration: 0.12)
    static let heroSpring = Animation.spring(response: 0.48, dampingFraction: 0.84, blendDuration: 0.15)
    static let flipSpring = Animation.spring(response: 0.52, dampingFraction: 0.78)
    static let stampSpring = Animation.spring(response: 0.28, dampingFraction: 0.58)
}

/// Reusable metallic / glass specular sheen overlay driven by device tilt or drag offset.
struct SpecularSheenView: View {
    var tiltX: Double
    var tiltY: Double
    var cornerRadius: CGFloat = 24
    var intensity: Double = 0.24

    var body: some View {
        let startX = 0.15 + tiltX * 0.42
        let startY = 0.05 + tiltY * 0.32
        let endX = 0.85 + tiltX * 0.42
        let endY = 0.95 + tiltY * 0.32

        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .white.opacity(intensity * 0.35), location: 0.32),
                        .init(color: .white.opacity(intensity), location: 0.48),
                        .init(color: .white.opacity(intensity * 0.28), location: 0.64),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: UnitPoint(x: startX, y: startY),
                    endPoint: UnitPoint(x: endX, y: endY)
                )
            )
            .blendMode(.overlay)
            .allowsHitTesting(false)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.42),
                                .white.opacity(0.10),
                                .white.opacity(0.26)
                            ],
                            startPoint: UnitPoint(x: max(0, min(1, 0.5 - tiltX * 0.5)), y: 0),
                            endPoint: UnitPoint(x: max(0, min(1, 0.5 + tiltX * 0.5)), y: 1)
                        ),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            )
    }
}

/// Isolates `@Observable` `MotionManager` tracking to just the specular highlight overlay
/// so parent card layouts never re-evaluate on tilt updates.
struct MotionSpecularSheenView: View {
    var motion: MotionManager?
    var fallbackTiltX: Double = 0
    var fallbackTiltY: Double = 0
    var cornerRadius: CGFloat = 24
    var intensity: Double = 0.24

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let effectiveX = reduceMotion ? 0 : (motion?.tiltX ?? fallbackTiltX)
        let effectiveY = reduceMotion ? 0 : (motion?.tiltY ?? fallbackTiltY)
        SpecularSheenView(
            tiltX: effectiveX,
            tiltY: effectiveY,
            cornerRadius: cornerRadius,
            intensity: intensity
        )
    }
}

/// Isolates `@Observable` `MotionManager` tracking to just the ambient glass orb on gift cards.
struct MotionAmbientOrbView: View {
    var motion: MotionManager?
    var fallbackTiltX: Double = 0
    var fallbackTiltY: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let effectiveX = reduceMotion ? 0 : (motion?.tiltX ?? fallbackTiltX)
        let effectiveY = reduceMotion ? 0 : (motion?.tiltY ?? fallbackTiltY)
        Circle()
            .fill(
                RadialGradient(
                    colors: [.white.opacity(0.24), .clear],
                    center: .center,
                    startRadius: 8,
                    endRadius: 150
                )
            )
            .frame(width: 220, height: 220)
            .offset(x: 90 + effectiveX * 26, y: -55 + effectiveY * 22)
            .allowsHitTesting(false)
    }
}

/// Applies subtle 3D gyroscopic tilt without triggering body re-evaluation in the parent view.
struct MotionTiltModifier: ViewModifier {
    var motion: MotionManager
    var enabled: Bool = true
    var maxYaw: Double = 5.0
    var maxPitch: Double = 4.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let active = enabled && !reduceMotion
        content
            .rotation3DEffect(
                .degrees(active ? motion.tiltX * maxYaw : 0),
                axis: (x: 0, y: 1, z: 0)
            )
            .rotation3DEffect(
                .degrees(active ? -motion.tiltY * maxPitch : 0),
                axis: (x: 1, y: 0, z: 0)
            )
    }
}
