import CoreGraphics
import Testing
@testable import Sheafs

/// Where the selection's magnifier looks (`SelectionLoupe.point`): the line of the character being
/// selected, not wherever the finger strayed.
@MainActor
struct SelectionLoupeTests {
    let letter = CGRect(x: 100, y: 200, width: 10, height: 24)

    @Test func staysOnTheLineAndGlidesAlongIt() {
        // On a handle's knob, under the line: the line's middle, at the finger's own x.
        #expect(SelectionLoupe.point(finger: CGPoint(x: 103, y: 232), character: letter) == CGPoint(x: 103, y: 212))
        #expect(SelectionLoupe.point(finger: CGPoint(x: 108, y: 190), character: letter) == CGPoint(x: 108, y: 212))
    }

    @Test func doesNotFollowTheFingerIntoTheMargin() {
        #expect(SelectionLoupe.point(finger: CGPoint(x: 400, y: 212), character: letter) == CGPoint(x: 134, y: 212))
        #expect(SelectionLoupe.point(finger: CGPoint(x: 0, y: 212), character: letter) == CGPoint(x: 76, y: 212))
    }

    @Test func followsTheFingerDownAPicture() {
        let picture = CGRect(x: 50, y: 100, width: 300, height: 400)
        #expect(SelectionLoupe.point(finger: CGPoint(x: 200, y: 350), character: picture) == CGPoint(x: 200, y: 350))
        #expect(SelectionLoupe.point(finger: CGPoint(x: 200, y: 600), character: picture) == CGPoint(x: 200, y: 486))
    }

    @Test func fallsBackToTheFinger() {
        let finger = CGPoint(x: 12, y: 34)
        #expect(SelectionLoupe.point(finger: finger, character: nil) == finger)
        #expect(SelectionLoupe.point(finger: finger, character: .null) == finger)
    }
}
