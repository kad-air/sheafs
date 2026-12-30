import Foundation

/// Tells a deliberate sideways tilt of the head (ear towards the shoulder and straight back) from
/// the movements of somebody reading, from headphones' rotation rate.
///
/// It works from the RATE, summed up over the last few seconds, not from the attitude: lying in
/// bed the head's pitch is near 90°, where the attitude's angles flip about. Summing with a slow
/// leak also means there is no "upright" to calibrate: however the head rests is level.
///
/// A tilt counts when it comes BACK: past `threshold`, within `longest` seconds, and more sideways
/// than anything else. Settling into the pillow doesn't come back, a look around turns more than
/// it tilts, and a nod isn't sideways.
public struct HeadTiltDetector: Sendable {
    /// Degrees the head must reach.
    public static let threshold = 15.0
    /// Out to the side and back again, in seconds.
    public static let shortest = 0.15
    public static let longest = 1.3
    /// The head has left level past `leaves` and is back inside `returns` (degrees).
    static let leaves = 7.0
    static let returns = 5.0
    /// After a tilt, the swing past level on the way back isn't the start of another one.
    static let rest = 0.4
    /// How fast the sum forgets (seconds).
    static let leak = 4.0

    /// Degrees from level: `side` positive to the right; `up` and `turn` about the other two axes.
    private var side = 0.0, up = 0.0, turn = 0.0
    private var last: TimeInterval?
    private var leftAt: TimeInterval?
    private var peakSide = 0.0
    private var peakOther = 0.0
    private var restsUntil = -Double.infinity

    public init() {}

    /// One reading: degrees a second about the axis out of the face (`side`, positive as the head
    /// tilts right), ear to ear (`up`) and up through the crown (`turn`). Returns the turn a tilt that just
    /// ended asks for: right is next, left is back.
    public mutating func read(side sideRate: Double, up upRate: Double, turn turnRate: Double,
                              at time: TimeInterval) -> PageTurnDirection? {
        guard let last, time > last, time - last < 0.5 else {
            // The first reading, or the first after a gap: what happened meanwhile is unknown.
            level()
            self.last = time
            return nil
        }
        let step = time - last
        self.last = time
        let kept = exp(-step / Self.leak)
        side = side * kept + sideRate * step
        up = up * kept + upRate * step
        turn = turn * kept + turnRate * step
        let other = (up * up + turn * turn).squareRoot()

        guard let leftAt else {
            if abs(side) >= Self.leaves {
                self.leftAt = time
                peakSide = side
                peakOther = other
            }
            return nil
        }
        if abs(side) > abs(peakSide) { peakSide = side }
        peakOther = max(peakOther, other)
        let took = time - leftAt
        if took > Self.longest {
            // It stayed there: that is how the head rests now.
            level()
            return nil
        }
        // Back to level, or straight through it to the other side.
        guard abs(side) <= Self.returns || (side > 0) != (peakSide > 0) else { return nil }
        let isTilt = abs(peakSide) >= Self.threshold && took >= Self.shortest && peakOther < abs(peakSide)
            && leftAt >= restsUntil
        let direction: PageTurnDirection = peakSide > 0 ? .next : .previous
        level()
        guard isTilt else { return nil }
        restsUntil = time + Self.rest
        return direction
    }

    private mutating func level() {
        side = 0
        up = 0
        turn = 0
        leftAt = nil
        peakSide = 0
        peakOther = 0
    }
}
