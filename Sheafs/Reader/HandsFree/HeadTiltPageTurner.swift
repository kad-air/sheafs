import CoreMotion
import Observation
import SheafsKit
import os

/// Turns pages with a quick movement of the head and back, read from the motion sensors in AirPods:
/// a raised chin, or a tilt to one side (`HeadGesture`; `HeadTiltDetector` tells one from other movement).
@Observable
final class HeadTiltPageTurner {
    enum Status: Equatable {
        case off
        /// Started, but nothing has arrived: no AirPods in, or connected elsewhere.
        case waiting
        case reading
        case failed(String)
    }

    private(set) var status = Status.off

    @ObservationIgnored private let manager = CMHeadphoneMotionManager()
    @ObservationIgnored private var detector = HeadTiltDetector(gesture: .chinRaise)
    @ObservationIgnored private var onTurn: ((PageTurnDirection) -> Void)?
    @ObservationIgnored private let log = Logger(subsystem: "io.sheafs.reader", category: "tilt")

    static let denied = "Sheafs can’t read head movement. You can allow Motion & Fitness in the Settings app."
    static var isDenied: Bool {
        let status = CMHeadphoneMotionManager.authorizationStatus()
        return status == .denied || status == .restricted
    }

    func start(_ gesture: HeadGesture, onTurn: @escaping (PageTurnDirection) -> Void) {
        guard self.onTurn == nil else { return }
        guard manager.isDeviceMotionAvailable else {
            set(.failed("This device can’t read head movement from AirPods."))
            return
        }
        guard !Self.isDenied else {
            set(.failed(Self.denied))
            return
        }
        self.onTurn = onTurn
        detector = HeadTiltDetector(gesture: gesture)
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
        onTurn = nil
        set(.off)
    }

    private func read(_ reading: (rate: CMRotationRate, time: TimeInterval)?) {
        guard onTurn != nil else { return }
        guard let reading else {
            if Self.isDenied {
                manager.stopDeviceMotionUpdates()
                onTurn = nil
                set(.failed(Self.denied))
            }
            return
        }
        if status != .reading { set(.reading) }
        // The headphones' axes: x ear to ear, y out of the face, z up through the crown. Turning about
        // y from up towards the right ear is positive, a tilt to the right; about x from the face towards
        // the crown is positive, the chin going up.
        let degrees = 180 / Double.pi
        guard let turn = detector.read(side: reading.rate.y * degrees, up: reading.rate.x * degrees,
                                       turn: reading.rate.z * degrees, at: reading.time) else { return }
        note("head moved: \(turn)")
        onTurn?(turn)
    }

    private func set(_ new: Status) {
        status = new
        note("\(new)")
    }

    private func note(_ line: String) {
        print("[tilt] \(line)")
        log.notice("\(line, privacy: .public)")
    }
}
