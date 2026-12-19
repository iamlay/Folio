import CoreMotion
import SwiftUI

@Observable
final class MotionManager {
    static let shared = MotionManager()

    var tiltX: Double = 0 // -1 ... 1
    var tiltY: Double = 0 // -1 ... 1

    @ObservationIgnored private let engine = MotionSensorEngine()
    @ObservationIgnored private var activeTokens: Set<UUID> = []
    @ObservationIgnored private var generation: UInt64 = 0

    private init() {}

    @discardableResult
    func beginUpdates() -> UUID {
        let token = UUID()
        let wasEmpty = activeTokens.isEmpty
        activeTokens.insert(token)

        if wasEmpty {
            generation &+= 1
            let currentGen = generation
            engine.start { [weak self] nextX, nextY in
                DispatchQueue.main.async {
                    guard let self, self.generation == currentGen else { return }
                    self.tiltX = nextX
                    self.tiltY = nextY
                }
            }
        }
        return token
    }

    func endUpdates(_ token: UUID) {
        guard activeTokens.remove(token) != nil else { return }
        guard activeTokens.isEmpty else { return }

        generation &+= 1
        tiltX = 0
        tiltY = 0
        engine.stop()
    }
}

/// Encapsulates the single app-wide `CMMotionManager` and executes all sensor IPC,
/// filtering, and start/stop calls off the main thread on a serial queue.
private final class MotionSensorEngine {
    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.iamlay.folio.motion"
        q.maxConcurrentOperationCount = 1
        q.qualityOfService = .userInteractive
        return q
    }()

    private var isRunning = false
    private var smoothedX: Double = 0
    private var smoothedY: Double = 0
    private var lastPublishedX: Double = 0
    private var lastPublishedY: Double = 0

    private static let publishThreshold: Double = 0.004

    deinit {
        manager.stopDeviceMotionUpdates()
    }

    func start(onUpdate: @escaping (Double, Double) -> Void) {
        queue.addOperation { [weak self] in
            guard let self, !self.isRunning, self.manager.isDeviceMotionAvailable else { return }
            self.isRunning = true
            self.smoothedX = 0
            self.smoothedY = 0
            self.lastPublishedX = 0
            self.lastPublishedY = 0
            self.manager.deviceMotionUpdateInterval = 1.0 / 30.0
            self.manager.startDeviceMotionUpdates(to: self.queue) { [weak self] data, _ in
                guard let self, self.isRunning, let attitude = data?.attitude else { return }
                let clampedX = max(-1, min(1, attitude.roll / 0.55))
                let clampedY = max(-1, min(1, (attitude.pitch - 0.5) / 0.55))
                self.smoothedX = self.smoothedX * 0.78 + clampedX * 0.22
                self.smoothedY = self.smoothedY * 0.78 + clampedY * 0.22

                let nextX = self.smoothedX
                let nextY = self.smoothedY
                guard abs(nextX - self.lastPublishedX) > Self.publishThreshold ||
                      abs(nextY - self.lastPublishedY) > Self.publishThreshold else {
                    return
                }

                self.lastPublishedX = nextX
                self.lastPublishedY = nextY
                onUpdate(nextX, nextY)
            }
        }
    }

    func stop() {
        queue.addOperation { [weak self] in
            guard let self, self.isRunning else { return }
            self.isRunning = false
            self.manager.stopDeviceMotionUpdates()
            self.smoothedX = 0
            self.smoothedY = 0
            self.lastPublishedX = 0
            self.lastPublishedY = 0
        }
    }
}
