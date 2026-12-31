import Foundation
import Testing
@testable import SheafsKit

struct SpokenPageTurnsTests {
    @Test(arguments: [
        ("next", [PageTurnDirection.next]), ("Next.", [.next]), ("page", [.next]), ("Next page.", [.next]), ("Turn the page", [.next]),
        ("back", [.previous]), ("Go back!", [.previous]), ("previous page", [.previous]), ("page back", [.previous]),
        ("next, next", [.next, .next]), ("Next page. Back.", [.next, .previous]),
        ("", []), ("…", []), ("the next day", []), ("next Tuesday", []), ("I'll be back", []), ("what page are you on", []),
        ("text", []), ("nextpage", []),
    ])
    func whatIsSaid(text: String, turns: [PageTurnDirection]) {
        #expect(SpokenPageTurns.turns(in: text) == turns)
    }

    /// One "next page" reported four times is one turn, made once the words stand still.
    @Test func anUtteranceReportedOverAndOverTurnsOnce() {
        var spoken = SpokenPageTurns()
        #expect(spoken.hear("next", from: 1, to: 1.3, isFinal: false, at: 10.0) == [])
        #expect(spoken.hear("next page", from: 1, to: 1.6, isFinal: false, at: 10.2) == [])
        #expect(spoken.settled(at: 10.4) == [], "the words changed 0.2 s ago")
        #expect(spoken.settled(at: 10.2 + SpokenPageTurns.settle) == [.next])
        #expect(spoken.hear("next page", from: 1, to: 1.7, isFinal: false, at: 10.8) == [])
        #expect(spoken.hear("Next page.", from: 1, to: 1.7, isFinal: true, at: 11.5) == [])
        #expect(spoken.settled(at: 20) == [])
    }

    @Test func aFinalResultNeedsNoWait() {
        var spoken = SpokenPageTurns()
        #expect(spoken.hear("Back", from: 0, to: 0.4, isFinal: true, at: 1) == [.previous])
        #expect(spoken.hear("Back", from: 2, to: 2.4, isFinal: true, at: 3) == [.previous], "a new utterance is a new command")
    }

    /// "Next" on its way to "next Tuesday" turns nothing. The dictation model reports the second word
    /// 0.53 s after the first (measured on a recording of just that).
    @Test func wordsStillBeingSaidAreNotACommand() {
        var spoken = SpokenPageTurns()
        #expect(spoken.hear("next", from: 1, to: 1.3, isFinal: false, at: 10.0) == [])
        #expect(spoken.settled(at: 10.52) == [], "the rest is still on its way")
        #expect(spoken.hear("next Tuesday", from: 1, to: 1.8, isFinal: false, at: 10.53) == [])
        #expect(spoken.settled(at: 12) == [])
        #expect(spoken.hear("Next Tuesday.", from: 1, to: 1.8, isFinal: true, at: 13) == [])
    }

    /// Said again before the recogniser closed the utterance: only the new command is given.
    @Test func aSecondCommandInTheSameUtteranceIsOneMoreTurn() {
        var spoken = SpokenPageTurns()
        _ = spoken.hear("next", from: 1, to: 1.3, isFinal: false, at: 10)
        #expect(spoken.settled(at: 10 + SpokenPageTurns.settle) == [.next])
        _ = spoken.hear("next next", from: 1, to: 2.6, isFinal: false, at: 11.3)
        #expect(spoken.settled(at: 11.3 + SpokenPageTurns.settle) == [.next])
        #expect(spoken.hear("Next. Next.", from: 1, to: 2.6, isFinal: true, at: 12) == [])
    }

    /// A recogniser that starts a new range without closing the old one starts a new utterance.
    @Test func aLaterRangeIsANewUtterance() {
        var spoken = SpokenPageTurns()
        _ = spoken.hear("next", from: 1, to: 1.3, isFinal: false, at: 10)
        #expect(spoken.settled(at: 10 + SpokenPageTurns.settle) == [.next])
        _ = spoken.hear("next", from: 4, to: 4.3, isFinal: false, at: 13)
        #expect(spoken.settled(at: 13 + SpokenPageTurns.settle) == [.next])
    }
}

struct ChinRaiseDetectorTests {
    private enum Axis { case up, side, turn }

