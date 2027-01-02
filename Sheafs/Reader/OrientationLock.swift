import SwiftUI
import UIKit
import os

/// The reader's orientation (`ReaderSettings.orientation`) while a book is open, in two layers:
///
/// 1. The SCENE (`SceneDelegate`). While following the device (`device`), UIKit receives `.all` and
///    rotates the scene naturally. The moment the user holds ANY fixed orientation, `SceneDelegate`
///    anchors the scene to whichever orientation it ALREADY stands in (`sceneAnchor`) so UIKit never
///    rotates the scene during clockwise taps or when tilting the phone. 🔴 Asking UIKit to rotate
///    the scene across the four orientations caused double-spins and counter-clockwise reversals on
///    Face ID iPhones and the Duo's cover display because iOS refuses `.portraitUpsideDown` (so
///    90° → 180° had to spin the scene backwards to portrait while flipping the reader 180°, and
///    180° → 270° snapped to 0° before UIKit rotated counter-clockwise to landscape-left).
///    iPadOS 27 (full screen) and the Duo's INNER display ignore the mask and turn with the device
///    anyway; layer 2 compensates seamlessly whenever the scene moves underneath.
/// 2. The READER's own layout (`HeldOrientation`, `HeldOrientationView`). Whenever the scene stands
///    outside the chosen orientation, the reader lays itself out for that exact orientation (pages,
///    bars, panels: everything inside the full-screen cover) and rotates smoothly clockwise in one
///    turn (`visualDegrees`: 0° → 90° → 180° → 270° → 360°, never unwinding 270° backwards). The
///    status bar, sheets, menus and keyboard stay with the scene. In an iPad window that doesn't
///    fill the screen (Split View, Stage Manager) the reader follows the device: the window isn't
///    the screen.
///
/// Each fixed orientation (`portrait`, `landscapeRight`, `portraitUpsideDown`, `landscapeLeft`) is
/// a quarter turn clockwise on the HARDWARE, so on the iPhone Duo it depends on the display: UIKit's
/// orientations there are each display's own, and the inner display stands interface-landscape-left
/// (the open spread) when the device is held upright. So one choice keeps the text facing the same
/// physical direction through a fold or an unfold.
@MainActor @Observable
final class OrientationLock {
    static let shared = OrientationLock()

    private(set) var held: ReaderOrientation = .device
    /// The interface orientation the scene is anchored to while held (whatever the scene already
    /// stood in when locking, so locking/rotating never triggers a competing UIKit scene spin).
    private(set) var sceneAnchor: UIInterfaceOrientation?
    /// Which display kind (`hasFold`) `sceneAnchor` belongs to; folding/unfolding onto the other
    /// display re-anchors to that display's own orientation.
    private(set) var sceneAnchorFold: Bool?
    @ObservationIgnored private weak var scene: UIWindowScene?
    @ObservationIgnored private let log = Logger(subsystem: "io.sheafs.reader", category: "orientation")

    /// The exact interface orientation a choice stands in on a display with a fold or without, nil
    /// for Follow Device. On a fold display upright (0°) is interface landscape-left (the open
    /// spread) and each clockwise quarter turn advances `HeldOrientation.quarter` by +1 (mod 4).
    nonisolated static func interface(for choice: ReaderOrientation, fold: Bool) -> UIInterfaceOrientation? {
        guard let q = choice.quarterTurns else { return nil }
        return HeldOrientation.interface(quarter: fold ? q - 1 : q)
    }

    /// The supported orientations mask UIKit gets while holding `choice` on a scene currently
    /// anchored at `anchor`. Follow Device is `.all`; any fixed choice locks the scene to `anchor`
    /// (falling back to `.portrait` if unknown, and including `.portrait` alongside
    /// `.portraitUpsideDown` on non-fold displays so Face ID iPhones never get an empty mask).
    nonisolated static func mask(for choice: ReaderOrientation, fold: Bool,
                                 anchor: UIInterfaceOrientation) -> UIInterfaceOrientationMask {
        guard choice != .device else { return .all }
        let locked = anchor == .unknown ? (fold ? .landscapeLeft : .portrait) : anchor
        if !fold, locked == .portraitUpsideDown { return [.portrait, .portraitUpsideDown] }
        return UIInterfaceOrientationMask(locked)
    }

