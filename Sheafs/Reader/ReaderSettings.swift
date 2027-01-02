import Foundation
import SheafsKit
import SwiftUI
import UIKit

enum ReaderTheme: String, CaseIterable, Codable, Identifiable {
    case paper, sepia, night, black, system
    var id: Self { self }
    var title: String {
        switch self {
        case .paper: "Paper"
        case .sepia: "Sepia"
        case .night: "Night"
        case .black: "Black"
        case .system: "Automatic"
        }
    }

    /// The themes with colours of their own: everything Automatic can stand for in Light or Dark.
    static let fixed: [ReaderTheme] = allCases.filter { $0 != .system }
}

enum ReaderFont: String, CaseIterable, Codable, Identifiable {
    case newYork, literata, georgia, palatino, charter, iowan, athelas, baskerville, ebGaramond, sanFrancisco, avenir, atkinson
    var id: Self { self }

    var title: String {
        switch self {
        case .newYork: "New York"
        case .literata: "Literata"
        case .georgia: "Georgia"
        case .palatino: "Palatino"
        case .charter: "Charter"
        case .iowan: "Iowan Old Style"
        case .athelas: "Athelas"
        case .baskerville: "Baskerville"
        case .ebGaramond: "EB Garamond"
        case .sanFrancisco: "San Francisco"
        case .avenir: "Avenir Next"
        case .atkinson: "Atkinson Hyperlegible Next"
        }
    }

    /// The families the app carries itself (Resources/Fonts, registered by `UIAppFonts` in
    /// project.yml), all under the SIL Open Font License, whose text ships beside them as
    /// `<licenseFile>.txt` and shows in Settings → About. Every other family is iOS's own.
    nonisolated static let bundled: [ReaderFont] = [.literata, .ebGaramond, .atkinson]

    /// The bundled licence's file name, nil for iOS's own fonts.
    nonisolated var licenseFile: String? {
        switch self {
        case .literata: "Literata-OFL"
        case .ebGaramond: "EBGaramond-OFL"
        case .atkinson: "AtkinsonHyperlegibleNext-OFL"
        default: nil
        }
    }

    /// EB Garamond keeps its Renaissance proportions: its lower case is 0.40 em tall where most of
    /// the others are 0.45 to 0.51, so at the same size it read as a size or two smaller.
    nonisolated var sizeScale: CGFloat { self == .ebGaramond ? 1.12 : 1 }

    /// A font of this family at the reader's `size` (drawn at `size` × `sizeScale`: never pass a
    /// `pointSize` back in), with optional traits. A family that isn't there falls back to the system font.
    nonisolated func font(size: CGFloat, bold: Bool = false, italic: Bool = false) -> UIFont {
        let size = size * sizeScale
        var traits: UIFontDescriptor.SymbolicTraits = []
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        let base: UIFontDescriptor
        switch self {
        case .newYork, .sanFrancisco:
            let system = UIFont.systemFont(ofSize: size).fontDescriptor
            base = (self == .newYork ? system.withDesign(.serif) : nil) ?? system
        default:
            base = UIFontDescriptor(fontAttributes: [.family: familyName])
        }
        let descriptor = traits.isEmpty ? base : (base.withSymbolicTraits(traits) ?? base)
        return UIFont(descriptor: descriptor, size: size)
    }

    nonisolated var familyName: String {
        switch self {
        case .newYork: "New York"
        case .literata: "Literata"
        case .georgia: "Georgia"
        case .palatino: "Palatino"
        case .charter: "Charter"
        case .iowan: "Iowan Old Style"
        case .athelas: "Athelas"
        case .baskerville: "Baskerville"
        case .ebGaramond: "EB Garamond"
        case .sanFrancisco: "San Francisco"
        case .avenir: "Avenir Next"
        case .atkinson: "Atkinson Hyperlegible Next"
        }
    }
}

enum ParagraphStyleChoice: String, CaseIterable, Codable, Identifiable {
    /// Classic book setting: no space between paragraphs, first lines indented.
    case indented
    /// Space between paragraphs, no indent.
    case spaced
    var id: Self { self }
    var title: String { self == .indented ? "Indented" : "Spaced" }
}

