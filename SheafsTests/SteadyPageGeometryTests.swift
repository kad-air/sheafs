import Testing
import SwiftUI
@testable import Sheafs

/// Nothing but the display itself may move the text: not the bars coming and going. The cover-display
/// insets are the ones the iPhone Duo simulator logged while toggling the bars. (The status cluster
/// and Live Activities, which the system reports as occlusion regions, are not inputs at all any
/// more: only the cover camera's known spot is, `CoverCamera`.)
struct SteadyPageGeometryTests {
    static let cover = CGSize(width: 466, height: 678)
    static let coverCamera = CoverCamera.hole(window: cover, hasFold: false, orientation: .portrait)
    static let inner = CGSize(width: 951, height: 669)
    static let innerFold = CGRect(x: 475.5, y: 0, width: 0, height: 669)

    static func coverInput(top: CGFloat, bottom: CGFloat) -> PageLayout.Input {
        PageLayout.Input(size: cover, safeArea: EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 84),
                         division: nil, divisionIsActive: false, camera: coverCamera,
                         margins: .standard, fontSize: 19, allowSpread: true, fullBleed: true)
    }

    static func innerInput(top: CGFloat, bottom: CGFloat, foldActive: Bool = false) -> PageLayout.Input {
        PageLayout.Input(size: inner, safeArea: EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 84),
                         division: innerFold, divisionIsActive: foldActive, camera: nil,
                         margins: .standard, fontSize: 19, allowSpread: true, fullBleed: true)
    }

    /// Feeds inputs as the reader sees them and returns every layout it would have drawn.
    struct Replay {
        var geometry = SteadyPageGeometry()
        var layouts: [PageLayout] = []
        var now: TimeInterval = 100
        mutating func see(_ fresh: PageLayout.Input, barsVisible: Bool, after seconds: TimeInterval = 0.1) {
            now += seconds
            geometry.observe(fresh, barsVisible: barsVisible, now: now)
            layouts.append(PageLayout.compute(geometry.input(for: fresh)))
        }
    }

    @Test func togglingTheBarsOnTheCoverDisplayLeavesTheTextAlone() {
        var replay = Replay()
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        let reading = replay.layouts[0]
        #expect(reading.pageFrames == [CGRect(x: 0, y: 0, width: 466, height: 644)])
        // Long after opening: tap, the strip then the status bar arrive; tap, they leave in the other
        // order (this half-gone state laid the page 24 pt lower and repaginated it).
        replay.see(Self.coverInput(top: 0, bottom: 142.67), barsVisible: true, after: 10)
        replay.see(Self.coverInput(top: 24, bottom: 142.67), barsVisible: true)
        replay.see(Self.coverInput(top: 24, bottom: 34), barsVisible: false, after: 3)
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        for layout in replay.layouts { #expect(layout == reading) }
    }

    @Test func togglingTheBarsOnTheInnerDisplayLeavesTheSpreadAlone() {
        var replay = Replay()
        replay.see(Self.innerInput(top: 0, bottom: 20), barsVisible: false)
        let reading = replay.layouts[0]
        #expect(reading.isSpread)
        #expect(reading.textInsets.top == PageLayout.headerHeight)
        #expect(reading.camera == nil)
        replay.see(Self.innerInput(top: 24, bottom: 20), barsVisible: true, after: 10)
        replay.see(Self.innerInput(top: 0, bottom: 20), barsVisible: false, after: 3)
        for layout in replay.layouts { #expect(layout == reading) }
    }

    @Test func theCoverCameraIsStillAvoided() {
        var replay = Replay()
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        // The text starts 2 pt below the hole (29.33 + 37 + 2), as before.
        #expect(abs(replay.layouts[0].textInsets.top - 68.33) < 0.01)
        #expect(replay.layouts[0].camera == Self.coverCamera)
    }

    /// With the microphone on, the camera hole grows into a pill that covered the end of the first
    /// line: (399⅔, 25⅔) to (436⅔, 88) on a phone's screenshot.
    @Test func theTextKeepsClearOfTheMicrophonesPill() throws {
        let pill = try #require(CoverCamera.listening(window: Self.cover, hasFold: false, orientation: .portrait))
        let seen = CGRect(x: 399.67, y: 25.67, width: 37, height: 62.33)
        #expect(abs(pill.minX - seen.minX) < 0.01 && abs(pill.maxX - seen.maxX) < 0.01)
        #expect(abs(pill.minY - seen.minY) < 0.01 && abs(pill.maxY - seen.maxY) < 0.01)

        var replay = Replay()
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        // Voice is switched on long after opening, with the bars up: only the text's top may move,
        // the bars' safe areas must not be learned.
        var listening = Self.coverInput(top: 24, bottom: 142.67)
        listening.listeningCamera = pill
        replay.see(listening, barsVisible: true, after: 10)
        let before = replay.layouts[0], after = replay.layouts[1]
        #expect(after.pageFrames == before.pageFrames)
        #expect(abs(after.textInsets.top - 90) < 0.01)
        #expect(after.textInsets.bottom == before.textInsets.bottom)
        let lineHeight: CGFloat = 20
        let head = PageView.headFrame(bounds: after.pageFrames[0], textInsets: after.textInsets,
                                      lineHeight: lineHeight, camera: after.camera)
        #expect(!head.intersects(pill) && head.maxY <= after.textInsets.top)
        // Off again: exactly the page of before.
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        #expect(replay.layouts[2] == before)
    }

    /// Turned, the pill's place covers the hole and stays on the display; without a hole there is none.
    @Test func theMicrophonesPillTurnsWithTheCamera() throws {
        let wide = CGSize(width: Self.cover.height, height: Self.cover.width)
        for orientation in [UIInterfaceOrientation.landscapeLeft, .landscapeRight] {
            let hole = try #require(CoverCamera.hole(window: wide, hasFold: false, orientation: orientation))
            let pill = try #require(CoverCamera.listening(window: wide, hasFold: false, orientation: orientation))
            #expect(pill.contains(hole))
            #expect(CGRect(origin: .zero, size: wide).contains(pill))
        }
        #expect(CoverCamera.listening(window: Self.inner, hasFold: true, orientation: .landscapeRight) == nil)
    }

    @Test func foldingIntoBookPoseIsFollowedAtOnce() {
        var replay = Replay()
        replay.see(Self.innerInput(top: 0, bottom: 20), barsVisible: false)
        // Long after the flat geometry locked, book pose arrives with other insets: a new display
        // state, so they are taken at once (the lock would have held the flat bottom inset).
        replay.see(Self.innerInput(top: 0, bottom: 34, foldActive: true), barsVisible: false, after: 10)
        let flat = replay.layouts[0], book = replay.layouts[1]
        #expect(replay.geometry.reading?.safeArea.bottom == 34)
        // A spread runs to `spreadFootInset` above the bottom edge whatever the bottom inset (20 flat,
        // 34 in book pose), so the pages are the same height (they were 649 and 635).
        #expect(flat.pageFrames[0].height == 663)
        #expect(book.pageFrames[0].height == 663)
        // The gutter is the same 44 pt in both poses (`minimumFoldGutter`), so the measure and every
        // line break stay put; page edges land on whole points, rounded away from the fold.
        #expect(flat.pageFrames.map(\.minX) == [0, 498])
        #expect(book.pageFrames.map(\.minX) == [0, 498])
        #expect(flat.pageFrames.map(\.width) == book.pageFrames.map(\.width))
    }

    /// 🔴 The reader rebuilds the window's size from its own size and insets. With the bars up on the
    /// cover display (24 pt status bar, a 104⅔ pt strip) that sum is 677.9999999999999 in Double, not
    /// 678, and compared exactly it reads as a new display: the bars are dropped the moment a tap
    /// brings them up (the likely cause of the cover display's bars not coming up on the phone). The
    /// size is snapped to whole pixels, and only a change of a point or more is a new window.
    @Test func theBarsArrivingNeverReadAsANewWindow() {
        let top: CGFloat = 24, bottom: CGFloat = 314.0 / 3
        let content = CGSize(width: Self.cover.width - 84, height: Self.cover.height - (top + bottom))
        let insets = EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 84)
        // The arithmetic fact this guards against (else the test proves nothing).
        let unsnapped = content.height + insets.top + insets.bottom
        #expect(unsnapped != Self.cover.height)
        #expect(abs(unsnapped - Self.cover.height) < 1e-9)

        let window = PageLayout.windowSize(content: content, insets: insets, scale: 3)
        #expect(window == Self.cover)
        #expect(PageLayout.windowSize(content: CGSize(width: 382, height: 511.3333333333333),
                                      insets: EdgeInsets(top: 24, leading: 0, bottom: 142.66666666666663, trailing: 84),
                                      scale: 3) == Self.cover)

        var replay = Replay()
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false)
        let reading = replay.layouts[0]
        // Even unsnapped, or a pixel off, it is the same window: the bars stay and the text stays.
        for size in [window, CGSize(width: 466, height: unsnapped), CGSize(width: 466, height: 678 - 1.0 / 3)] {
            var fresh = Self.coverInput(top: top, bottom: bottom)
            fresh.size = size
            #expect(!replay.geometry.windowChanged(fresh), "size \(size)")
        }
        replay.see(Self.coverInput(top: top, bottom: bottom), barsVisible: true, after: 10)
        #expect(replay.layouts.last == reading)

        // A real new display with the bars up still drops them: unfolding, or turning the phone.
        #expect(replay.geometry.windowChanged(Self.innerInput(top: 24, bottom: 20)))
        var turned = Self.coverInput(top: 0, bottom: 21)
        turned.size = CGSize(width: Self.cover.height, height: Self.cover.width)
        #expect(replay.geometry.windowChanged(turned))
    }

    @Test func aNewDisplaySettlesWhileTheBarsLeaveThenLocks() {
        var replay = Replay()
        replay.see(Self.innerInput(top: 0, bottom: 20), barsVisible: false)
        // Fold to the cover display while the bars were up: the reader hides them, so the first
        // cover-display states still carry their insets for a moment.
        replay.see(Self.coverInput(top: 24, bottom: 142.67), barsVisible: false, after: 10)
        replay.see(Self.coverInput(top: 24, bottom: 34), barsVisible: false, after: 0.2)
        replay.see(Self.coverInput(top: 0, bottom: 34), barsVisible: false, after: 0.3)
        #expect(replay.layouts.last?.pageFrames == [CGRect(x: 0, y: 0, width: 466, height: 644)])
        // Locked from here on.
        replay.see(Self.coverInput(top: 24, bottom: 34), barsVisible: false, after: 5)
        #expect(replay.layouts.last?.pageFrames == [CGRect(x: 0, y: 0, width: 466, height: 644)])
    }
}
