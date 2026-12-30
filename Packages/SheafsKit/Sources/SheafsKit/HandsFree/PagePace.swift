import Foundation

/// How long a page stays up when pages turn on a timer: by the words on it, so a chapter's
/// half-empty last page goes sooner than a full one, a spread takes twice a single page, and the pace
/// holds at any text size.
public enum PagePace {
    /// Words a minute.
    public static let range: ClosedRange<Double> = 80 ... 600
    public static let step = 10.0
    public static let standard = 220.0
    /// The least a page stays up (a title page, a blank one), and what a picture adds.
    public static let least: TimeInterval = 5
    public static let perPicture: TimeInterval = 6

    /// Words as a reader counts them, Chinese and Japanese included (they have no spaces).
    public static func words(in text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in count += 1 }
        return count
    }

    public static func seconds(words: Int, pictures: Int, wordsPerMinute: Double) -> TimeInterval {
        let pace = min(max(wordsPerMinute, range.lowerBound), range.upperBound)
        return max(least, Double(words) / pace * 60 + Double(pictures) * perPicture)
    }
}