enum PageTurnStyle: String, CaseIterable, Codable, Identifiable {
    /// A leaf lifts, bends and falls over onto the facing page, like paper.
    case flip
    /// Pages slide across, like a scroll view.
    case slide
    var id: Self { self }
    var title: String { self == .flip ? "Flip" : "Slide" }
}

/// Which way the reader stands (`OrientationLock`): with the device, as it always did, or held at
/// any of the four quarter turns (0°, 90°, 180°, 270° clockwise from the device held upright), only
/// while a book is open. Each fixed choice names how the content sits on the HARDWARE, not the
/// screen's shape: on the iPhone Duo's inner display 0° is the open book (two pages side by side,
/// interface landscape-left) and 90° clockwise is one tall page (interface portrait), so folding or
/// unfolding keeps the text facing the same way in the hand.
enum ReaderOrientation: String, CaseIterable, Codable, Identifiable {
    case device
    /// 0°: upright on the hardware (cover display portrait; Duo inner display open spread).
    case portrait
    /// 90° clockwise from upright (cover display landscape-right; Duo inner display tall page).
    case landscapeRight
    /// 180° from upright (cover display upside down; Duo inner display upside-down spread).
    case portraitUpsideDown
    /// 270° clockwise from upright (cover display landscape-left; Duo inner display tall page upside down).
    case landscapeLeft

    var id: Self { self }

    /// The four fixed orientations, in clockwise order (each 90° clockwise from the last).
    nonisolated static let fixed: [ReaderOrientation] = [.portrait, .landscapeRight, .portraitUpsideDown, .landscapeLeft]

    /// Clockwise quarter turns from upright (0…3), nil for Follow Device.
    nonisolated var quarterTurns: Int? {
        switch self {
        case .device: nil
        case .portrait: 0
        case .landscapeRight: 1
        case .portraitUpsideDown: 2
        case .landscapeLeft: 3
        }
    }

    /// The fixed orientation at `quarter` clockwise quarter turns from upright (mod 4).
    nonisolated static func fixed(quarter: Int) -> ReaderOrientation {
        fixed[((quarter % 4) + 4) % 4]
    }

    /// The fixed orientation corresponding to `interface` on a display with or without a fold
    /// (nil when `interface` is `.unknown`).
    nonisolated static func from(interface: UIInterfaceOrientation, fold: Bool) -> ReaderOrientation? {
        guard interface != .unknown else { return nil }
        // On a fold display upright (0°) is interface landscape-left (quarter 3), so every fixed
        // orientation sits one quarter turn on from the display's own portrait.
        let q = HeldOrientation.quarter(interface)
        return fixed(quarter: fold ? q + 1 : q)
    }

    /// Advances 90° clockwise from this choice, or (while following the device) 90° clockwise from
    /// the orientation currently on screen (`currentInterface`, falling back to upright if unknown).
    nonisolated func rotatedClockwise(from currentInterface: UIInterfaceOrientation = .unknown, fold: Bool = false) -> ReaderOrientation {
        let base = quarterTurns ?? Self.from(interface: currentInterface, fold: fold)?.quarterTurns ?? 0
        return Self.fixed(quarter: base + 1)
    }

    var title: String {
        switch self {
        case .device: "Follow Device"
        case .portrait: "Upright"
        case .landscapeRight: "90° Clockwise"
        case .portraitUpsideDown: "Upside Down"
        case .landscapeLeft: "270° Clockwise"
        }
    }

    /// Short label for compact controls and badges.
    var shortTitle: String {
        switch self {
        case .device: "Auto"
        case .portrait: "0°"
        case .landscapeRight: "90°"
        case .portraitUpsideDown: "180°"
        case .landscapeLeft: "270°"
        }
    }

