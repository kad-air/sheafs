import Foundation
import Testing
@testable import SheafsKit

/// Finding the place a photographed page shows. The pages are Pride's real PRINT pages (its page
/// list says where each starts), set the way a printed page is (running head, page number, lines
/// broken with hyphens) and misread the way a recogniser misreads.
@Suite("Page finder")
struct PageFinderTests {
    private static func chapters(_ epub: String) throws -> (book: EPUBBook, chapters: [Chapter]) {
        let book = try EPUBBook(url: TextFixture.epubURL(epub))
        let converter = XHTMLConverter()
        return (book, try book.spine.map { converter.convert(try book.data(for: $0.item)) })
    }

    private struct PrintPage {
        var label: String
        var spine: Int
        var offset: Int
        var text: String
    }

    /// Pride's print pages that hold a page's worth of words in one chapter file.
    private static func pridePages() throws -> (finder: PageFinder, chapters: [Chapter], pages: [PrintPage]) {
        let (book, chapters) = try chapters("pride-epub2.epub")
        let reference = ReferencePages(book: book, chapters: chapters)
        #expect(reference.source == .pageList)
        var pages: [PrintPage] = []
        for (page, next) in zip(reference.pages, reference.pages.dropFirst()) where page.spineIndex == next.spineIndex {
            let text = (chapters[page.spineIndex].plainText as NSString)
                .substring(with: NSRange(location: page.offset, length: next.offset - page.offset))
            // A few entries stand for several pages (plates the list skips): not one photo's text.
            if (60 ... 600).contains(PageWords.words(in: text).count) {
                pages.append(PrintPage(label: page.label, spine: page.spineIndex, offset: page.offset, text: text))
            }
        }
        return (PageFinder(chapters: chapters), chapters, pages)
    }

    /// The page as lines of about `width` characters, some broken inside a word, under a running
    /// head and over a page number; `errors` is the share of words misread.
    private static func printed(_ page: PrintPage, width: Int = 55, errors: Double = 0, random: inout SeededRandom) -> [String] {
        var lines = ["\(page.label) PRIDE AND PREJUDICE"]
        var line = ""
        for word in page.text.split(whereSeparator: \.isWhitespace) {
            var word = String(word)
            if Double.random(in: 0 ..< 1, using: &random) < errors {
                let at = word.index(word.startIndex, offsetBy: Int.random(in: 0 ..< word.count, using: &random))
                word.replaceSubrange(at ... at, with: ["rn", "l", "", "c", " "].randomElement(using: &random)!)
            }
            if line.count + word.count + 1 > width {
                if word.count > 7, word.allSatisfy(\.isLetter) {
                    lines.append(line + " " + word.prefix(4) + "-")
                    line = String(word.dropFirst(4))
                } else {
                    lines.append(line)
                    line = word
                }
            } else {
                line += (line.isEmpty ? "" : " ") + word
            }
        }
        return lines + [line, page.label]
    }

    /// Words of the chapter between two offsets.
    private static func words(_ chapter: Chapter, from a: Int, to b: Int) -> Int {
        let text = chapter.plainText as NSString
        return PageWords.words(in: text.substring(with: NSRange(location: min(a, b), length: abs(a - b)))).count
    }

    @Test("print pages of Pride (all of them lightly misread) are found, at the words it starts with", arguments: [0, 0.05, 0.15])
    func pridePrintPages(errors: Double) throws {
        let (finder, chapters, all) = try Self.pridePages()
        #expect(all.count > 400)
        let pages = errors == 0.05 ? all : stride(from: 0, to: all.count, by: 4).map { all[$0] }
        var random = SeededRandom(seed: 7)
        var exact = 0
        for page in pages {
            let result = finder.find(columns: [Self.printed(page, errors: errors, random: &random)])
            guard case .found(let match) = result else {
                Issue.record("page \(page.label): \(result)")
                continue
            }
            #expect(match.spineIndex == page.spine, "page \(page.label)")
            guard match.spineIndex == page.spine else { continue }
            let off = Self.words(chapters[page.spine], from: page.offset, to: match.opening.lowerBound)
            #expect(off <= 25, "page \(page.label) is \(off) words off")
            if off <= 3 { exact += 1 }
        }
        #expect(Double(exact) >= Double(pages.count) * (errors > 0.1 ? 0.6 : 0.85), "\(exact) of \(pages.count) at the first words")
    }

    @Test("an open book goes to its left page; a sliver of the facing page doesn't")
    func openBook() throws {
        let (finder, chapters, pages) = try Self.pridePages()
        var random = SeededRandom(seed: 3)
        for (left, right) in zip(pages, pages.dropFirst()).filter({ Int($0.0.label)?.isMultiple(of: 4) == true }) where left.spine == right.spine && right.offset == left.offset + left.text.utf16.count {
            guard left.text.count > 900, right.text.count > 900 else { continue }
            let a = Self.printed(left, errors: 0.03, random: &random), b = Self.printed(right, errors: 0.03, random: &random)
            for (columns, page) in [([a, b], left), ([a.map { String($0.suffix(16)) }, b], right)] {
                guard case .found(let match) = finder.find(columns: columns) else {
                    Issue.record("page \(page.label) not found")
                    continue
                }
                let off = Self.words(chapters[page.spine], from: page.offset, to: match.opening.lowerBound)
                #expect(match.spineIndex == page.spine && off <= 25, "page \(page.label) is \(off) words off, evidence \(match.evidence)")
            }
        }
    }

