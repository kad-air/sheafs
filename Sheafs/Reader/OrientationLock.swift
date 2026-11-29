import SwiftUI
import UIKit
import os

/// The reader's orientation (`ReaderSettings.orientation`) while a book is open, in two layers,
/// because the system honours an app's orientations on some displays only:
///
/// 1. The SCENE. `SceneDelegate` answers UIKit's supported orientations with the choice's mask and
///    UIKit is told to re-read it. iPhone and the Duo's COVER display honour that: the scene turns
///    into the mask and holds, bars, sheets and keyboard included. 🔴 iPadOS 27 (full screen) and the
///    Duo's INNER display (simulators, 27.0/27.1) ignore the mask and turn with the device anyway;
///    `requestGeometryUpdate` is refused there ("The current windowing mode does not allow for
///    programmatic changes to interface orientation") and RACES the mask on iPhone and the cover
///    ("None of the requested orientations are supported by the view controller", then the scene
///    turns anyway), so it isn't used; none of them ever asks a view controller's
///    `prefersInterfaceOrientationLocked`.
/// 2. The READER's own layout (`HeldOrientation`, `HeldOrientationView`). Wherever the scene stands
///    outside the choice anyway, the reader lays itself out for the chosen orientation (pages, bars,
///    panels: everything inside the full-screen cover) and turns that a quarter or half turn, so
///    the text stands the chosen way on the hardware. The status bar, sheets, menus and keyboard are
///    the system's and follow the device. In an iPad window that doesn't fill the screen (Split
///    View, Stage Manager) the reader follows the device: the window isn't the screen.
///
/// Portrait and Landscape are how the DEVICE is held, so on the iPhone Duo they depend on the
/// display: UIKit's orientations there are each display's own, and the inner display stands
/// interface-PORTRAIT (tall) when the device is held LANDSCAPE. Portrait is the cover upright and,
/// unfolded, the open book (interface landscape, the spread); Landscape is the cover sideways and the
/// inner display tall (one page, or the tabletop when partly folded). So one choice keeps the text
/// the same way up on the hardware through a fold or an unfold.
@MainActor @Observable
final class OrientationLock {
    static let shared = OrientationLock()

    private(set) var held: ReaderOrientation = .device
    /// The scene was asked to turn and hasn't answered yet: the reader waits before turning its own
    /// layout, so on iPhone, which turns the scene, the pages never turn twice.
    private(set) var turnPending = false
    /// The kinds of display (with a fold, without) whose scene turned outside the mask, or didn't turn
    /// into it 0.8 s after asking, while held: there the reader turns its own layout at once.
    private(set) var declined: Set<Bool> = []
    @ObservationIgnored private weak var scene: UIWindowScene?
    @ObservationIgnored private var request = 0
    @ObservationIgnored private let log = Logger(subsystem: "io.sheafs.reader", category: "orientation")

    /// The supported orientations for a choice on a display with a fold or without. Follow Device
    /// is everything the app declares (UIKit leaves out what the device can't do, like upside down
    /// on a Face ID iPhone). Upside down counts as Portrait, so an iPad turned over still reads.
    nonisolated static func mask(for choice: ReaderOrientation, fold: Bool) -> UIInterfaceOrientationMask {
        let tall: UIInterfaceOrientationMask = [.portrait, .portraitUpsideDown]
        switch choice {
        case .device: return .all
        case .portrait: return fold ? .landscape : tall
        case .landscape: return fold ? tall : .landscape
        }
    }

    /// The choice lets the scene stand `orientation` on this display.
    nonisolated static func allows(_ choice: ReaderOrientation, fold: Bool, _ orientation: UIInterfaceOrientation) -> Bool {
        mask(for: choice, fold: fold).contains(UIInterfaceOrientationMask(orientation))
    }

    /// The interface orientation the choice stands in when nothing says which side: Portrait upright
    /// (on a fold display the spread as it stands with the device upright, landscape-left); Landscape
    /// with the device's top to the left (interface landscape-right; on the Duo's cover display that
    /// is hinge down; on its inner display the same hold is interface portrait).
    nonisolated static func upright(for choice: ReaderOrientation, fold: Bool) -> UIInterfaceOrientation {
        switch (choice, fold) {
        case (.portrait, true): .landscapeLeft
        case (.landscape, false): .landscapeRight
        default: .portrait
        }
    }

