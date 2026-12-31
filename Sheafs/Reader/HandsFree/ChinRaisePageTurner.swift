import CoreMotion
import Observation
import SheafsKit
import os

/// Turns to the next page when the chin goes up a little and straight back, read from the motion
/// sensors in AirPods (`ChinRaiseDetector` tells that from other movement). There is no going back.
@Observable
final class ChinRaisePageTurner {
    enum Status: Equatable {
        case off
        /// Started, but nothing has arrived: no AirPods in, or connected elsewhere.
        case waiting
        case reading
        case failed(String)
    }

    private(set) var status = Status.off

    @ObservationIgnored private let manager = CMHeadphoneMotionManager()
    @ObservationIgnored private var detector = ChinRaiseDetector()
    @ObservationIgnored private var onRaise: (() -> Void)?
    @ObservationIgnored private let log = Logger(subsystem: "io.sheafs.reader", category: "chin")

    static let denied = "Sheafs can’t read head movement. You can allow Motion & Fitness in the Settings app."
    static var isDenied: Bool {
        let status = CMHeadphoneMotionManager.authorizationStatus()
        return status == .denied || status == .restricted
    }

    func start(onRaise: @escaping () -> Void) {
        guard self.onRaise == nil else { return }
        guard manager.isDeviceMotionAvailable else {
            set(.failed("This device can’t read head movement from AirPods."))
            return
        }
        guard !Self.isDenied else {
            set(.failed(Self.denied))
            return
        }
        self.onRaise = onRaise
        detector = ChinRaiseDetector()
        set(.waiting)
        // Asks for permission the first time.
        manager.startDeviceMotionUpdates(to: .main) { @Sendable [weak self] motion, _ in
            let reading = motion.map { (rate: $0.rotationRate, time: $0.timestamp) }
            MainActor.assumeIsolated { self?.read(reading) }
        }
    }

    func stop() {
        guard status != .off else { return }
        manager.stopDeviceMotionUpdates()
        onRaise = nil
        set(.off)
    }

    private func read(_ reading: (rate: CMRotationRate, time: TimeInterval)?) {
        guard onRaise != nil else { return }
        guard let reading else {
            if Self.isDenied {
                manager.stopDeviceMotionUpdates()
                onRaise = nil
                set(.failed(Self.denied))
            }
            return
        }
        if status != .reading { set(.reading) }
        // The headphones' axes: x ear to ear, y out of the face, z up through the crown. Turning about
        // x from the face towards the crown is positive: the chin going up.
        let degrees = 180 / Double.pi
        guard detector.read(up: reading.rate.x * degrees, side: reading.rate.y * degrees,
                            turn: reading.rate.z * degrees, at: reading.time) else { return }
        note("chin raised")
        onRaise?()
    }

    private func set(_ new: Status) {
        status = new
        note("\(new)")
    }

    private func note(_ line: String) {
        print("[chin] \(line)")
        log.notice("\(line, privacy: .public)")
    }
}