    /// The appearance sheet's footer for this choice.
    var footnote: String {
        switch self {
        case .device:
            "While a book is open, the pages turn with the device. Tap Rotate to turn the pages 90° clockwise and hold them there."
        case .portrait:
            "While a book is open, the pages stay upright, however the device is turned (on iPhone Duo's inner display: the open book). On iPad and iPhone Duo menus and sheets still turn."
        case .landscapeRight:
            "While a book is open, the pages stay turned 90° clockwise, however the device is turned (on iPhone Duo's inner display: one tall page). On iPad and iPhone Duo menus and sheets still turn."
        case .portraitUpsideDown:
            "While a book is open, the pages stay upside down, however the device is turned. Menus, sheets and the status bar still follow the device where iOS doesn't support upside down."
        case .landscapeLeft:
            "While a book is open, the pages stay turned 270° clockwise, however the device is turned (on iPhone Duo's inner display: one tall page). On iPad and iPhone Duo menus and sheets still turn."
        }
    }
}

/// User preferences for the reading surface, persisted in UserDefaults.
@Observable
final class ReaderSettings {
    var theme: ReaderTheme { didSet { save() } }
    /// What Automatic shows while the device is in Light mode, and in Dark mode. Never `.system`.
    var lightTheme: ReaderTheme { didSet { save() } }
    var darkTheme: ReaderTheme { didSet { save() } }
    var font: ReaderFont { didSet { save() } }
    var fontSize: Double { didSet { save() } }
    var lineHeight: Double { didSet { save() } }
    /// Each page's outer edge to the text (`PageMargins.side`).
    var sideMargin: Double { didSet { save() } }
    /// The page's top edge to the text; the bottom moves with it (`PageMargins.vertical`).
    var verticalMargin: Double { didSet { save() } }
    /// On a spread, each page's edge at the fold to the text (`PageMargins.gutter`).
    var gutter: Double { didSet { save() } }
    var justified: Bool { didSet { save() } }
    var hyphenate: Bool { didSet { save() } }
    var paragraphStyle: ParagraphStyleChoice { didSet { save() } }
    /// How long the screen stays on after the last page turn or touch (`ScreenAwake`).
    var screenAwake: ScreenAwakeWindow { didSet { save() } }
    var tapToTurn: Bool { didSet { save() } }
    /// The colour the next highlight takes (the last one used).
    var highlightColor: HighlightColor { didSet { save() } }
    var pageTurn: PageTurnStyle { didSet { save() } }
    /// Volume down turns to the next page, up to the previous (`VolumeButtonPager`). Off by default:
    /// it takes the buttons away from the volume while a book is open.
    var volumeButtonsTurn: Bool { didSet { save() } }
    /// Hands-free page turning (`HandsFree`), all off by default: "next" and "back" said aloud
    /// (the microphone is on while a book is open), and raising the chin with AirPods in.
    var voiceTurns: Bool { didSet { save() } }
    var chinTurns: Bool { didSet { save() } }
    /// The page timer's pace. Whether it runs is the open book's, never saved.
    var autoTurnWordsPerMinute: Double { didSet { save() } }
    /// The reader's Ask button: questions answered by the on-device model from the text read so
    /// far (`AskModel`). Off by default: it needs Apple Intelligence and summarises chapters in
    /// the background while a book is open.
    var askEnabled: Bool { didSet { save() } }
    /// Held in portrait or landscape while a book is open, else with the device (`OrientationLock`).
    var orientation: ReaderOrientation { didSet { save() } }

    private static let key = "reader.settings.v1"

    struct Stored: Codable {
        var theme = ReaderTheme.system
        /// A `ReaderFont.rawValue` every build knows (`legacyFont`): builds up to 0.3 decode this as
        /// their own enum, and a font they don't have would fail the decode and reset every setting.
        var font = ReaderFont.newYork.rawValue
        var fontSize = 19.0
        var lineHeight = 1.4
        /// The one margin from before there were three (`sideMargin`, `gutter`, `verticalMargin`):
        /// read only to migrate settings saved without them; still written (as the side margin) so
        /// an older build reading these settings decodes them.
        var margin = 24.0
        var justified = false
        var hyphenate = true
        var paragraphStyle = ParagraphStyleChoice.indented
        /// Superseded by `screenAwakeMinutes`; still written (false for Off) so an older build
        /// reading these settings decodes them.
        var keepScreenAwake = true
        var tapToTurn = true
        // Optional: settings saved before this key existed must still decode.
        var highlightColor: HighlightColor?
        var pageTurn: PageTurnStyle?
        var volumeButtonsTurn: Bool?
        var lightTheme: ReaderTheme?
        var darkTheme: ReaderTheme?
        var askEnabled: Bool?
        /// `ScreenAwakeWindow.rawValue`. An Int, not the enum: an unknown value in a stored enum
        /// would fail the whole decode.
        var screenAwakeMinutes: Int?
        var sideMargin: Double?
        var gutter: Double?
        var verticalMargin: Double?
        /// `ReaderOrientation.rawValue`. A String, not the enum, for the same reason as
        /// `screenAwakeMinutes`: a value a later build adds must not fail the whole decode here.
        var orientation: String?
        /// The font as chosen, `ReaderFont.rawValue`; wins over `font`, which older builds read.
        var typeface: String?
        var voiceTurns: Bool?
        /// `chinTurns`; the first builds with it read a sideways tilt.
        var tiltTurns: Bool?
        var autoTurnWordsPerMinute: Double?
    }

