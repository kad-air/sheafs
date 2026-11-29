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
    /// the device, and so does a value a later build adds, without failing the whole decode.
    @Test func settingsFromBeforeFollowTheDevice() throws {
        let old = #"{"theme":"sepia","font":"georgia","fontSize":22,"lineHeight":1.5,"margin":30,"justified":true,"hyphenate":false,"paragraphStyle":"spaced","keepScreenAwake":false,"tapToTurn":true,"sideMargin":30,"gutter":30,"verticalMargin":36}"#
        let stored = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(old.utf8))
        #expect(stored.orientation == nil)
        #expect(ReaderSettings.orientation(stored.orientation) == .device)

        let later = old.replacingOccurrences(of: #""tapToTurn":true"#, with: #""tapToTurn":true,"orientation":"sideways""#)
        let fromLater = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(later.utf8))
        #expect(ReaderSettings.orientation(fromLater.orientation) == .device)
        #expect(fromLater.theme == .sepia && fromLater.fontSize == 22, "an unknown orientation kept the other settings")
    }

    /// The choice is saved with the other reader settings and comes back on the next load.
    @Test func theChoiceIsSavedAndLoaded() throws {
        let key = "reader.settings.v1"
        let saved = UserDefaults.standard.data(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }
        let old = #"{"theme":"paper","font":"newYork","fontSize":19,"lineHeight":1.4,"margin":24,"justified":true,"hyphenate":true,"paragraphStyle":"indented","keepScreenAwake":true,"tapToTurn":true,"sideMargin":24,"gutter":24,"verticalMargin":36}"#
        UserDefaults.standard.set(Data(old.utf8), forKey: key)

        let settings = ReaderSettings()
        #expect(settings.orientation == .device)
        settings.orientation = .landscape
        let stored = try JSONDecoder().decode(ReaderSettings.Stored.self, from: try #require(UserDefaults.standard.data(forKey: key)))
        #expect(stored.orientation == "landscape")
        #expect(stored.fontSize == 19 && stored.sideMargin == 24, "saving the choice kept the other settings")
        #expect(ReaderSettings().orientation == .landscape)
    }

    // MARK: The scene's mask

    /// Portrait and Landscape are how the DEVICE is held: on a display with a fold (the Duo's inner
    /// display) that is the other interface orientation. Landscape allows both sides; Portrait
    /// allows upside down too (an iPad turned over).
    @Test func theMaskIsTheDevicesHold() {
        #expect(OrientationLock.mask(for: .device, fold: false) == .all)
        #expect(OrientationLock.mask(for: .device, fold: true) == .all)
        #expect(OrientationLock.mask(for: .portrait, fold: false) == [.portrait, .portraitUpsideDown])
        #expect(OrientationLock.mask(for: .landscape, fold: false) == [.landscapeLeft, .landscapeRight])
        #expect(OrientationLock.mask(for: .portrait, fold: true) == [.landscapeLeft, .landscapeRight])
        #expect(OrientationLock.mask(for: .landscape, fold: true) == [.portrait, .portraitUpsideDown])
    }

    /// The side to ask for: the one the device is turned to if the choice allows it (on the Duo's
    /// inner display, device portrait is interface landscape-left, read off the simulator), else
    /// the choice's upright.
    @Test func theTurnFollowsTheDevicesSide() {
        #expect(OrientationLock.target(for: .landscape, fold: false, interface: .portrait, device: .portrait) == .landscapeRight)
        #expect(OrientationLock.target(for: .landscape, fold: false, interface: .portrait, device: .landscapeRight) == .landscapeLeft)
        #expect(OrientationLock.target(for: .portrait, fold: false, interface: .landscapeLeft, device: .faceUp) == .portrait)
        #expect(OrientationLock.target(for: .portrait, fold: false, interface: .portrait, device: .landscapeLeft) == nil)
        #expect(OrientationLock.target(for: .portrait, fold: true, interface: .portrait, device: .landscapeLeft) == .landscapeLeft)
        #expect(OrientationLock.target(for: .landscape, fold: true, interface: .landscapeLeft, device: .landscapeRight) == .portraitUpsideDown)
        #expect(OrientationLock.target(for: .device, fold: true, interface: .portrait, device: .portrait) == nil)
    }

    // MARK: The reader's own turn

    static func turned(_ choice: ReaderOrientation, scene: UIInterfaceOrientation, window: CGSize, hinge: CGRect?,
                       active: Bool = false, safe: EdgeInsets = EdgeInsets(), last: UIInterfaceOrientation? = nil,
                       canTurn: Bool = true) -> HeldOrientation {
        HeldOrientation.resolve(choice: choice, interface: scene, last: last, window: window, safeArea: safe,
                                division: hinge, divisionIsActive: active, canTurn: canTurn)
    }

    /// Follow Device, or a scene already standing the chosen way, never turns the reader; nor does
    /// a scene the system is still turning, or an iPad window that isn't the whole screen.
    @Test func nothingTurnsWhenTheSceneStandsRight() {
        for scene in [UIInterfaceOrientation.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight] {
            #expect(!Self.turned(.device, scene: scene, window: Self.cover, hinge: nil).isTurned)
            #expect(!Self.turned(.device, scene: scene, window: Self.tallWindow, hinge: Self.tallHinge).isTurned)
        }
        #expect(!Self.turned(.portrait, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge).isTurned)
        #expect(!Self.turned(.portrait, scene: .landscapeRight, window: Self.spreadWindow, hinge: Self.spreadHinge).isTurned)
        #expect(!Self.turned(.landscape, scene: .portraitUpsideDown, window: Self.tallWindow, hinge: Self.tallHinge).isTurned)
        #expect(!Self.turned(.portrait, scene: .landscapeLeft, window: CGSize(width: 1180, height: 820), hinge: nil,
                             canTurn: false).isTurned)
        #expect(!Self.turned(.portrait, scene: .unknown, window: Self.cover, hinge: nil).isTurned)
    }

    /// 🔴 Portrait held on the Duo's inner display, the device turned sideways (the scene turned to
    /// interface portrait, either side): the reader is the SPREAD, at the spread's size, with the
    /// fold exactly where the system reports it for the spread, and the pages it lays out are the
    /// upright spread's own.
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
    }

    /// Landscape held on the inner display with the device upright (the spread's scene): one tall
    /// page, with the fold where the system reports it in interface portrait.
    @Test func landscapeHeldIsTheTallPageOnTheInnerDisplay() {
        let held = Self.turned(.landscape, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge)
        #expect(held.turns == 1)
        #expect(held.interface == .portrait)
        #expect(held.size == Self.tallWindow)
        #expect(held.division == Self.tallHinge)
        // Book pose (an active vertical fold) turned this way is the tabletop's horizontal fold.
        let tabletop = Self.turned(.landscape, scene: .landscapeLeft, window: Self.spreadWindow, hinge: Self.spreadHinge, active: true)
        #expect(tabletop.divisionIsActive && tabletop.division == Self.tallHinge)
    }

    /// The cover display turned by the reader puts the camera hole where `CoverCamera` puts it in
    /// that orientation (seen on the phone): the portrait hole, turned, IS the landscape-right one.
    @Test func theCoverCameraTurnsWithTheReader() throws {
        let held = Self.turned(.landscape, scene: .portrait, window: Self.cover, hinge: nil)
        #expect(held.turns == 1 && held.interface == .landscapeRight)
        let portraitHole = try #require(CoverCamera.hole(window: Self.cover, hasFold: false, orientation: .portrait))
        let landscapeHole = try #require(CoverCamera.hole(window: held.size, hasFold: false, orientation: .landscapeRight))
        #expect(portraitHole.minX > 399 && portraitHole.minY < 30, "the portrait hole is at the top right (the device's report)")
        #expect(held.rect(fromWindow: portraitHole).isClose(to: landscapeHole))
    }

    /// A turned page keeps clear of the home indicator where it is (the window's bottom, on one of
    /// the reader's sides) and keeps the indicator's inset at its own bottom, so it looks as it does
    /// held that way; the system's bar strips (82/84 pt) don't come in.
    @Test func theTurnedPageKeepsTheIndicatorsInset() {
        let held = Self.turned(.portrait, scene: .portrait, window: Self.tallWindow, hinge: Self.tallHinge,
                               safe: EdgeInsets(top: 82, leading: 0, bottom: 34, trailing: 0))
        #expect(held.safeArea == EdgeInsets(top: 0, leading: 34, bottom: 34, trailing: 0))
        let ipad = Self.turned(.portrait, scene: .landscapeRight, window: CGSize(width: 1180, height: 820), hinge: nil,
                               safe: EdgeInsets(top: 0, leading: 0, bottom: 20, trailing: 0))
        #expect(ipad.turns == 3 && ipad.size == CGSize(width: 820, height: 1180))
        #expect(ipad.safeArea == EdgeInsets(top: 0, leading: 20, bottom: 20, trailing: 0))
    }

    /// The reader keeps to the side it last stood on; with none, the choice's upright.
    @Test func theReaderKeepsItsSide() {
        let ipad = CGSize(width: 820, height: 1180)
        #expect(Self.turned(.landscape, scene: .portrait, window: ipad, hinge: nil).interface == .landscapeRight)
        let kept = Self.turned(.landscape, scene: .portrait, window: ipad, hinge: nil, last: .landscapeLeft)
        #expect(kept.interface == .landscapeLeft && kept.turns == 3)
        // A side the choice doesn't allow (left over from Follow Device) is no side to keep.
        #expect(Self.turned(.landscape, scene: .portrait, window: ipad, hinge: nil, last: .portraitUpsideDown).interface == .landscapeRight)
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
