import Foundation

/// Which way a hands-free command turns the page.
public enum PageTurnDirection: Sendable, Equatable {
    case next, previous

    public var reversed: PageTurnDirection { self == .next ? .previous : .next }
}

/// Reads page-turn commands ("next", "page", "next page", "back"…) out of a live transcription.
///
/// A recogniser reports one utterance several times while it makes up its mind ("next", "next
/// page", then a final "Next page."), so two rules keep that from turning pages it shouldn't:
/// - the utterance must be NOTHING BUT commands. "The next day" or "turn it off, I'll be back"
///   said to somebody in the room is talk, and a command missed is better than a page lost;
/// - a tentative transcription counts only once it has stood unchanged for `settle` seconds, so
///   the "next" of "next Tuesday" is not acted on while the rest is still being said.
/// Each command in an utterance is given once however often it is reported ("next … next" said
/// before the recogniser closes the utterance is two turns, not three).
public struct SpokenPageTurns: Sendable {
    /// How long tentative words must stand unchanged. Measured: the second word of "next Tuesday" or
    /// "page twelve" is reported 0.53 s after the first, and 0.35 turned the page on both.
    public static let settle: TimeInterval = 0.65

    /// Longest first: "next page" is one command, not "next" and then "page".
    private static let phrases: [(words: [String], turn: PageTurnDirection)] = [
        (["turn", "the", "page"], .next), (["turn", "page"], .next), (["next", "page"], .next), (["page", "forward"], .next),
        (["go", "forward"], .next),
        (["previous", "page"], .previous), (["page", "back"], .previous), (["go", "back"], .previous),
        (["next"], .next), (["page"], .next), (["forward"], .next),
        (["back"], .previous), (["previous"], .previous),
    ]

    /// The words and phrases to bias a recogniser towards.
    public static var vocabulary: [String] { phrases.map { $0.words.joined(separator: " ") } }

    private var words: [String] = []
    private var changedAt: TimeInterval = 0
    /// Where the utterance ends so far, in the audio's time.
    private var end: TimeInterval = 0
    /// Commands of this utterance already given.
    private var given = 0
    private var isOver = true

    public init() {}

    /// The turns `text` asks for, in order; empty when it says anything else as well.
    public static func turns(in text: String) -> [PageTurnDirection] { turns(of: split(text)) }

    /// A transcription of the audio between `start` and `end` (seconds): replaces what was heard of
    /// that utterance before. Returns the turns to make now.
    public mutating func hear(_ text: String, from start: TimeInterval, to end: TimeInterval, isFinal: Bool,
                              at now: TimeInterval) -> [PageTurnDirection] {
        if isOver || start >= self.end {
            words = []
            given = 0
            isOver = false
            changedAt = now
        }
        self.end = max(end, start)
        let new = Self.split(text)
        if new != words {
            words = new
            changedAt = now
        }
        guard isFinal else { return settled(at: now) }
        isOver = true
        return take()
    }

    /// The turns that are due once nothing has changed for `settle` seconds; call it that long
    /// after `hear`.
    public mutating func settled(at now: TimeInterval) -> [PageTurnDirection] {
        // A hair under, so a timer set for exactly `settle` never finds itself early.
        guard !isOver, now - changedAt >= Self.settle - 0.01 else { return [] }
        return take()
    }

    private mutating func take() -> [PageTurnDirection] {
        let due = Array(Self.turns(of: words).dropFirst(given))
        given += due.count
        return due
    }

    private static func split(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "’" }.map(String.init)
    }

    private static func turns(of words: [String]) -> [PageTurnDirection] {
        var turns: [PageTurnDirection] = []
        var rest = words[...]
        while !rest.isEmpty {
            guard let phrase = phrases.first(where: { rest.starts(with: $0.words) }) else { return [] }
            turns.append(phrase.turn)
            rest = rest.dropFirst(phrase.words.count)
        }
        return turns
    }
}