    /// The choice lets the scene stand `orientation` on this display without the reader turning its
    /// own layout.
    nonisolated static func allows(_ choice: ReaderOrientation, fold: Bool, _ orientation: UIInterfaceOrientation) -> Bool {
        guard let wanted = interface(for: choice, fold: fold) else { return true }
        return orientation == wanted
    }

    /// The orientation the reader wants if the scene doesn't already stand in it, nil to stay.
    nonisolated static func target(for choice: ReaderOrientation, fold: Bool,
                                   interface: UIInterfaceOrientation) -> UIInterfaceOrientation? {
        guard let wanted = Self.interface(for: choice, fold: fold), interface != wanted else { return nil }
        return wanted
    }

    /// The mask UIKit gets for `scene` now (`SceneDelegate`).
    func mask(for scene: UIWindowScene) -> UIInterfaceOrientationMask {
        let fold = Self.hasFold(scene)
        let anchor: UIInterfaceOrientation
        if let sceneAnchor, sceneAnchorFold == fold {
            anchor = sceneAnchor
        } else {
            anchor = scene.effectiveGeometry.interfaceOrientation
        }
        return Self.mask(for: held, fold: fold, anchor: anchor)
    }

    /// Holds `scene` in `choice`; Follow Device lets it go. `reason` goes into the `[orientation]` line.
    func hold(_ choice: ReaderOrientation, in scene: UIWindowScene, reason: String) {
        self.scene = scene
        let fold = Self.hasFold(scene)
        held = choice
        if choice == .device {
            sceneAnchor = nil
            sceneAnchorFold = nil
        } else if sceneAnchor == nil || sceneAnchorFold != fold {
            let current = scene.effectiveGeometry.interfaceOrientation
            sceneAnchor = current != .unknown ? current : nil
            sceneAnchorFold = fold
        }
        enforce(in: scene, reason: reason)
    }

    /// The reader closed: the scene follows the device again.
    func release(reason: String) {
        guard let scene else { return }
        hold(.device, in: scene, reason: reason)
    }

