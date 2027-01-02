import Testing
import Foundation
import UIKit
import SwiftUI
@testable import Sheafs

/// The reader's orientation setting (`ReaderSettings.orientation`, `OrientationLock`,
/// `HeldOrientation`). Where the scene stands outside the choice (iPad full screen, the Duo's inner
/// display), the reader turns its own layout; these pin that turned layout against what the SYSTEM
/// reports in the orientation the reader pretends to stand in, read off the Duo simulator's
/// `[layout]` lines, not worked out with the code under test:
///   inner display, interface landscape (the spread, 951 × 669): division (455.5, 0, 40, 669),
///     pages (0, 0, 453, 663) and (498, 0, 453, 663) with the safe area (0, 0, 34, 84)
///   inner display, interface portrait or upside down (669 × 951): division (0, 455.5, 669, 40)
///   cover display (466 × 678): camera (399.67, 29.33, 37 × 37) in portrait, the TOP LEFT in
///     landscape-right (hinge down; seen on the phone, `CoverCamera`)
@MainActor
struct OrientationTests {
    static let spreadWindow = CGSize(width: 951, height: 669)
    static let spreadHinge = CGRect(x: 455.5, y: 0, width: 40, height: 669)
    static let tallWindow = CGSize(width: 669, height: 951)
    static let tallHinge = CGRect(x: 0, y: 455.5, width: 669, height: 40)
    static let cover = CGSize(width: 466, height: 678)

    // MARK: The setting

    /// 🔴 Existing installs keep today's behaviour: settings saved before the setting (no key) follow
    /// the device, the old `"landscape"` value migrates to 90° clockwise (`landscapeRight`), and an
    /// unknown value a later build adds falls back to Follow Device without failing the whole decode.
    @Test func settingsFromBeforeFollowTheDevice() throws {
        let old = #"{"theme":"sepia","font":"georgia","fontSize":22,"lineHeight":1.5,"margin":30,"justified":true,"hyphenate":false,"paragraphStyle":"spaced","keepScreenAwake":false,"tapToTurn":true,"sideMargin":30,"gutter":30,"verticalMargin":36}"#
        let stored = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(old.utf8))
        #expect(stored.orientation == nil)
        #expect(ReaderSettings.orientation(stored.orientation) == .device)

        let legacyLandscape = old.replacingOccurrences(of: #""tapToTurn":true"#, with: #""tapToTurn":true,"orientation":"landscape""#)
        let fromLegacy = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(legacyLandscape.utf8))
        #expect(ReaderSettings.orientation(fromLegacy.orientation) == .landscapeRight)