    @Test("a few lines are enough")
    func fewLines() throws {
        let (finder, _, pages) = try Self.pridePages()
        var random = SeededRandom(seed: 1)
        var found = 0
        for page in pages {
            let lines = Self.printed(page, random: &random)
            if case .found(let match) = finder.find(columns: [Array(lines[3 ..< 6])]), match.spineIndex == page.spine { found += 1 }
        }
        #expect(Double(found) >= Double(pages.count) * 0.97, "\(found) of \(pages.count)")
    }

    @Test("pages of another book are never found")
    func anotherBook() throws {
        let (_, _, pages) = try Self.pridePages()
        let alice = PageFinder(chapters: try Self.chapters("alice-epub3.epub").chapters)
        var random = SeededRandom(seed: 5)
        var most = 0
        for page in pages {
            switch alice.find(columns: [Self.printed(page, random: &random)]) {
            case .found(let match): Issue.record("page \(page.label) found in Alice: \(match)")
            case .unsure(let matches): most = max(most, matches[0].evidence)
            case .notFound, .tooLittleText: break
            }
        }
        #expect(most < PageFinder.certainEvidence)
    }

    private static func finder(_ bodies: String...) -> PageFinder {
        PageFinder(chapters: bodies.map { XHTMLConverter().convert(Data("<html><body>\($0)</body></html>".utf8)) })
    }

    @Test("a passage the book repeats is offered at each place")
    func repeated() throws {
        let passage = "<p>It was the custom of the house that nobody spoke before the lamps were lit and the shutters closed.</p>"
        let filler = "<p>" + (0 ..< 200).map { "word\($0)" }.joined(separator: " ") + "</p>"
        let finder = Self.finder(passage + filler, filler.replacingOccurrences(of: "word", with: "term") + passage)
        guard case .unsure(let matches) = finder.find(columns: [["It was the custom of the house that nobody", "spoke before the lamps were lit and"]]) else {
            Issue.record("not offered")
            return
        }
        #expect(Set(matches.map(\.spineIndex)) == [0, 1])
    }

    @Test("too little text, and text that isn't there")
    func nothing() {
        let finder = Self.finder("<p>It was the custom of the house that nobody spoke before the lamps were lit.</p>")
        #expect(finder.find(columns: []) == .tooLittleText)
        #expect(finder.find(columns: [["CHAPTER IV", "42"]]) == .tooLittleText)
        #expect(finder.find(columns: [["Nothing of this sort is written anywhere in the book"]]) == .notFound)
        #expect(PageFinder(chapters: []).find(columns: [["It was the custom of the house that"]]) == .notFound)
    }

    @Test("the opening covers the page's first words, by the chapter's offsets")
    func opening() throws {
        let chapter = XHTMLConverter().convert(Data("""
        <html><body><h1>One</h1><p>Before 😀 it. “Don’t you see,” said the café\u{0301} owner, “that the beautiful lamp is broken again tonight?”</p></body></html>
        """.utf8))
        let finder = PageFinder(chapters: [chapter])
        let lines = ["dont you see, said the cafe owner, that the beau-", "tiful lamp is broken again tonight"]
        guard case .found(let match) = finder.find(columns: [lines]) else {
            Issue.record("not found")
            return
        }
        #expect(chapter.displayText(in: match.opening) == "Don’t you see,” said the café\u{0301} owner, “that")
        #expect(match.evidence == 13) // 15 words: the hyphenated one joined
    }

    @Test("Japanese, written without spaces")
    func japanese() {
        let finder = Self.finder("<p>吾輩は猫である。名前はまだ無い。どこで生れたかとんと見当がつかぬ。</p>")
        guard case .found(let match) = finder.find(columns: [["名前はまだ無い。どこで生", "れたかとんと見当がつかぬ。"]]) else {
            Issue.record("not found")
            return
        }
        #expect(match.opening.lowerBound == 8)
    }
}

/// The lines of a photo in reading order.
@Suite("Page columns")
struct PageColumnsTests {
    /// `count` lines of a page 500 wide whose left edge is at `x`, turned by `slant` about the origin.
    private static func page(_ name: String, x: Double, count: Int = 30, slant: Double = 0) -> [PhotoLine] {
        (0 ..< count).map { row in
            let y = 100 + Double(row) * 40, width = row % 5 == 4 ? 180.0 : 500
            func turned(_ x: Double) -> PhotoLine.Point {
                .init(x: x * cos(slant) - y * sin(slant), y: x * sin(slant) + y * cos(slant))
            }
            return PhotoLine(text: "\(name)\(row)", start: turned(x), end: turned(x + width), height: 24)
        }
    }

    @Test("two facing pages, straight and at a slant", arguments: [0, 0.12, -0.2])
    func spread(slant: Double) {
        let left = Self.page("L", x: 100, slant: slant), right = Self.page("R", x: 660, slant: slant)
        var random = SeededRandom(seed: 2)
        let columns = PageColumns.columns(of: (left + right).shuffled(using: &random))
        #expect(columns == [left.map(\.text), right.map(\.text)])
    }

    @Test("one page stays one column, short lines and all")
    func single() {
        let page = Self.page("P", x: 50)
        #expect(PageColumns.columns(of: page.reversed()) == [page.map(\.text)])
        #expect(PageColumns.columns(of: []) == [])
    }

    @Test("a line recognised in two pieces reads left to right")
    func pieces() {
        let lines = [
            PhotoLine(text: "second", start: .init(x: 200, y: 98), end: .init(x: 400, y: 98), height: 24),
            PhotoLine(text: "first", start: .init(x: 0, y: 101), end: .init(x: 180, y: 101), height: 24),
            PhotoLine(text: "third", start: .init(x: 0, y: 141), end: .init(x: 400, y: 141), height: 24),
        ]
        #expect(PageColumns.columns(of: lines) == [["first", "second", "third"]])
    }
}

/// SplitMix64, so a failure repeats.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