    /// The interface orientation that stands the right way up for a device orientation on this
    /// display (nil flat or unknown). On a fold display it is a quarter turn on: device portrait is
    /// the spread, interface landscape-left (both read off the Duo simulator).
    nonisolated static func interface(for device: UIDeviceOrientation, fold: Bool) -> UIInterfaceOrientation? {
        switch (device, fold) {
        case (.portrait, false): .portrait
        case (.portraitUpsideDown, false): .portraitUpsideDown
        // A device turned with its top to the LEFT shows the interface landscape-RIGHT.
        case (.landscapeLeft, false): .landscapeRight
        case (.landscapeRight, false): .landscapeLeft
        case (.portrait, true): .landscapeLeft
        case (.landscapeLeft, true): .portrait
        case (.portraitUpsideDown, true): .landscapeRight
        case (.landscapeRight, true): .portraitUpsideDown
        default: nil
        }
    }

    /// The orientation to ask the scene for, nil to stay: none while the interface is one the choice
    /// allows, else the one the device is turned to if the choice allows it, else `upright`.
    nonisolated static func target(for choice: ReaderOrientation, fold: Bool, interface: UIInterfaceOrientation,
                                   device: UIDeviceOrientation) -> UIInterfaceOrientation? {
        if choice == .device || (interface != .unknown && allows(choice, fold: fold, interface)) { return nil }
        if let turned = Self.interface(for: device, fold: fold), allows(choice, fold: fold, turned) { return turned }
        return upright(for: choice, fold: fold)
    }

    /// The mask UIKit gets for `scene` now (`SceneDelegate`).
    func mask(for scene: UIWindowScene) -> UIInterfaceOrientationMask {
        Self.mask(for: held, fold: Self.hasFold(scene))
    }

    /// Holds `scene` in `choice`; Follow Device lets it go. `reason` goes into the `[orientation]` line.
    func hold(_ choice: ReaderOrientation, in scene: UIWindowScene, reason: String) {
        self.scene = scene
        let wasHolding = held != .device
        held = choice
        declined = []
        if choice == .device {
            if wasHolding { UIDevice.current.endGeneratingDeviceOrientationNotifications() }
        } else if !wasHolding {
            // The device's own pose, to pick the side to turn to; UIKit reads it only while asked to.
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        }
        enforce(in: scene, reason: reason, always: true)
    }

    /// The reader closed: the scene follows the device again.
    func release(reason: String) {
        guard let scene else { return }
        hold(.device, in: scene, reason: reason)
    }

    /// Asks UIKit to re-read the mask, which turns the scene into it where the system honours it.
    /// After the scene moved (`always` false) it does nothing unless the scene landed outside it.
    func enforce(in scene: UIWindowScene, reason: String, always: Bool) {
        let fold = Self.hasFold(scene)
        let mask = Self.mask(for: held, fold: fold)
        let geometry = scene.effectiveGeometry
        let device = UIDevice.current.orientation
        let target = Self.target(for: held, fold: fold, interface: geometry.interfaceOrientation, device: device)
        guard always || target != nil else { return }
        note("hold \(held.rawValue) (\(reason)): fold=\(fold) mask=\(Self.name(mask)) turn to=\(target.map(Self.name) ?? "stay") "
             + "scene is \(Self.name(geometry.interfaceOrientation)) \(geometry.coordinateSpace.bounds.size) "
             + "device=\(Self.name(device)) declined=\(declined.contains(fold))")
        for controller in Self.controllers(in: scene) {
            controller.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        request += 1
        guard let target, !declined.contains(fold) else {
            turnPending = false
            return
        }
        // The scene turns within a few hundred ms where it does (`sceneMoved` ends the wait);
        // otherwise the reader stops waiting and turns its own layout.
        turnPending = true
        let id = request
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard id == self.request, self.turnPending else { return }
            self.turnPending = false
            self.declined.insert(fold)
            self.note("the scene didn't turn to \(Self.name(target)) in 0.8 s → the reader turns its own layout (fold=\(fold))")
        }
    }