        let later = old.replacingOccurrences(of: #""tapToTurn":true"#, with: #""tapToTurn":true,"orientation":"sideways""#)
        let fromLater = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(later.utf8))
        #expect(ReaderSettings.orientation(fromLater.orientation) == .device)
        #expect(fromLater.theme == .sepia && fromLater.fontSize == 22, "an unknown orientation kept the other settings")
    }

    /// Every choice is saved with the other reader settings and comes back on the next load.
    @Test func theChoiceIsSavedAndLoaded() throws {
        let key = "reader.settings.v1"
        let saved = UserDefaults.standard.data(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }
        let old = #"{"theme":"paper","font":"newYork","fontSize":19,"lineHeight":1.4,"margin":24,"justified":true,"hyphenate":true,"paragraphStyle":"indented","keepScreenAwake":true,"tapToTurn":true,"sideMargin":24,"gutter":24,"verticalMargin":36}"#
        UserDefaults.standard.set(Data(old.utf8), forKey: key)

        let settings = ReaderSettings()
        #expect(settings.orientation == .device)
        for choice in [ReaderOrientation.landscapeRight, .portraitUpsideDown, .landscapeLeft, .portrait, .device] {
            settings.orientation = choice
            let stored = try JSONDecoder().decode(ReaderSettings.Stored.self, from: try #require(UserDefaults.standard.data(forKey: key)))
            #expect(stored.orientation == choice.rawValue)
            #expect(stored.fontSize == 19 && stored.sideMargin == 24, "saving the choice kept the other settings")
            #expect(ReaderSettings().orientation == choice)
        }
    }

    /// Tapping Rotate clockwise advances 90° clockwise from the current on-screen orientation
    /// (whether following the device or already locked) on both non-fold and fold displays.
    @Test func rotatedClockwiseStepsThroughAllFourSides() {
        // Follow Device on non-fold display: advances 90° CW from whatever is currently shown.
        #expect(ReaderOrientation.device.rotatedClockwise(from: .portrait, fold: false) == .landscapeRight)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .landscapeRight, fold: false) == .portraitUpsideDown)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .portraitUpsideDown, fold: false) == .landscapeLeft)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .landscapeLeft, fold: false) == .portrait)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .unknown, fold: false) == .landscapeRight)

        // Follow Device on fold display (Duo inner: upright spread is interface landscapeLeft).
        #expect(ReaderOrientation.device.rotatedClockwise(from: .landscapeLeft, fold: true) == .landscapeRight)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .portrait, fold: true) == .portraitUpsideDown)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .landscapeRight, fold: true) == .landscapeLeft)
        #expect(ReaderOrientation.device.rotatedClockwise(from: .portraitUpsideDown, fold: true) == .portrait)

        // Four consecutive clockwise taps visit all four sides and return to the start, advancing
        // the display's interface quarter turn by +1 (mod 4) each time on both display kinds.
        for fold in [false, true] {
            var current: ReaderOrientation = .portrait
            for expected in [ReaderOrientation.landscapeRight, .portraitUpsideDown, .landscapeLeft, .portrait] {
                let before = OrientationLock.interface(for: current, fold: fold)!
                current = current.rotatedClockwise(fold: fold)
                #expect(current == expected)
                let after = OrientationLock.interface(for: current, fold: fold)!
                #expect((HeldOrientation.quarter(before) + 1) % 4 == HeldOrientation.quarter(after))
                #expect(ReaderOrientation.from(interface: after, fold: fold) == current)
            }
        }
    }

    // MARK: The scene's mask

    /// Follow Device lets the scene rotate freely (`.all`). Any fixed orientation anchors the scene
    /// to whatever orientation it ALREADY stands in (`anchor`) so UIKit never fights the reader's
    /// clockwise rotation with a competing scene spin; `.portraitUpsideDown` on a non-fold display
    /// still includes `.portrait` so a Face ID iPhone never gets an empty mask.
    @Test func theMaskAnchorsTheSceneInPlace() {
        #expect(OrientationLock.mask(for: .device, fold: false, anchor: .portrait) == .all)
        #expect(OrientationLock.mask(for: .device, fold: true, anchor: .landscapeLeft) == .all)

        for choice in ReaderOrientation.fixed {
            #expect(OrientationLock.mask(for: choice, fold: false, anchor: .portrait) == .portrait)
            #expect(OrientationLock.mask(for: choice, fold: false, anchor: .landscapeRight) == .landscapeRight)
            #expect(OrientationLock.mask(for: choice, fold: false, anchor: .landscapeLeft) == .landscapeLeft)
            #expect(OrientationLock.mask(for: choice, fold: false, anchor: .portraitUpsideDown) == [.portrait, .portraitUpsideDown])
            #expect(OrientationLock.mask(for: choice, fold: false, anchor: .unknown) == .portrait)
            #expect(OrientationLock.mask(for: choice, fold: true, anchor: .landscapeLeft) == .landscapeLeft)
            #expect(OrientationLock.mask(for: choice, fold: true, anchor: .portrait) == .portrait)
            #expect(OrientationLock.mask(for: choice, fold: true, anchor: .unknown) == .landscapeLeft)
        }
    }

    /// Every clockwise quarter turn (`0→1→2→3→0`) animates `+90°` clockwise (never unwinding `-270°`
    /// backwards on `3→0`), while returning to upright takes the shortest path.
    @Test func rotationDeltaAlwaysSpinsClockwiseAcrossTheWrap() {
        #expect(HeldOrientation.rotationDelta(from: 0, to: 1) == 90)
        #expect(HeldOrientation.rotationDelta(from: 1, to: 2) == 90)
        #expect(HeldOrientation.rotationDelta(from: 2, to: 3) == 90)
        #expect(HeldOrientation.rotationDelta(from: 3, to: 0) == 90)
        #expect(HeldOrientation.rotationDelta(from: 1, to: 0) == -90)
        #expect(HeldOrientation.rotationDelta(from: 2, to: 0) == 180)
        #expect(HeldOrientation.rotationDelta(from: 0, to: 0) == 0)
    }

    /// `target` returns the exact wanted interface orientation unless the scene already stands there.
    @Test func targetNamesTheExactInterfaceOrientation() {
        #expect(OrientationLock.target(for: .device, fold: false, interface: .portrait) == nil)
        #expect(OrientationLock.target(for: .device, fold: true, interface: .landscapeLeft) == nil)
        #expect(OrientationLock.target(for: .portrait, fold: false, interface: .portrait) == nil)
        #expect(OrientationLock.target(for: .landscapeRight, fold: false, interface: .portrait) == .landscapeRight)
        #expect(OrientationLock.target(for: .portraitUpsideDown, fold: false, interface: .portrait) == .portraitUpsideDown)
        #expect(OrientationLock.target(for: .landscapeLeft, fold: false, interface: .landscapeRight) == .landscapeLeft)
        #expect(OrientationLock.target(for: .portrait, fold: true, interface: .landscapeLeft) == nil)
        #expect(OrientationLock.target(for: .portrait, fold: true, interface: .portrait) == .landscapeLeft)
        #expect(OrientationLock.target(for: .landscapeRight, fold: true, interface: .landscapeLeft) == .portrait)
        #expect(OrientationLock.target(for: .portraitUpsideDown, fold: true, interface: .landscapeLeft) == .landscapeRight)
        #expect(OrientationLock.target(for: .landscapeLeft, fold: true, interface: .landscapeLeft) == .portraitUpsideDown)
    }

    // MARK: The reader's own turn

    static func turned(_ choice: ReaderOrientation, scene: UIInterfaceOrientation, window: CGSize, hinge: CGRect?,
                       active: Bool = false, safe: EdgeInsets = EdgeInsets(),
                       canTurn: Bool = true) -> HeldOrientation {
        HeldOrientation.resolve(choice: choice, interface: scene, window: window, safeArea: safe,
                                division: hinge, divisionIsActive: active, canTurn: canTurn)
    }

    /// Follow Device, or a scene already standing in the exact chosen orientation, never turns the
    /// reader; nor does a scene the system is still turning, or an iPad window that isn't full screen.
    @Test func nothingTurnsWhenTheSceneStandsRight() {
        for scene in [UIInterfaceOrientation.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight] {
            #expect(!Self.turned(.device, scene: scene, window: Self.cover, hinge: nil).isTurned)
            #expect(!Self.turned(.device, scene: scene, window: Self.tallWindow, hinge: Self.tallHinge).isTurned)
        }
        #expect(!Self.turned(.portrait, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge).isTurned)
        #expect(!Self.turned(.landscapeRight, scene: .portrait, window: Self.tallWindow, hinge: Self.tallHinge).isTurned)
        #expect(!Self.turned(.portraitUpsideDown, scene: .landscapeRight, window: Self.spreadWindow, hinge: Self.spreadHinge).isTurned)
        #expect(!Self.turned(.landscapeLeft, scene: .portraitUpsideDown, window: Self.tallWindow, hinge: Self.tallHinge).isTurned)
        #expect(!Self.turned(.portrait, scene: .landscapeLeft, window: CGSize(width: 1180, height: 820), hinge: nil,
                             canTurn: false).isTurned)
        #expect(!Self.turned(.portrait, scene: .unknown, window: Self.cover, hinge: nil).isTurned)
    }

    /// 🔴 Upright (0°) held on the Duo's inner display while the device is turned any other way:
    /// the reader is the SPREAD, at the spread's size, with the fold exactly where the system
    /// reports it for the spread, and the pages it lays out are the upright spread's own.
    @Test func portraitHeldKeepsTheSpreadOnTheInnerDisplay() {
        for (scene, turns) in [(UIInterfaceOrientation.portrait, 3), (.portraitUpsideDown, 1)] {
            let held = Self.turned(.portrait, scene: scene, window: Self.tallWindow, hinge: Self.tallHinge,
                                   safe: EdgeInsets(top: 82, leading: 0, bottom: 34, trailing: 0))
            #expect(held.turns == turns)
            #expect(held.interface == .landscapeLeft)
            #expect(held.size == Self.spreadWindow)
            #expect(held.division == Self.spreadHinge)
            let layout = PageLayout.compute(.init(size: held.size, safeArea: held.safeArea, division: held.division,
                                                  divisionIsActive: false, camera: nil, margins: .standard, fontSize: 19,
                                                  allowSpread: true, fullBleed: true))
            #expect(layout.pageFrames == [CGRect(x: 0, y: 0, width: 453, height: 663), CGRect(x: 498, y: 0, width: 453, height: 663)])
        }
        // Upside-down spread scene turned back to upright (180°).
        let flipped = Self.turned(.portrait, scene: .landscapeRight, window: Self.spreadWindow, hinge: Self.spreadHinge,
                                  safe: EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84))
        #expect(flipped.turns == 2 && flipped.interface == .landscapeLeft && flipped.size == Self.spreadWindow && flipped.division == Self.spreadHinge)
    }

    /// All four clockwise orientations on the Duo's inner display with the device held upright
    /// (the spread's scene, `.landscapeLeft`): 0° spread, 90° tall page, 180° spread, 270° tall page.
    @Test func allFourOrientationsOnTheInnerDisplay() {
        let cases: [(ReaderOrientation, Int, UIInterfaceOrientation, CGSize, CGRect)] = [
            (.portrait, 0, .landscapeLeft, Self.spreadWindow, Self.spreadHinge),
            (.landscapeRight, 1, .portrait, Self.tallWindow, Self.tallHinge),
            (.portraitUpsideDown, 2, .landscapeRight, Self.spreadWindow, Self.spreadHinge),
            (.landscapeLeft, 3, .portraitUpsideDown, Self.tallWindow, Self.tallHinge),
        ]
        for (choice, expectedTurns, expectedInterface, expectedSize, expectedHinge) in cases {
            let held = Self.turned(choice, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge)
            #expect(held.turns == expectedTurns)
            #expect(held.interface == expectedInterface)
            #expect(held.size == expectedSize)
            #expect(held.division == expectedHinge)
        }
        // Book pose (an active vertical fold) turned 90° or 270° becomes the tabletop's horizontal fold.
        for choice in [ReaderOrientation.landscapeRight, .landscapeLeft] {
            let tabletop = Self.turned(choice, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge, active: true)
            #expect(tabletop.divisionIsActive && tabletop.division == Self.tallHinge)
        }
    }

    /// The cover display turned by the reader puts the camera hole where `CoverCamera` puts it in
    /// every one of the four orientations (seen on the phone).
    @Test func theCoverCameraTurnsWithTheReader() throws {
        let portraitHole = try #require(CoverCamera.hole(window: Self.cover, hasFold: false, orientation: .portrait))
        #expect(portraitHole.minX > 399 && portraitHole.minY < 30, "the portrait hole is at the top right (the device's report)")
        for (choice, turns, interface) in [
            (ReaderOrientation.portrait, 0, UIInterfaceOrientation.portrait),
            (.landscapeRight, 1, .landscapeRight),
            (.portraitUpsideDown, 2, .portraitUpsideDown),
            (.landscapeLeft, 3, .landscapeLeft),
        ] {
            let held = Self.turned(choice, scene: .portrait, window: Self.cover, hinge: nil)
            #expect(held.turns == turns && held.interface == interface)
            let expected = try #require(CoverCamera.hole(window: held.size, hasFold: false, orientation: interface))
            #expect(held.rect(fromWindow: portraitHole).isClose(to: expected))
        }
    }

    /// A turned page keeps clear of the home indicator where it is (the window's bottom, on one of
    /// the reader's sides) and keeps the indicator's inset at its own bottom, so it looks as it does
    /// held that way; the Duo's bar strips (82/84 pt) don't come in, while a Face ID iPhone's top
    /// inset (Dynamic Island) DOES turn to the bottom when flipped 180°.
    @Test func theTurnedPageKeepsTheIndicatorsInset() {
        let held = Self.turned(.portrait, scene: .portrait, window: Self.tallWindow, hinge: Self.tallHinge,
                               safe: EdgeInsets(top: 82, leading: 0, bottom: 34, trailing: 0))
        #expect(held.safeArea == EdgeInsets(top: 0, leading: 34, bottom: 34, trailing: 0))
        let ipad = Self.turned(.portrait, scene: .landscapeRight, window: CGSize(width: 1180, height: 820), hinge: nil,
                               safe: EdgeInsets(top: 0, leading: 0, bottom: 20, trailing: 0))
        #expect(ipad.turns == 3 && ipad.size == CGSize(width: 820, height: 1180))
        #expect(ipad.safeArea == EdgeInsets(top: 0, leading: 20, bottom: 20, trailing: 0))
        // Face ID iPhone flipped 180° inside a portrait scene: Dynamic Island (top 62) lands at the
        // reader's bottom and the home indicator (bottom 34) lands at its top.
        let phone = Self.turned(.portraitUpsideDown, scene: .portrait, window: CGSize(width: 402, height: 874), hinge: nil,
                                safe: EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0))
        #expect(phone.turns == 2 && phone.size == CGSize(width: 402, height: 874))
        #expect(phone.safeArea == EdgeInsets(top: 34, leading: 0, bottom: 62, trailing: 0))
    }

    /// Turning a rect into the reader and the reader's back into the window is the identity, for
    /// every turn (the image viewer's page frame goes through it).
    @Test func rectsTurnAndTurnBack() {
        let rect = CGRect(x: 12, y: 30, width: 100, height: 40)
        for turns in 0..<4 {
            let there = HeldOrientation(turns: turns, interface: .portrait, window: Self.cover)
            let back = HeldOrientation(turns: (4 - turns) % 4, interface: .portrait, window: there.size)
            #expect(back.rect(fromWindow: there.rect(fromWindow: rect)).isClose(to: rect))
        }
    }
}

private extension CGRect {
    func isClose(to other: CGRect) -> Bool {
        abs(minX - other.minX) < 0.01 && abs(minY - other.minY) < 0.01
            && abs(width - other.width) < 0.01 && abs(height - other.height) < 0.01
    }
}
