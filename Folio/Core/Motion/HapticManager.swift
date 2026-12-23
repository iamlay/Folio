import UIKit

@MainActor
enum HapticManager {
    static func cardTap() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.75)
    }

    static func cardFlip() {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.prepare()
        generator.impactOccurred(intensity: 0.65)
    }

    static func stampImpact() {
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        heavy.prepare()
        heavy.impactOccurred(intensity: 0.95)
    }

    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    static func copy() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.6)
    }

    static func printerWarmup() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.55)
    }

    static func printerStep(intensity: CGFloat = 0.34) {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }

    static func printerCutter() {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.prepare()
        generator.impactOccurred(intensity: 0.88)
    }

    static func printerTear() {
        let soft = UIImpactFeedbackGenerator(style: .soft)
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        soft.prepare()
        heavy.prepare()
        soft.impactOccurred(intensity: 0.65)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.045) {
            heavy.impactOccurred(intensity: 0.85)
        }
    }
}