    /// Tells UIKit to re-read the supported orientations mask (`SceneDelegate`).
    func enforce(in scene: UIWindowScene, reason: String) {
        let fold = Self.hasFold(scene)
        let mask = self.mask(for: scene)
        let geometry = scene.effectiveGeometry
        let current = geometry.interfaceOrientation
        let target = Self.target(for: held, fold: fold, interface: current)
        note("hold \(held.rawValue) (\(reason)): fold=\(fold) mask=\(Self.name(mask)) target=\(target.map(Self.name) ?? "stay") "
             + "scene is \(Self.name(current)) \(geometry.coordinateSpace.bounds.size)")
        for controller in Self.controllers(in: scene) {
            controller.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }

    /// The scene moved (`SceneDelegate`): if the user folded or unfolded onto a different display
    /// while held, anchor to the new display's orientation so it doesn't spin back to the old one.
    func sceneMoved(_ scene: UIWindowScene) {
        guard held != .device else { return }
        let fold = Self.hasFold(scene)
        guard sceneAnchorFold != fold else { return }
        let current = scene.effectiveGeometry.interfaceOrientation
        sceneAnchor = current != .unknown ? current : nil
        sceneAnchorFold = fold
        enforce(in: scene, reason: "display changed")
    }

    /// The scene's display has a fold (the Duo's inner display), from its windows' reserved regions.
    static func hasFold(_ scene: UIWindowScene) -> Bool {
        (scene.keyWindow ?? scene.windows.first)?.displayHasFold ?? false
    }

    /// The root view controller and everything presented over it: UIKit asks the topmost one that
    /// fills the window.
    private static func controllers(in scene: UIWindowScene) -> [UIViewController] {
        scene.windows.flatMap { window -> [UIViewController] in
            var chain: [UIViewController] = []
            var next = window.rootViewController
            while let controller = next {
                chain.append(controller)
                next = controller.presentedViewController
            }
            return chain
        }
    }

    func note(_ message: String) {
        print("[orientation] \(message)")
        log.notice("\(message, privacy: .public)")
    }

    nonisolated static func name(_ mask: UIInterfaceOrientationMask) -> String {
        if mask == .all { return "all" }
        let names: [(UIInterfaceOrientationMask, String)] = [(.portrait, "portrait"), (.portraitUpsideDown, "upsideDown"),
                                                             (.landscapeLeft, "landscapeLeft"), (.landscapeRight, "landscapeRight")]
        return names.filter { mask.contains($0.0) }.map(\.1).joined(separator: "+")
    }

    nonisolated static func name(_ orientation: UIInterfaceOrientation) -> String {
        switch orientation {
        case .portrait: "portrait"
        case .portraitUpsideDown: "upsideDown"
        case .landscapeLeft: "landscapeLeft"
        case .landscapeRight: "landscapeRight"
        default: "unknown"
        }
    }

    nonisolated static func name(_ orientation: UIDeviceOrientation) -> String {
        switch orientation {
        case .portrait: "portrait"
        case .portraitUpsideDown: "upsideDown"
        case .landscapeLeft: "landscapeLeft"
        case .landscapeRight: "landscapeRight"
        case .faceUp: "faceUp"
        case .faceDown: "faceDown"
        default: "unknown"
        }
    }
}

extension UIInterfaceOrientationMask {
    /// The mask of one orientation.
    nonisolated init(_ orientation: UIInterfaceOrientation) {
        switch orientation {
        case .portrait: self = .portrait
        case .portraitUpsideDown: self = .portraitUpsideDown
        case .landscapeLeft: self = .landscapeLeft
        case .landscapeRight: self = .landscapeRight
        default: self = []
        }
    }
}

/// How the reader lays itself out when the scene stands outside its orientation: for the chosen
/// orientation (`interface`), at the window's size with its sides swapped by a quarter turn, drawn
/// `turns` quarter turns clockwise, so on the hardware it stands as it would in `interface`. The
/// fold and the safe areas come with it in the turned coordinates (`rect(fromWindow:)`,
/// `insets(fromWindow:)`), as the system would report them in that orientation.
nonisolated struct HeldOrientation: Equatable {
    /// Clockwise quarter turns the reader is drawn at, 0…3 (0: as the scene stands).
    var turns: Int
    /// The interface orientation the reader lays itself out for (the scene's own when `turns` is 0).
    var interface: UIInterfaceOrientation
    /// The scene's window, in the scene's own orientation.
    var window: CGSize
    /// The fold, in the reader's (turned) coordinates.
    var division: CGRect?
    var divisionIsActive = false
    /// The safe areas the reader lays its pages out with when turned: the window's BOTTOM inset (the
    /// home indicator's) on whichever edge it lands, and the same at the reader's own bottom, so a
    /// page looks as it does held that way (folio above where the indicator would be); on a non-Duo
    /// display (e.g. a Face ID iPhone turned 180°), the window's TOP inset (the Dynamic Island /
    /// notch) turns with it so the upside-down bottom clears it. 🔴 Not all of the window's insets
    /// on Duo displays: inside the turned frame UIKit sums them as if nothing were turned, and
    /// turning the others brought in the system's bar strip (84 pt trailing on the inner display in
    /// landscape, 82 top in portrait), which the reader never sees with its bars hidden.
    var safeArea = EdgeInsets()

    /// What the reader does for `choice` with the scene standing `interface` on a display with a
    /// fold or without. `canTurn`: the reader may turn its own layout (not in a window that doesn't
    /// fill the screen).
    static func resolve(choice: ReaderOrientation, interface: UIInterfaceOrientation,
                        window: CGSize, safeArea: EdgeInsets = EdgeInsets(), division: CGRect?, divisionIsActive: Bool,
                        canTurn: Bool) -> HeldOrientation {
        let fold = division != nil
        var held = HeldOrientation(turns: 0, interface: interface, window: window, division: division,
                                   divisionIsActive: divisionIsActive, safeArea: safeArea)
        guard canTurn, let target = OrientationLock.interface(for: choice, fold: fold),
              interface != .unknown, interface != target else { return held }
        held.turns = ((quarter(target) - quarter(interface)) % 4 + 4) % 4
        held.interface = target
        held.division = division.map(held.rect(fromWindow:))
        let includeTop = !fold && !CoverCamera.isCover(window: window, hasFold: false)
        held.safeArea = held.insets(fromWindow: EdgeInsets(top: includeTop ? safeArea.top : 0, leading: 0,
                                                           bottom: safeArea.bottom, trailing: 0))
        held.safeArea.bottom = max(held.safeArea.bottom, safeArea.bottom)
        return held
    }

    /// Signed degree delta to animate from `oldTurns` to `newTurns` (0…3): a clockwise quarter turn
    /// (`0→1`, `1→2`, `2→3`, `3→0`) is always `+90°`, never unwinding `-270°` backwards.
    static func rotationDelta(from oldTurns: Int, to newTurns: Int) -> Double {
        switch ((newTurns - oldTurns) % 4 + 4) % 4 {
        case 1: 90
        case 2: 180
        case 3: -90
        default: 0
        }
    }

    /// Clockwise quarter turns from the display's own portrait to the interface's top.
    static func quarter(_ orientation: UIInterfaceOrientation) -> Int {
        switch orientation {
        case .landscapeRight: 1
        case .portraitUpsideDown: 2
        case .landscapeLeft: 3
        default: 0
        }
    }

    /// Inverse of `quarter(_:)`: the interface orientation at `quarter` clockwise turns (mod 4).
    static func interface(quarter: Int) -> UIInterfaceOrientation {
        switch ((quarter % 4) + 4) % 4 {
        case 1: .landscapeRight
        case 2: .portraitUpsideDown
        case 3: .landscapeLeft
        default: .portrait
        }
    }

    var isTurned: Bool { turns != 0 }
    /// The reader's own size: the window, its sides swapped by a quarter turn.
    var size: CGSize { turns % 2 == 1 ? CGSize(width: window.height, height: window.width) : window }
    var angle: Angle { .degrees(Double(turns) * 90) }

    /// A rect in the window, in the reader's coordinates (drawn `turns` quarter turns clockwise
    /// about the window's centre).
    func rect(fromWindow r: CGRect) -> CGRect {
        let w = window.width, h = window.height
        switch turns {
        case 1: return CGRect(x: r.minY, y: w - r.maxX, width: r.height, height: r.width)
        case 2: return CGRect(x: w - r.maxX, y: h - r.maxY, width: r.width, height: r.height)
        case 3: return CGRect(x: h - r.maxY, y: r.minX, width: r.height, height: r.width)
        default: return r
        }
    }

    /// The window's insets, as the reader's edges meet them (left-to-right).
    func insets(fromWindow e: EdgeInsets) -> EdgeInsets {
        switch turns {
        case 1: return EdgeInsets(top: e.trailing, leading: e.top, bottom: e.leading, trailing: e.bottom)
        case 2: return EdgeInsets(top: e.bottom, leading: e.trailing, bottom: e.top, trailing: e.leading)
        case 3: return EdgeInsets(top: e.leading, leading: e.bottom, bottom: e.trailing, trailing: e.top)
        default: return e
        }
    }
}

extension EnvironmentValues {
    /// Set while the reader is turned (`HeldOrientationView`): its own orientation and fold, which
    /// the scene's (the reader's `InterfaceOrientationReader`, `WindowRegions`) no longer are.
    @Entry var heldOrientation: HeldOrientation?
}

/// The full-screen cover's content: the reader, held in `settings.orientation` while it is up.
/// Anchors the scene (`OrientationHold`) so UIKit doesn't fight the rotation, and draws the reader
/// turned smoothly clockwise (`HeldOrientation`, `visualDegrees`). 🔴 The same views either way
/// (only the modifiers' values change), so the reader keeps its state when it turns.
struct HeldOrientationView<Content: View>: View {
    @Environment(ReaderSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var content: Content
    @State private var pose = ScenePose()
    /// Continuous clockwise rotation angle in degrees so `270° → 360°` spins `+90°` clockwise
    /// instead of unwinding `270°` counter-clockwise. Normalized back to `0…270` once the spin
    /// settles so `0°` uses the exact identity transform (`.rotationEffect(.degrees(360))` leaves
    /// a non-identity transform that makes SwiftUI's `GeometryReader` drop its safe-area insets).
    @State private var visualDegrees: Double = 0
    @State private var isAnimating = false
    @State private var animationID = 0
    @State private var lastTurn: TurnState?

    private struct TurnState: Equatable {
        var choice: ReaderOrientation
        var interface: UIInterfaceOrientation
        var turns: Int
    }

    var body: some View {
        let choice = settings.orientation
        let held = HeldOrientation.resolve(choice: choice, interface: pose.interface, window: pose.window,
                                           safeArea: pose.safeArea, division: pose.division, divisionIsActive: pose.divisionIsActive,
                                           canTurn: pose.fillsScreen)
        let turnState = TurnState(choice: choice, interface: pose.interface, turns: held.turns)
        // Keep the explicit frame & safe-area pass-through while a rotation animation to 0° is still
        // in flight so the mid-spin transform never feeds wobbly GeometryReader insets to ReaderView.
        let useHeldFrame = (held.isTurned || isAnimating) && pose.window != .zero
        content
            .environment(\.heldOrientation, useHeldFrame ? held : nil)
            // Turned, the overlays' safe area is the window's, turned (the pages take `held.safeArea`).
            .safeAreaPadding(useHeldFrame ? held.safeArea : EdgeInsets())
            .frame(width: useHeldFrame ? held.size.width : nil, height: useHeldFrame ? held.size.height : nil)
            .rotationEffect(.degrees(visualDegrees))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: settings.palette(system: colorScheme).background))
            .ignoresSafeArea(.container, edges: useHeldFrame ? .all : [])
            .background {
                ScenePoseReader { pose = $0 }
                    .ignoresSafeArea()
            }
            .background { OrientationHold(choice: choice) }
            .onChange(of: turnState, initial: true) { _, new in
                updateVisualDegrees(from: lastTurn, to: new)
                lastTurn = new
            }
            .onChange(of: held) { _, new in
                OrientationLock.shared.note("reader laid out as \(OrientationLock.name(new.interface)) turned \(new.turns * 90)° "
                    + "size=\(new.size) in a \(OrientationLock.name(pose.interface)) scene \(pose.window) safe=\(pose.safeArea) "
                    + "division=\(String(describing: new.division)) active=\(new.divisionIsActive) fills=\(pose.fillsScreen) "
                    + "choice=\(choice.rawValue)")
            }
    }