    init() {
        let stored = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        theme = stored.theme
        lightTheme = stored.lightTheme.flatMap { $0 == .system ? nil : $0 } ?? .paper
        darkTheme = stored.darkTheme.flatMap { $0 == .system ? nil : $0 } ?? .night
        font = Self.font(stored)
        fontSize = stored.fontSize
        lineHeight = stored.lineHeight
        let margins = Self.margins(stored)
        sideMargin = margins.side
        gutter = margins.gutter
        verticalMargin = margins.vertical
        justified = stored.justified
        hyphenate = stored.hyphenate
        paragraphStyle = stored.paragraphStyle
        screenAwake = Self.screenAwake(minutes: stored.screenAwakeMinutes, keepScreenAwake: stored.keepScreenAwake)
        tapToTurn = stored.tapToTurn
        highlightColor = stored.highlightColor ?? .yellow
        pageTurn = stored.pageTurn ?? .flip
        volumeButtonsTurn = stored.volumeButtonsTurn ?? false
        askEnabled = stored.askEnabled ?? false
        voiceTurns = stored.voiceTurns ?? false
        chinTurns = stored.tiltTurns ?? false
        autoTurnWordsPerMinute = stored.autoTurnWordsPerMinute ?? PagePace.standard
        orientation = Self.orientation(stored.orientation)
        print("[theme] settings loaded: theme \(theme), Automatic = \(lightTheme) in Light, \(darkTheme) in Dark")
        if stored.sideMargin == nil || stored.gutter == nil || stored.verticalMargin == nil {
            // Once: from now on the three keys are saved and the old one is ignored.
            print("[margins] migrated the one margin \(stored.margin) → side \(sideMargin), gutter \(gutter), "
                + "top and bottom \(verticalMargin)")
            save()
        }
    }

