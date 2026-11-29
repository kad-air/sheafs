import SwiftUI

/// A reserved region of the display (the iPhone Duo's fold or its cover camera) as plain values.
struct DisplayRegion: Equatable {
    var frame: CGRect
    var isActive: Bool
}

extension GeometryProxy {
    /// The fold, local to the proxy. `reservedRegions` is iOS 27.1, which is the iPhone Duo's own
    /// release: every other iPhone and iPad goes from 27.0 to 27.2, and on 27.0 there is no fold
    /// to report. `includeInactive` adds the fold of a display lying flat.
    func divisions(includeInactive: Bool = true) -> [DisplayRegion] {
        guard #available(iOS 27.1, *) else { return [] }
        let options: ReservedRegion.QueryOptions = includeInactive ? [.includeInactive] : []
        return reservedRegions(kind: .division, options: options).map { DisplayRegion(frame: $0.frame, isActive: $0.isActive) }
    }

    /// The camera hole and the strip around it on the Duo's cover display, local to the proxy;
    /// none before iOS 27.1 (see `divisions`).
    func occlusions(includeInactive: Bool = true) -> [DisplayRegion] {
        guard #available(iOS 27.1, *) else { return [] }
        let options: ReservedRegion.QueryOptions = includeInactive ? [.includeInactive] : []
        return reservedRegions(kind: .occlusion, options: options).map { DisplayRegion(frame: $0.frame, isActive: $0.isActive) }
    }
}

extension UIView {
    /// The display this view is on folds (the Duo's inner display, flat or not), from UIKit's own
    /// reserved regions: `OrientationLock` needs it where no GeometryProxy is, the moment the scene
    /// moves between the Duo's displays. Never before iOS 27.1 (see `GeometryProxy.divisions`).
    var displayHasFold: Bool { foldRegion != nil }

    /// The fold in this view's coordinates, active or not (`HeldOrientationView`, which sits outside
    /// the reader it turns, so no GeometryProxy of the reader's sees the scene's own); nil before
    /// iOS 27.1 or on a display without one.
    var foldRegion: DisplayRegion? {
        guard #available(iOS 27.1, *),
              let region = reservedRegions(kind: .division, options: [.includeInactive]).first else { return nil }
        return DisplayRegion(frame: region.frame, isActive: !reservedRegions(kind: .division).isEmpty)
    }
}