    /// The scene moved (`SceneDelegate`): a turn landed, or the device turned the scene outside the
    /// mask, which the system does where it ignores the mask.
    func sceneMoved(_ scene: UIWindowScene) {
        guard held != .device else { return }
        let fold = Self.hasFold(scene)
        let interface = scene.effectiveGeometry.interfaceOrientation
        if interface != .unknown, !Self.allows(held, fold: fold, interface), !declined.contains(fold) {
            note("the scene turned to \(Self.name(interface)) outside the mask → the reader turns its own layout (fold=\(fold))")
            declined.insert(fold)
        }
        request += 1
        turnPending = false
        enforce(in: scene, reason: "the scene moved", always: false)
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
    /// page looks as it does held that way (folio above where the indicator would be). 🔴 Not the
    /// window's insets: inside the turned frame UIKit sums them as if nothing were turned (the Duo's
    /// inner display, turned 270°: bottom 34, where the indicator is on the reader's left) and
    /// SwiftUI's `safeAreaPadding` doesn't reach under the navigation stack; and turning the others
    /// brought in the system's bar strip (84 pt trailing on the inner display in landscape, 82 top in
    /// portrait), which the reader never sees with its bars hidden: a turned page started 84 pt low.
    var safeArea = EdgeInsets()

    /// What the reader does for `choice` with the scene standing `interface` on a display with a
    /// fold or without. `last`: the orientation it last stood in that the choice allows, so the pages
    /// keep to the side they were on; `canTurn`: the reader may turn its own layout (not while the
    /// system is still turning the scene, nor in a window that doesn't fill the screen).
    static func resolve(choice: ReaderOrientation, interface: UIInterfaceOrientation, last: UIInterfaceOrientation?,
                        window: CGSize, safeArea: EdgeInsets = EdgeInsets(), division: CGRect?, divisionIsActive: Bool,
                        canTurn: Bool) -> HeldOrientation {
        let fold = division != nil
        var held = HeldOrientation(turns: 0, interface: interface, window: window, division: division,
                                   divisionIsActive: divisionIsActive, safeArea: safeArea)
        guard canTurn, choice != .device, interface != .unknown,
              !OrientationLock.allows(choice, fold: fold, interface) else { return held }
        let target = last.flatMap { OrientationLock.allows(choice, fold: fold, $0) ? $0 : nil }
            ?? OrientationLock.upright(for: choice, fold: fold)
        held.turns = ((quarter(target) - quarter(interface)) % 4 + 4) % 4
        held.interface = target
        held.division = division.map(held.rect(fromWindow:))
        held.safeArea = held.insets(fromWindow: EdgeInsets(top: 0, leading: 0, bottom: safeArea.bottom, trailing: 0))
        held.safeArea.bottom = max(held.safeArea.bottom, safeArea.bottom)
        return held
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
/// Asks the scene to hold (`OrientationHold`), and where the scene stands outside the choice anyway,
/// draws the reader turned (`HeldOrientation`). 🔴 The same views either way (only the modifiers'
/// values change), so the reader keeps its state when it turns.
struct HeldOrientationView<Content: View>: View {
    @Environment(ReaderSettings.self) private var settings
    @ViewBuilder var content: Content
    @State private var pose = ScenePose()
    @State private var last: UIInterfaceOrientation?

    var body: some View {
        let lock = OrientationLock.shared
        let choice = settings.orientation
        let systemTurning = lock.turnPending && !lock.declined.contains(pose.division != nil)
        let held = HeldOrientation.resolve(choice: choice, interface: pose.interface, last: last, window: pose.window,
                                           safeArea: pose.safeArea, division: pose.division, divisionIsActive: pose.divisionIsActive,
                                           canTurn: pose.fillsScreen && !systemTurning)
        content
            .environment(\.heldOrientation, held.isTurned ? held : nil)
            // Turned, the overlays' safe area is the window's, turned (the pages take `held.safeArea`).
            .safeAreaPadding(held.isTurned ? held.safeArea : EdgeInsets())
            .frame(width: held.isTurned ? held.size.width : nil, height: held.isTurned ? held.size.height : nil)
            .rotationEffect(held.angle)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea(.container, edges: held.isTurned ? .all : [])
            .background {
                ScenePoseReader { pose = $0 }
                    .ignoresSafeArea()
            }
            .background { OrientationHold(choice: choice) }
            .onChange(of: LastKey(choice: choice, fold: pose.division != nil, interface: pose.interface), initial: true) { old, new in
                if old.choice != new.choice || old.fold != new.fold { last = nil }
                if new.choice != .device, OrientationLock.allows(new.choice, fold: new.fold, new.interface) { last = new.interface }
            }
            .onChange(of: held) { _, new in
                OrientationLock.shared.note("reader laid out as \(OrientationLock.name(new.interface)) turned \(new.turns * 90)° "
                    + "size=\(new.size) in a \(OrientationLock.name(pose.interface)) scene \(pose.window) safe=\(pose.safeArea) "
                    + "division=\(String(describing: new.division)) active=\(new.divisionIsActive) fills=\(pose.fillsScreen) "
                    + "choice=\(choice.rawValue) pending=\(lock.turnPending) declined=\(lock.declined.map { $0 ? "fold" : "no fold" }.sorted())")
            }
    }

    private struct LastKey: Equatable {
        var choice: ReaderOrientation
        var fold: Bool
        var interface: UIInterfaceOrientation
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
