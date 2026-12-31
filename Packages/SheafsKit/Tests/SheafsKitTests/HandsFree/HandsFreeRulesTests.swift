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

struct HeadTiltDetectorTests {
    /// Feeds movements at the headphones' 25 readings a second, each `(degrees, about, seconds)` at a
    /// constant rate, and returns the turns it gave.
    private enum Axis { case side, up, turn }
    private func run(_ moves: [(Double, Axis, Double)], _ gesture: HeadGesture = .sidewaysTilt, rate: Double = 25) -> [PageTurnDirection] {
        var detector = HeadTiltDetector(gesture: gesture)
        var time = 100.0
        var turns: [PageTurnDirection] = []
        for (degrees, axis, seconds) in [(0, .side, 0.2)] + moves {
            let count = Int((seconds * rate).rounded())
            let speed = degrees / (Double(count) / rate)
            for _ in 0 ..< count {
                time += 1 / rate
                if let turn = detector.read(side: axis == .side ? speed : 0, up: axis == .up ? speed : 0,
                                            turn: axis == .turn ? speed : 0, at: time) { turns.append(turn) }
            }
        }
        return turns
    }

    @Test func rightIsNextAndLeftIsBack() {
        #expect(run([(22, .side, 0.3), (-22, .side, 0.3), (0, .side, 1)]) == [.next])
        #expect(run([(-22, .side, 0.3), (22, .side, 0.3), (0, .side, 1)]) == [.previous])
    }

    /// The head swings a little past level on its way back; that is not a tilt the other way.
    @Test func swingingPastLevelIsNotASecondTilt() {
        #expect(run([(24, .side, 0.3), (-42, .side, 0.4), (18, .side, 0.3), (0, .side, 1)]) == [.next])
    }

    @Test func twoTiltsAreTwoTurns() {
        let tilt: [(Double, Axis, Double)] = [(22, .side, 0.3), (-22, .side, 0.3), (0, .side, 0.6)]
        #expect(run(tilt + tilt) == [.next, .next])
    }

    @Test func readingMovementsTurnNothing() {
        #expect(run([(9, .side, 0.3), (-9, .side, 0.3), (0, .side, 1)]) == [], "a small lean")
        #expect(run([(30, .side, 0.5), (0, .side, 3), (-30, .side, 0.5), (0, .side, 3)]) == [], "settling on a pillow, and up again")
        #expect(run([(25, .up, 0.3), (-25, .up, 0.3), (0, .side, 1)]) == [], "a nod")
        #expect(run([(60, .turn, 0.4), (-60, .turn, 0.4), (0, .side, 1)]) == [], "a look around")
        #expect(run([(20, .side, 2), (-20, .side, 2), (0, .side, 1)]) == [], "a slow sway")
    }

    /// However the head rests is level: after settling to one side a tilt from there still counts.
    @Test func aTiltCountsFromWhereverTheHeadRests() {
        #expect(run([(40, .side, 0.6), (0, .side, 3), (22, .side, 0.3), (-22, .side, 0.3), (0, .side, 1)]) == [.next])
    }

    @Test func aRaisedChinIsNextAndATiltToEitherSideIsBack() {
        #expect(run([(13, .up, 0.3), (-13, .up, 0.3), (0, .side, 1)], .chinRaise) == [.next])
        #expect(run([(22, .side, 0.3), (-22, .side, 0.3), (0, .side, 1)], .chinRaise) == [.previous])
        #expect(run([(-22, .side, 0.3), (22, .side, 0.3), (0, .side, 1)], .chinRaise) == [.previous])
        let raise: [(Double, Axis, Double)] = [(13, .up, 0.3), (-13, .up, 0.3), (0, .side, 0.6)]
        #expect(run(raise + raise, .chinRaise) == [.next, .next])
        #expect(run([(16, .up, 0.3), (-30, .up, 0.4), (14, .up, 0.3), (0, .side, 1)], .chinRaise) == [.next], "swinging past level")
    }

    @Test func readingMovementsAreNotAChinRaise() {
        #expect(run([(-15, .up, 0.3), (15, .up, 0.3), (0, .side, 1)], .chinRaise) == [], "the chin down and back")
        #expect(run([(-15, .up, 0.25), (28, .up, 0.4), (-26, .up, 0.4), (13, .up, 0.25), (0, .side, 1)], .chinRaise) == [], "nodding yes")
        #expect(run([(-8, .up, 0.2), (20, .up, 0.3), (-16, .up, 0.3), (4, .up, 0.2), (0, .side, 1)], .chinRaise) == [], "a small nod")
        #expect(run([(6, .up, 0.3), (-6, .up, 0.3), (0, .side, 1)], .chinRaise) == [], "from the foot of a page to its top")
        #expect(run([(25, .up, 0.4), (0, .side, 2), (-25, .up, 0.4), (0, .side, 2)], .chinRaise) == [], "looking up at somebody, and back")
        #expect(run([(60, .turn, 0.4), (-60, .turn, 0.4), (0, .side, 1)], .chinRaise) == [], "a look around")
    }

    @Test func aGapInTheReadingsStartsOver() {
        var detector = HeadTiltDetector(gesture: .sidewaysTilt)
        _ = detector.read(side: 0, up: 0, turn: 0, at: 0)
        for i in 1 ... 8 { _ = detector.read(side: 70, up: 0, turn: 0, at: Double(i) * 0.04) }
        var turns: [PageTurnDirection] = []
        for i in 0 ..< 10 { if let turn = detector.read(side: -70, up: 0, turn: 0, at: 5 + Double(i) * 0.04) { turns.append(turn) } }
        #expect(turns == [])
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
