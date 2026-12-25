import Foundation

/// A line of text recognised in a photo: what it says and where its baseline runs, in any units
/// that are the same across and down (pixels), y growing downwards.
public struct PhotoLine: Hashable, Sendable {
    public struct Point: Hashable, Sendable {
        public var x: Double, y: Double
        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    public var text: String
    /// The middles of the line's left and right ends.
    public var start: Point
    public var end: Point
    public var height: Double

    public init(text: String, start: Point, end: Point, height: Double) {
        self.text = text
        self.start = start
        self.end = end
        self.height = height
    }
}

/// Puts the lines of a photo in reading order: an open book's two pages (or a page's two columns)
/// apart, left to right, each from top to bottom. The photo may be taken at a slant.
public enum PageColumns {
    public static func columns(of lines: [PhotoLine]) -> [[String]] {
        let level = levelled(lines.filter { !$0.text.isEmpty })
        return split(level).map { ordered($0).map(\.text) }
    }

    private struct Line {
        var text: String
        var left: Double, right: Double, middle: Double, height: Double
    }

    /// The lines turned so that they run straight across, by the slant most of them share.
    private static func levelled(_ lines: [PhotoLine]) -> [Line] {
        // The longer lines know the slant; a page number's own is noise.
        let long = lines.sorted { length($0) > length($1) }.prefix(max(1, lines.count / 2))
        let angles = long.map { atan2($0.end.y - $0.start.y, $0.end.x - $0.start.x) }.sorted()
        let angle = angles.isEmpty ? 0 : angles[angles.count / 2]
        let (sine, cosine) = (sin(-angle), cos(-angle))
        return lines.map { line in
            let left = line.start.x * cosine - line.start.y * sine
            let right = line.end.x * cosine - line.end.y * sine
            let top = line.start.x * sine + line.start.y * cosine
            let bottom = line.end.x * sine + line.end.y * cosine
            return Line(text: line.text, left: min(left, right), right: max(left, right), middle: (top + bottom) / 2, height: line.height)
        }
    }

    private static func length(_ line: PhotoLine) -> Double {
        hypot(line.end.x - line.start.x, line.end.y - line.start.y)
    }

    /// Cuts at a gutter: a place across that hardly any line crosses, with lines enough either side
    /// of it, side by side and not one above the other.
    private static func split(_ lines: [Line]) -> [[Line]] {
        guard lines.count >= 6 else { return lines.isEmpty ? [] : [lines] }
        var best: (x: Double, crossing: Int, gap: Double)?
        for x in lines.map(\.right) {
            let left = lines.filter { $0.right <= x }, right = lines.filter { $0.left >= x }
            let crossing = lines.count - left.count - right.count
            guard left.count >= 3, right.count >= 3, crossing * 12 <= lines.count, beside(left, right),
                  let next = right.map(\.left).min() else { continue }
            if best == nil || crossing < best!.crossing || (crossing == best!.crossing && next - x > best!.gap) {
                best = (x, crossing, next - x)
            }
        }
        guard let best else { return [lines] }
        let cut = best.x + best.gap / 2
        return split(lines.filter { ($0.left + $0.right) / 2 < cut }) + split(lines.filter { ($0.left + $0.right) / 2 >= cut })
    }

    private static func beside(_ a: [Line], _ b: [Line]) -> Bool {
        let top = max(a.map(\.middle).min()!, b.map(\.middle).min()!)
        let bottom = min(a.map(\.middle).max()!, b.map(\.middle).max()!)
        return bottom > top
    }

    /// Top to bottom; pieces of one line (the recogniser breaks some at a wide space) left to right.
    private static func ordered(_ lines: [Line]) -> [Line] {
        var rows: [[Line]] = []
        for line in lines.sorted(by: { $0.middle < $1.middle }) {
            if let row = rows.last, let first = row.first, line.middle - first.middle < min(line.height, first.height) / 2,
               row.allSatisfy({ line.left >= $0.right || line.right <= $0.left }) {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        return rows.flatMap { $0.sorted { $0.left < $1.left } }
    }
}
