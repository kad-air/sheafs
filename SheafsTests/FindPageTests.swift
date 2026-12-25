import Testing
import Foundation
import UIKit
import SheafsKit
@testable import Sheafs

/// Find My Page from pixels to a place: pages of Alice drawn as print, read by the real recogniser.
/// (Print pages, misreadings and other books: SheafsKit's `PageFinderTests`; the whole app:
/// `scripts/check-find-page`.)
@MainActor
struct FindPageTests {
    static let spine = 5 // Chapter IV
    static let pageSize = CGSize(width: 1000, height: 1500)

    /// A page of `text` under a running head, and how much of the text fitted.
    private static func draw(_ text: String, at x: CGFloat) -> Int {
        let style = NSMutableParagraphStyle()
        style.hyphenationFactor = 1
        style.alignment = .justified
        let font = UIFont(name: "Georgia", size: 30)!
        ("ALICE IN WONDERLAND 57" as NSString).draw(at: CGPoint(x: x + 300, y: 40), withAttributes: [.font: font.withSize(22)])
        let storage = NSTextStorage(string: text, attributes: [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: style])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: pageSize.width - 200, height: pageSize.height - 200))
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let glyphs = layout.glyphRange(for: container)
        layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: x + 100, y: 100))
        return layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil).length
    }

    /// `pages` facing pages of the chapter from `offset` on.
    private static func photo(_ chapter: Chapter, from offset: Int, pages: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: pageSize.width * CGFloat(pages), height: pageSize.height)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(white: 0.95, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            var rest = chapter.plainText as NSString
            rest = rest.substring(from: offset) as NSString
            for page in 0 ..< pages {
                let shown = draw(rest as String, at: pageSize.width * CGFloat(page))
                rest = rest.substring(from: shown) as NSString
            }
        }
    }

    /// The start of the first long paragraph past the middle of the chapter.
    private static func paragraph(of chapter: Chapter) throws -> Int {
        try #require(chapter.blocks.first { $0.textOffset > chapter.textLength / 3 && $0.textLength > 300 }).textOffset
    }

    @Test(arguments: [1, 2]) func aPrintedPageIsFound(pages: Int) async throws {
        let session = try await FindInBookTests.alice()
        let chapter = session.chapters[Self.spine]
        let offset = try Self.paragraph(of: chapter)
        let image = try #require(Self.photo(chapter, from: offset, pages: pages).cgImage)
        let columns = PageColumns.columns(of: try await PhotoText.lines(in: image, language: "en"))
        #expect(columns.count == pages)
        guard case .found(let match) = PageFinder(chapters: session.chapters).find(columns: columns) else {
            Issue.record("not found in \(columns)")
            return
        }
        #expect(match.spineIndex == Self.spine)
        #expect(abs(match.opening.lowerBound - offset) < 40, "\(match.opening) for a page starting at \(offset)")
    }

    @Test func aSidewaysPhotoSettlesAndAFreshStartForgetsIt() async throws {
        let session = try await FindInBookTests.alice()
        let chapter = session.chapters[Self.spine]
        let offset = try Self.paragraph(of: chapter)
        let upright = Self.photo(chapter, from: offset, pages: 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let sideways = UIGraphicsImageRenderer(size: CGSize(width: upright.size.height, height: upright.size.width), format: format).pngData { context in
            context.cgContext.translateBy(x: upright.size.height, y: 0)
            context.cgContext.rotate(by: .pi / 2)
            upright.draw(at: .zero)
        }
        let model = FindPageModel(session: session)
        model.begin()
        model.read { sideways }
        #expect(model.status == .readingPhoto)
        for _ in 0 ..< 600 where model.found == nil && model.status == .readingPhoto { try await Task.sleep(for: .milliseconds(50)) }
        let match = try #require(model.found, "\(model.status)")
        #expect(match.spineIndex == Self.spine && abs(match.opening.lowerBound - offset) < 40)
        model.begin()
        #expect(model.found == nil && model.status == .looking(.nothing))
    }

    @Test func aPhotoThatIsNoPageSaysSo() async throws {
        let model = FindPageModel(session: try await FindInBookTests.alice())
        model.begin()
        model.read { Data("not a picture".utf8) }
        for _ in 0 ..< 200 where model.status == .readingPhoto { try await Task.sleep(for: .milliseconds(50)) }
        guard case .photoFailed = model.status else {
            Issue.record("\(model.status)")
            return
        }
        #expect(model.found == nil)
    }
}
