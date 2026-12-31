import Foundation

/// Tells a raised chin, a little up and straight back down, from the movements of somebody reading,
/// from headphones' rotation rate.
///
/// It works from the RATE, summed up over the last few seconds, not from the attitude: lying in
/// bed the head's pitch is near 90°, where the attitude's angles flip about. Summing with a slow
/// leak also means there is no "upright" to calibrate: however the head rests is level.
public struct ChinRaiseDetector: Sendable {
    /// This is for every page, so the least that still stands out from reading.
    private var chin = HeadSwing(threshold: 10, leaves: 5, returns: 3.5)

    public init() {}

    /// One reading: degrees a second about the axis ear to ear (`up`, positive as the chin rises), out
    /// of the face (`side`) and up through the crown (`turn`). Returns whether a raise just ended.
    public mutating func read(up: Double, side: Double, turn: Double, at time: TimeInterval) -> Bool {
        // A nod starts with the chin going DOWN: it ends as a swing the other way, and its way up
        // falls in the rest after it.
        chin.read(up, others: (side, turn), at: time) == .positive
    }
}

/// Finds a quick swing about one axis: away from level and straight back.
///
/// A swing counts when it comes BACK: past `threshold`, within `longest` seconds, and more about
/// this axis than about the others. Settling into the pillow or looking up at somebody doesn't come
/// back, and a look around turns more than it swings.
struct HeadSwing: Sendable {
    enum Way: Sendable { case positive, negative }

    /// Degrees the head must reach.
    let threshold: Double
    /// The head has left level past `leaves` and is back inside `returns` (degrees).
    let leaves: Double
    let returns: Double
    /// Out and back again, in seconds.
    static let shortest = 0.15
    static let longest = 1.3
    /// After any movement that came back, the swing past level isn't the start of another.
    static let rest = 0.4
    /// How fast the sum forgets (seconds).
    static let leak = 4.0

    /// Degrees from level, about this axis and the two others.
    private var main = 0.0
    private var others = (0.0, 0.0)
    private var last: TimeInterval?
    private var leftAt: TimeInterval?
    private var peak = 0.0
    private var peakOther = 0.0
    private var restsUntil = -Double.infinity

    init(threshold: Double, leaves: Double, returns: Double) {
        self.threshold = threshold
        self.leaves = leaves
        self.returns = returns
    }

    /// One reading, degrees a second. Returns which way a swing that just ended went.
    mutating func read(_ rate: Double, others otherRates: (Double, Double), at time: TimeInterval) -> Way? {
        guard let last, time > last, time - last < 0.5 else {
            // The first reading, or the first after a gap: what happened meanwhile is unknown.
            level()
            self.last = time
            return nil
        }
        let step = time - last
        self.last = time
        let kept = exp(-step / Self.leak)
        main = main * kept + rate * step
        others = (others.0 * kept + otherRates.0 * step, others.1 * kept + otherRates.1 * step)
        let other = (others.0 * others.0 + others.1 * others.1).squareRoot()

        guard let leftAt else {
            if abs(main) >= leaves {
                self.leftAt = time
                peak = main
                peakOther = other
            }
            return nil
        }
        if abs(main) > abs(peak) { peak = main }
        peakOther = max(peakOther, other)
        let took = time - leftAt
        if took > Self.longest {
            // It stayed there: that is how the head rests now.
            level()
            return nil
        }
        // Back to level, or straight through it to the other side.
        guard abs(main) <= returns || (main > 0) != (peak > 0) else { return nil }
        let isSwing = abs(peak) >= threshold && took >= Self.shortest && peakOther < abs(peak) && leftAt >= restsUntil
        let way: Way = peak > 0 ? .positive : .negative
        // Not level yet, only nearly: the sum stays, or the next swing would start those degrees short.
        self.leftAt = nil
        restsUntil = time + Self.rest
        return isSwing ? way : nil
    }

    private mutating func level() {
        main = 0
        others = (0, 0)
        leftAt = nil
        peak = 0
        peakOther = 0
    }
}