    /// Feeds movements at the headphones' 25 readings a second, each `(degrees, about, seconds)` at a
    /// constant rate, and returns how many raises it counted.
    private func raises(_ moves: [(Double, Axis, Double)], rate: Double = 25) -> Int {
        var detector = ChinRaiseDetector()
        var time = 100.0
        var raises = 0
        for (degrees, axis, seconds) in [(0, .up, 0.2)] + moves {
            let count = Int((seconds * rate).rounded())
            let speed = degrees / (Double(count) / rate)
            for _ in 0 ..< count {
                time += 1 / rate
                if detector.read(up: axis == .up ? speed : 0, side: axis == .side ? speed : 0,
                                 turn: axis == .turn ? speed : 0, at: time) { raises += 1 }
            }
        }
        return raises
    }

    @Test func everyRaisedChinCountsOnce() {
        let raise: [(Double, Axis, Double)] = [(13, .up, 0.3), (-13, .up, 0.3), (0, .up, 0.6)]
        #expect(raises(raise) == 1)
        #expect(raises(raise + raise + raise) == 3)
        #expect(raises([(16, .up, 0.3), (-30, .up, 0.4), (14, .up, 0.3), (0, .up, 1)]) == 1, "swinging past level")
    }

    /// However the head rests is level: after leaning back a raise from there still counts.
    @Test func aRaiseCountsFromWhereverTheHeadRests() {
        #expect(raises([(40, .up, 0.6), (0, .up, 3), (13, .up, 0.3), (-13, .up, 0.3), (0, .up, 1)]) == 1)
    }

    @Test func readingMovementsAreNotARaise() {
        #expect(raises([(-15, .up, 0.3), (15, .up, 0.3), (0, .up, 1)]) == 0, "the chin down and back")
        #expect(raises([(-15, .up, 0.25), (28, .up, 0.4), (-26, .up, 0.4), (13, .up, 0.25), (0, .up, 1)]) == 0, "nodding yes")
        #expect(raises([(-8, .up, 0.2), (20, .up, 0.3), (-16, .up, 0.3), (4, .up, 0.2), (0, .up, 1)]) == 0, "a small nod")
        #expect(raises([(6, .up, 0.3), (-6, .up, 0.3), (0, .up, 1)]) == 0, "from the foot of a page to its top")
        #expect(raises([(25, .up, 0.4), (0, .up, 2), (-25, .up, 0.4), (0, .up, 2)]) == 0, "looking up at somebody, and back")
        #expect(raises([(12, .up, 2), (-12, .up, 2), (0, .up, 1)]) == 0, "a slow sway")
        #expect(raises([(60, .turn, 0.4), (-60, .turn, 0.4), (0, .up, 1)]) == 0, "a look around")
        #expect(raises([(22, .side, 0.3), (-22, .side, 0.3), (0, .up, 1)]) == 0, "a tilt to the right")
        #expect(raises([(-22, .side, 0.3), (22, .side, 0.3), (0, .up, 1)]) == 0, "a tilt to the left")
    }

    @Test func aGapInTheReadingsStartsOver() {
        var detector = ChinRaiseDetector()
        _ = detector.read(up: 0, side: 0, turn: 0, at: 0)
        for i in 1 ... 8 { _ = detector.read(up: 45, side: 0, turn: 0, at: Double(i) * 0.04) }
        var raises = 0
        for i in 0 ..< 10 where detector.read(up: -45, side: 0, turn: 0, at: 5 + Double(i) * 0.04) { raises += 1 }
        #expect(raises == 0)
    }
}

struct PagePaceTests {
    @Test func aPageStaysUpForItsWords() {
        #expect(PagePace.seconds(words: 220, pictures: 0, wordsPerMinute: 220) == 60)
        #expect(PagePace.seconds(words: 440, pictures: 0, wordsPerMinute: 220) == 120)
        #expect(PagePace.seconds(words: 220, pictures: 1, wordsPerMinute: 220) == 66)
    }

    @Test func aBlankPageStillStaysAMomentAndTheSpeedIsKeptInRange() {
        #expect(PagePace.seconds(words: 0, pictures: 0, wordsPerMinute: 220) == PagePace.least)
        #expect(PagePace.seconds(words: 600, pictures: 0, wordsPerMinute: 0) == 450, "80 words a minute at the slowest")
    }

    @Test func wordsAreCountedAsAReaderWould() {
        #expect(PagePace.words(in: "It is a truth universally acknowledged,\nthat a single man") == 10)
        #expect(PagePace.words(in: "") == 0)
        #expect(PagePace.words(in: "\u{FFFC}\n") == 0)
    }
}