    private func updateVisualDegrees(from old: TurnState?, to new: TurnState) {
        guard let old, old.interface != .unknown else {
            // Initial pose on open: snap directly to the target angle without spinning in.
            visualDegrees = Double(new.turns * 90)
            isAnimating = false
            return
        }
        let delta = HeldOrientation.rotationDelta(from: old.turns, to: new.turns)
        guard delta != 0 else { return }
        if old.interface != new.interface {
            // The scene rotated underneath (Duo inner display / iPad): counter-rotate immediately
            // without a second animation, normalized to 0…270 so 0° stays the identity transform.
            animationID += 1
            isAnimating = false
            visualDegrees = Double(new.turns * 90)
        } else {
            animationID += 1
            let id = animationID
            isAnimating = true
            withAnimation(.snappy(duration: 0.28), completionCriteria: .logicallyComplete) {
                visualDegrees += delta
            } completion: {
                guard id == animationID else { return }
                var snap = Transaction()
                snap.disablesAnimations = true
                withTransaction(snap) {
                    isAnimating = false
                    let normalized = Double(((Int(visualDegrees.rounded()) % 360) + 360) % 360)
                    if visualDegrees != normalized { visualDegrees = normalized }
                }
            }
        }
    }
}

/// The scene as `HeldOrientationView` needs it, read from UIKit (no GeometryProxy sits outside the
/// turned reader): its interface orientation, window size and safe areas, the fold in window
/// coordinates and whether the scene fills its screen (not an iPad window beside others).
nonisolated struct ScenePose: Equatable {
    var interface: UIInterfaceOrientation = .unknown
    var window: CGSize = .zero
    var safeArea = EdgeInsets()
    var division: CGRect?
    var divisionIsActive = false
    var fillsScreen = true
}

