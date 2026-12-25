import OSLog
import UIKit

/// The system's magnifier (`UITextLoupeSession`) over the text being selected, while the finger is
/// down: the long press that selects words, and a drag of either selection handle. UIKit shows it
/// by itself only in its own text views; the pages are drawn by hand, so the pager asks for it.
@MainActor
final class SelectionLoupe {
    private var session: UITextLoupeSession?
    private let log = Logger(subsystem: "io.sheafs.reader", category: "pager")

    /// Shows the magnifier at `point` of `view`. UIKit may decline, and then there is none until the next `begin`.
    func begin(at point: CGPoint, in view: UIView) {
        end()
        session = UITextLoupeSession.begin(at: point, fromSelectionWidgetView: nil, in: view)
        if session == nil { log.notice("UIKit declined the selection magnifier") }
    }

    /// Follows the finger; does nothing while no magnifier is up.
    func move(to point: CGPoint) {
        session?.move(to: point, withCaretRect: .null, trackingCaret: false)
    }

    func end() {
        session?.invalidate()
        session = nil
    }

    /// What to magnify for a finger at `finger` selecting the character drawn in `character` (both
    /// in one view's coordinates): the middle of that character's LINE, since the finger can be
    /// below it (a handle's knob is) or in the margin, and along the line the finger itself, so
    /// the magnifier glides instead of hopping between letters. In something taller than a line (a
    /// picture, a table row) it follows the finger down too. The finger alone if nothing is drawn there.
    static func point(finger: CGPoint, character: CGRect?) -> CGPoint {
        guard let character, !character.isNull else { return finger }
        let reach: CGFloat = 24
        let edge = min(character.height / 2, 14)
        return CGPoint(x: min(max(finger.x, character.minX - reach), character.maxX + reach),
                       y: min(max(finger.y, character.minY + edge), character.maxY - edge))
    }
}
