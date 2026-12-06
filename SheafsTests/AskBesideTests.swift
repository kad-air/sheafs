import Testing
import Foundation
import UIKit
import SwiftUI
import SheafsKit
@testable import Sheafs

private final class BundleMarker {}

/// Ask opening and closing beside the book on the Duo's inner display, the pager's side of it: the
/// selection menu's Ask says whether the passage is on the spread's LEFT page (Ask then pushes that
/// page over, the position staying the right page's), the lone page beside Ask can be the page
/// BEFORE the position's, and on closing the pager says where the page on screen lands in the
/// spread: the left page (it slides back) or the right (it stays, the pane uncovers the left).
@MainActor
struct AskBesideTests {
    /// Alice on the inner display as a spread, the position at the start of a page with a page
    /// before it in the same chapter.
    static func spreadPager() async throws -> (PagerController, BookSession, UIWindow, PageLayout, ReadingLocation) {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "alice-epub3", withExtension: "epub"))
        let book = Book(title: "Alice", author: nil, language: "en", fileSize: 1, partialMD5: nil, hasCover: false)
        let session = BookSession(book: book, fileURL: url)
        await session.load()
        #expect(session.isReady)
        let spread = AskPresentationTests.layout(size: AskPresentationTests.inner, fold: AskPresentationTests.hinge, active: false)
        #expect(spread.isSpread)
        session.configure(style: ReaderEngineTests.style, textSize: spread.textSize)
        let chapter = try #require(session.paginatedChapter(2))
        #expect(chapter.pageCount > 4, "chapter 2 needs a few pages")
        let position = ReadingLocation(spineIndex: 2, textOffset: chapter.range(ofPage: 3).location)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: AskPresentationTests.inner)
        let controller = PagerController(session: session)
        controller.pageTurn = .slide
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.apply(layout: spread, palette: .paper, location: position, animated: false)
        controller.currentSpread?.loadViewIfNeeded()
        controller.view.layoutIfNeeded()
        return (controller, session, window, spread, position)
    }

    /// The pages on screen, as (spine, page) pairs.
    static func shown(_ controller: PagerController) -> [PageSlot?] { controller.currentSpread?.slots ?? [] }

    @Test func theSelectionMenusAskSaysWhichPageThePassageIsOn() async throws {
        let (controller, _, window, _, _) = try await Self.spreadPager()
        defer { window.isHidden = true }
        controller.offersAsk = true
        controller.askAvailable = { true }
        var actions: [SelectionAction] = []
        controller.onSelectionAction = { actions.append($0) }

        #expect(controller.selectSentence(atFraction: 0.5, leftPage: true))
        controller.askAboutSelection()
        #expect(controller.selectSentence(atFraction: 0.5))
        controller.askAboutSelection()
        let sides = actions.compactMap { action -> Bool? in
            if case .ask(_, _, let onLeftPage) = action { return onLeftPage }
            return nil
        }
        #expect(sides == [true, false], "left page, then right page: \(actions)")
    }

    @Test func besideAskThePushedPageIsThePageBeforeAndLandsLeft() async throws {
        let (controller, _, window, spread, position) = try await Self.spreadPager()
        defer { window.isHidden = true }
        let spreadSlots = Self.shown(controller)
        #expect(spreadSlots.count == 2)
        let (left, right) = (try #require(spreadSlots[0]), try #require(spreadSlots[1]))
        let single = AskPresentation.choose(for: spread, division: AskPresentationTests.hinge,
                                            window: AskPresentationTests.inner).pages(spread)
        #expect(single.pageFrames.count == 1)

        // Covered: the right page alone; it stays the right page on closing.
        controller.apply(layout: single, palette: .paper, location: position, animated: false)
        #expect(Self.shown(controller) == [right])
        #expect(!controller.shownPageLandsLeft(inSpreadAt: position))

        // Pushed (a passage on the left page): the left page alone, the position unchanged; it goes
        // back to the left on closing.
        controller.apply(layout: single, palette: .paper, location: position, showsPageBefore: true, animated: false)
        #expect(Self.shown(controller) == [left])
        #expect(controller.shownPageLandsLeft(inSpreadAt: position))

        // 🔴 Every SwiftUI update re-applies: pushed, the pager must not re-show its page each time
        // (that would clear a selection on every update), though it shows another page than the position's.
        let pushed = try #require(controller.currentSpread)
        controller.apply(layout: single, palette: .paper, location: position, showsPageBefore: true, animated: false)
        #expect(controller.currentSpread === pushed, "re-applying the same state rebuilt the page")

        // A turn forward lands on the position's own page (the reader drops `showsPageBefore`): it
        // is the right page of its spread, so closing uncovers.
        controller.apply(layout: single, palette: .paper, location: position, animated: false)
        #expect(Self.shown(controller) == [right])
        #expect(!controller.shownPageLandsLeft(inSpreadAt: position))

        // Closed: the spread as before, the position on the right.
        controller.apply(layout: spread, palette: .paper, location: position, animated: false)
        #expect(Self.shown(controller) == [left, right])
    }

    @Test func aSpreadNeverLandsLeft() async throws {
        let (controller, _, window, _, position) = try await Self.spreadPager()
        defer { window.isHidden = true }
        // Two pages up (Ask closed, or floating): nothing to slide.
        #expect(!controller.shownPageLandsLeft(inSpreadAt: position))
    }
}