struct ScenePoseReader: UIViewRepresentable {
    var onChange: (ScenePose) -> Void

    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Probe, context: Context) { view.onChange = onChange }

    final class Probe: UIView {
        var onChange: ((ScenePose) -> Void)?
        private var last: ScenePose?
        private var observer: NSObjectProtocol?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil, observer == nil {
                // A half turn (portrait ↔ upside down) changes no size, so no layout pass says so.
                observer = NotificationCenter.default.addObserver(forName: SceneDelegate.geometryChanged, object: nil,
                                                                  queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.report() }
                }
            }
            report()
        }

        override func layoutSubviews() { super.layoutSubviews(); report() }
        override func safeAreaInsetsDidChange() { super.safeAreaInsetsDidChange(); report() }

        private func report() {
            guard let window, let scene = window.windowScene else { return }
            let insets = window.safeAreaInsets
            let screen = scene.screen.bounds.size
            let bounds = scene.effectiveGeometry.coordinateSpace.bounds.size
            let fold = window.foldRegion
            let pose = ScenePose(interface: scene.effectiveGeometry.interfaceOrientation, window: window.bounds.size,
                                 safeArea: EdgeInsets(top: insets.top, leading: insets.left, bottom: insets.bottom, trailing: insets.right),
                                 division: fold?.frame, divisionIsActive: fold?.isActive ?? false,
                                 fillsScreen: abs(screen.width - bounds.width) < 1 && abs(screen.height - bounds.height) < 1)
            guard pose != last else { return }
            last = pose
            let onChange = onChange
            // Not during the layout pass that SwiftUI is running.
            DispatchQueue.main.async { onChange?(pose) }
        }
    }
}