    private func save() {
        let stored = Stored(theme: theme, font: Self.legacyFont(font), fontSize: fontSize, lineHeight: lineHeight, margin: sideMargin,
                            justified: justified, hyphenate: hyphenate, paragraphStyle: paragraphStyle,
                            keepScreenAwake: screenAwake != .off, tapToTurn: tapToTurn, highlightColor: highlightColor,
                            pageTurn: pageTurn, volumeButtonsTurn: volumeButtonsTurn,
                            lightTheme: lightTheme, darkTheme: darkTheme, askEnabled: askEnabled,
                            screenAwakeMinutes: screenAwake.rawValue,
                            sideMargin: sideMargin, gutter: gutter, verticalMargin: verticalMargin,
                            orientation: orientation.rawValue, typeface: font.rawValue,
                            voiceTurns: voiceTurns, tiltTurns: chinTurns, autoTurnWordsPerMinute: autoTurnWordsPerMinute)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    /// The stored window, else the old "Keep screen awake" switch: on (it held the screen on for as
    /// long as a book was open) becomes the standard window, off stays off.
    static func screenAwake(minutes: Int?, keepScreenAwake: Bool) -> ScreenAwakeWindow {
        if let minutes, let window = ScreenAwakeWindow(rawValue: minutes) { return window }
        return keepScreenAwake ? .standard : .off
    }

    /// The stored orientation; `"landscape"` from an earlier build maps to 90° clockwise
    /// (`landscapeRight`, its old upright side). Missing or unknown values follow the device.
    static func orientation(_ stored: String?) -> ReaderOrientation {
        if stored == "landscape" { return .landscapeRight }
        return stored.flatMap(ReaderOrientation.init(rawValue:)) ?? .device
    }

    /// The stored font. One this build doesn't have (Times New Roman, dropped in 0.4, or a later
    /// build's) becomes New York, and nothing else in the settings is lost.
    static func font(_ stored: Stored) -> ReaderFont {
        ReaderFont(rawValue: stored.typeface ?? stored.font) ?? .newYork
    }

    /// What the old `font` key says: the font itself where builds up to 0.3 have it, else New York.
    static func legacyFont(_ font: ReaderFont) -> String {
        switch font {
        case .literata, .athelas, .ebGaramond, .atkinson: ReaderFont.newYork.rawValue
        default: font.rawValue
        }
    }

    /// The three margins as saved, else (settings saved while there was ONE margin) what that one
    /// drew: it was the side margin AND each page's half of a spread's gutter (one value on both
    /// sides of each page), and the top and bottom were fixed at today's least. So the page looks
    /// exactly as it did.
    static func margins(_ stored: Stored) -> PageMargins {
        PageMargins(side: stored.sideMargin ?? stored.margin, gutter: stored.gutter ?? stored.margin,
                    vertical: stored.verticalMargin ?? Double(PageMargins.standard.vertical))
    }

    var margins: PageMargins { PageMargins(side: sideMargin, gutter: gutter, vertical: verticalMargin) }

    /// The colours of `theme` (the current one by default) while the DEVICE is in `system` mode.
    /// 🔴 Pass the device's scheme, never the reader's forced one: Automatic with a dark Light-mode
    /// theme forces `.dark`, and resolving from that would flip to the Dark-mode theme.
    func palette(_ theme: ReaderTheme? = nil, system: ColorScheme) -> ReaderPalette {
        ReaderPalette.resolve(theme ?? self.theme, system: system, light: lightTheme, dark: darkTheme)
    }

    /// Everything the typesetter needs, as a value (so caches can key on it).
    func typesetStyle(system: ColorScheme, language: String?) -> TypesetStyle {
        TypesetStyle(font: font, fontSize: fontSize, lineHeight: lineHeight, justified: justified,
                     hyphenate: hyphenate, paragraphStyle: paragraphStyle,
                     palette: palette(system: system), language: language)
    }
}

/// The ranges and grids the appearance controls share, so the quick menu's buttons and the detailed
/// sheet's sliders land on the same values.
extension ReaderSettings {
    nonisolated static let fontSizeRange: ClosedRange<Double> = 12 ... 32
    nonisolated static let fontSizeGrid = 1.0
    nonisolated static let lineHeightRange: ClosedRange<Double> = 1.1 ... 1.9
    nonisolated static let lineHeightGrid = 0.05
    /// Side margins and the gutter (each page's half of it): the one margin's old range, so every
    /// saved value carries over. 8 pt keeps the text off the display's rounded edge and the fold.
    nonisolated static let marginRange: ClosedRange<Double> = 8 ... 56
    /// Top and bottom: the least is what the running head and folio need (the fixed margins before
    /// there was a setting, `PageLayout.headerHeight`); the most adds 48 pt above and below the text.
    nonisolated static let verticalMarginRange: ClosedRange<Double> = 36 ... 84
    nonisolated static let marginGrid = 2.0

    /// `value` moved by `steps` grid steps: snapped to the grid that starts at the range's lower bound
    /// (an off-grid value from an older build first rounds to the nearest grid point), then clamped.
    nonisolated static func step(_ value: Double, by steps: Int, grid: Double, in range: ClosedRange<Double>) -> Double {
        let index = ((value - range.lowerBound) / grid).rounded() + Double(steps)
        let moved = range.lowerBound + index * grid
        // Strip float noise (1.1 + 7 × 0.05 = 1.4500000000000002) so values compare and persist cleanly.
        let clean = (moved * 1_000_000).rounded() / 1_000_000
        return min(max(clean, range.lowerBound), range.upperBound)
    }
}
