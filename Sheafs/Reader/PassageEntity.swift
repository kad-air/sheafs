import AppIntents
import CoreTransferable
import OSLog
import UIKit

/// The reader's selection as an app entity, so that iOS 27's Ask Siri item in the selection menu
/// has the passage through the route Apple DOCUMENTS for views that draw their own content: the
/// pages' view answers `appEntityUIElementProvider` with this entity, marked selected, and Siri
/// loads its text through `Transferable` (App Intents, "Providing contextual cues to Apple
/// Intelligence and Siri"; WWDC26 278, menus and view annotations).
///
/// `SelectionTextInput` offers the same text to UIKit's own lookup of the first responder's
/// selection. That was the only route at first; UIKit read it in the tests, but Siri on a phone
/// was still reported to open with nothing.
nonisolated struct PassageEntity: AppEntity, Transferable {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Passage"
    static let defaultQuery = PassageQuery()

    let id: String
    // Computed over constants: `@Property` is mutable storage, which a nonisolated struct can't have
    // under the app's MainActor default isolation (it doesn't compile).
    private let passageText: String
    private let passageBook: String
    private let passageAuthor: String?
    @ComputedProperty(title: "Text") var text: String { passageText }
    @ComputedProperty(title: "Book") var bookTitle: String { passageBook }
    @ComputedProperty(title: "Author") var author: String? { passageAuthor }

    init(id: String, text: String, bookTitle: String, author: String?) {
        self.id = id
        passageText = text
        passageBook = bookTitle
        passageAuthor = author
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(String(text.prefix(80)))", subtitle: "\(bookTitle)")
    }

    /// The text alone, as Copy gives it.
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: { (passage: PassageEntity) -> String in
            PassageLog.logger.notice("passage exported: \(passage.text.utf16.count) UTF-16 units")
            return passage.text
        })
    }
}

/// Finds the passages offered lately: Siri asks by id, maybe after the menu and the selection are gone.
nonisolated struct PassageQuery: EntityQuery {
    func entities(for identifiers: [PassageEntity.ID]) async throws -> [PassageEntity] {
        let found = await OfferedPassages.passages(for: identifiers)
        PassageLog.logger.notice("passages asked for: \(identifiers.count), found \(found.count)")
        return found
    }
}

/// The last few passages the selection menu opened on, in memory only.
@MainActor
enum OfferedPassages {
    static let limit = 8
    private static var recent: [PassageEntity] = []

    static func offer(_ passage: PassageEntity) {
        recent.removeAll { $0.id == passage.id }
        recent.append(passage)
        if recent.count > limit { recent.removeFirst(recent.count - limit) }
    }

    static func passages(for identifiers: [String]) -> [PassageEntity] {
        identifiers.compactMap { id in recent.first { $0.id == id } }
    }
}

/// What the system asked for on the Ask Siri path (category `siri`; sizes only, never the text).
nonisolated enum PassageLog {
    static let logger = Logger(subsystem: "io.sheafs.reader", category: "siri")
}