/// The app's window scene delegate (`AppDelegate` names it; SwiftUI makes it and forwards to it):
/// its supported orientations are `OrientationLock`'s, and every change of the scene's geometry is
/// logged, posted (`geometryChanged`) and, while the reader holds an orientation, re-asserted.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    static let geometryChanged = Notification.Name("SheafsSceneGeometryChanged")
    private var lastAnswer: UIInterfaceOrientationMask?

    func supportedInterfaceOrientations(for windowScene: UIWindowScene) -> UIInterfaceOrientationMask {
        let mask = OrientationLock.shared.mask(for: windowScene)
        if mask != lastAnswer {
            lastAnswer = mask
            OrientationLock.shared.note("UIKit asked the scene's orientations: \(OrientationLock.name(mask))")
        }
        return mask
    }

    func windowScene(_ windowScene: UIWindowScene, didUpdateEffectiveGeometry previous: UIWindowScene.Geometry) {
        let now = windowScene.effectiveGeometry
        guard now.interfaceOrientation != previous.interfaceOrientation
            || now.coordinateSpace.bounds.size != previous.coordinateSpace.bounds.size else { return }
        let lock = OrientationLock.shared
        lock.note("scene now \(OrientationLock.name(now.interfaceOrientation)) \(now.coordinateSpace.bounds.size) "
            + "(was \(OrientationLock.name(previous.interfaceOrientation)) \(previous.coordinateSpace.bounds.size)) "
            + "fold=\(OrientationLock.hasFold(windowScene)) device=\(OrientationLock.name(UIDevice.current.orientation)) "
            + "holding=\(lock.held.rawValue)")
        NotificationCenter.default.post(name: Self.geometryChanged, object: windowScene)
        lock.sceneMoved(windowScene)
    }
}

/// UIKit's side of the SwiftUI app, only to give the window scene `SceneDelegate`.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

/// Holds the scene in `choice` while the reader is in a window (and follows the setting live), and
/// lets it go when the reader leaves its window.
struct OrientationHold: UIViewRepresentable {
    var choice: ReaderOrientation

    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Probe, context: Context) { view.choice = choice }

    final class Probe: UIView {
        var choice: ReaderOrientation = .device {
            didSet { if choice != oldValue { apply(reason: "setting changed") } }
        }
        private var holding = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { apply(reason: "reader opened") }
            else if holding {
                holding = false
                OrientationLock.shared.release(reason: "reader closed")
            }
        }

        private func apply(reason: String) {
            guard let scene = window?.windowScene else { return }
            holding = true
            let choice = choice
            // Not inside the layout pass SwiftUI is running.
            DispatchQueue.main.async { OrientationLock.shared.hold(choice, in: scene, reason: reason) }
        }
    }
}
