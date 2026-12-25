import Foundation

/// Where a photographed page of the printed book is in the converted book.
public struct PageMatch: Hashable, Sendable {
    public var spineIndex: Int
    /// The page's first words, as UTF-16 offsets of the chapter's plain text (the position and
    /// highlight contract). `lowerBound` is where the printed page starts.
    public var opening: Range<Int>
    /// How many three-word runs of the photo were found here, in order: the evidence.
    public var evidence: Int

    public init(spineIndex: Int, opening: Range<Int>, evidence: Int) {
        self.spineIndex = spineIndex
        self.opening = opening
        self.evidence = evidence
    }
}

public enum PageFindResult: Hashable, Sendable {
    /// One place, and no other comes close.
    case found(PageMatch)
    /// Places that fit too little text, or fit about equally well (a passage the book repeats);
    /// best first, for the reader to pick from.
    case unsure([PageMatch])
    /// The photo has text, but it isn't in this book.
    case notFound
    /// Too few words to look for.
    case tooLittleText
}

/// Finds the place in a book that a photo of its printed page shows, from the text recognised in
/// the photo. Print and EPUB differ (running heads, page numbers, hyphenated line ends, another
/// edition's spelling) and recognition misreads words, so nothing is compared whole: every run of
/// three words of the photo is looked up in the book, and the place is the stretch of book, about a
/// page long, that holds the most of them in the photo's order, rare runs weighing more.
///
/// Building it folds the whole text once (like `BookSearchIndex`: do it off the main actor);
/// a search then looks only where the photo's words occur, quick enough for every camera frame.
public struct PageFinder: Sendable {
    /// The book's words in reading order, all chapters, as indices into the vocabulary.
    private var words: [Int32] = []
    /// Where each word is in its chapter's plain text (UTF-16).
    private var starts: [Int32] = []
    private var ends: [Int32] = []
    /// The index in `words` of each chapter's first word.
    private var chapterStarts: [Int] = []
    private var vocabulary: [String: Int32] = [:]
    /// Where each vocabulary word occurs in `words`: `places[placeStarts[id] ..< placeStarts[id + 1]]`.
    private var places: [Int32] = []
    private var placeStarts: [Int] = []

    /// Fewer words than this in a photo is no page.
    public static let minimumWords = 6
    /// Runs in order that settle it, when no other place has half as many.
    static let certainEvidence = 8
    /// Runs in order worth offering at all.
    static let leastEvidence = 4
    /// Words painted as the page's opening.
    static let openingWords = 8

    public init(chapters: [Chapter]) {
        for chapter in chapters {
            chapterStarts.append(words.count)
            for block in chapter.blocks {
                if case .table(let table) = block.kind {
                    // The cells aren't in the plain text: their words are at their row's object.
                    for object in stride(from: 0, to: block.textLength, by: 2) {
                        for word in PageWords.words(in: table.plainText(atOffset: object)) {
                            append(word.text, block.textOffset + object ..< block.textOffset + object + 1)
                        }
                    }
                } else {
                    for word in PageWords.words(in: block.text) {
                        append(word.text, block.textOffset + word.range.lowerBound ..< block.textOffset + word.range.upperBound)
                    }
                }
            }
        }
        indexPlaces()
    }

    private mutating func indexPlaces() {
        placeStarts = [Int](repeating: 0, count: vocabulary.count + 1)
        for word in words { placeStarts[Int(word) + 1] += 1 }
        for id in 0 ..< vocabulary.count { placeStarts[id + 1] += placeStarts[id] }
        var next = placeStarts
        places = [Int32](repeating: 0, count: words.count)
        for (p, word) in words.enumerated() {
            places[next[Int(word)]] = Int32(p)
            next[Int(word)] += 1
        }
    }

    private mutating func append(_ word: String, _ range: Range<Int>) {
        let id = vocabulary[word] ?? Int32(vocabulary.count)
        vocabulary[word] = id
        words.append(id)
        starts.append(Int32(range.lowerBound))
        ends.append(Int32(range.upperBound))
    }

    /// Looks for a photo's text: `columns` are its columns of lines left to right (an open book's two
    /// pages, `PageColumns`). When both pages of an open book are in the photo, the place is the
    /// start of the left one; a sliver of the facing page at the photo's edge doesn't count.
    public func find(columns: [[String]]) -> PageFindResult {
        let queries = columns.map(wordIDs(ofLines:))
        guard queries.contains(where: { $0.count >= Self.minimumWords }) else { return .tooLittleText }
        let found = queries.map { candidates(for: $0) }

        let certain = found.indices.filter { Self.isCertain(found[$0]) }
        if var best = certain.max(by: { found[$0][0].evidence < found[$1][0].evidence }) {
            let most = found[best][0].evidence
            // Back over the columns that lead up to it.
            for column in certain.reversed() where column < best {
                let gap = found[best][0].start - found[column][0].start
                if found[column][0].evidence * 3 >= most, gap > 0, gap <= queries[column].count * 2 { best = column }
            }
            return .found(match(found[best][0]))
        }
        var offered: [Place] = []
        for place in found.joined().sorted(by: { $0.evidence > $1.evidence })
        where !offered.contains(where: { abs($0.start - place.start) < 100 }) {
            offered.append(place)
        }
        return offered.isEmpty ? .notFound : .unsure(offered.prefix(5).map(match))
    }

    // MARK: Matching

    /// A stretch of the book: its first word that the photo shows, and the runs found from there.
    private struct Place {
        var start: Int
        var evidence: Int
    }

    private struct Hit {
        /// The word of the photo and the word of the book a run starts at.
        var photo: Int
        var book: Int
    }

    private static func isCertain(_ places: [Place]) -> Bool {
        guard let best = places.first, best.evidence >= certainEvidence else { return false }
        return places.dropFirst().allSatisfy { $0.evidence * 2 <= best.evidence }
    }

    private func match(_ place: Place) -> PageMatch {
        let chapter = (chapterStarts.lastIndex { $0 <= place.start }) ?? 0
        let chapterEnd = chapter + 1 < chapterStarts.count ? chapterStarts[chapter + 1] : words.count
        let last = min(place.start + Self.openingWords, chapterEnd) - 1
        return PageMatch(spineIndex: chapter, opening: Int(starts[place.start]) ..< Int(ends[last]), evidence: place.evidence)
    }

    /// The photo's words as the book's vocabulary knows them; -1 for a word the book doesn't have
    /// (misread, or a running head). A word hyphenated across lines is joined when the book has it
    /// whole.
    private func wordIDs(ofLines lines: [String]) -> [Int32] {
        var result: [Int32] = []
        var carried: String?
        for line in lines {
            var found = PageWords.words(in: line).map(\.text)
            if let head = carried {
                carried = nil
                if let tail = found.first, let whole = vocabulary[head + tail] {
                    result.append(whole)
                    found.removeFirst()
                } else {
                    result.append(vocabulary[head] ?? -1)
                }
            }
            if let end = line.last(where: { !$0.isWhitespace }), PageWords.hyphens.contains(end), let head = found.popLast() {
                carried = head
            }
            result += found.map { vocabulary[$0] ?? -1 }
        }
        if let carried { result.append(vocabulary[carried] ?? -1) }
        return result
    }

    /// The places that hold the most of the photo's three-word runs, best first (at most four).
    private func candidates(for query: [Int32]) -> [Place] {
        guard query.count >= Self.minimumWords, words.count >= 3 else { return [] }
        var hits: [Hit] = []
        var occurrences = [Int](repeating: 0, count: query.count)
        for i in 0 ..< query.count - 2 where query[i] >= 0 && query[i + 1] >= 0 && query[i + 2] >= 0 {
            for p in occurrencesOfRun(query[i], query[i + 1], query[i + 2]) {
                hits.append(Hit(photo: i, book: p))
                occurrences[i] += 1
            }
        }
        hits.sort { ($0.book, $0.photo) < ($1.book, $1.photo) }
        // A run the book has once says where we are; one it has everywhere says little.
        let weights = occurrences.map { $0 == 0 ? 0 : 1 / Double($0) }

        var result: [Place] = []
        let window = max(40, query.count * 5 / 4)
        var left = hits
        while result.count < 4, let range = Self.heaviestWindow(left, weights: weights, length: window) {
            if let place = Self.place(of: Array(left[range])), place.evidence >= Self.leastEvidence { result.append(place) }
            let from = left[range.lowerBound].book, to = left[range.upperBound - 1].book
            left.removeAll { $0.book >= from - window / 2 && $0.book <= to + window / 2 }
        }
        return result.sorted { $0.evidence > $1.evidence }
    }

    /// Where three words follow each other in the book, looked up by the rarest of them.
    private func occurrencesOfRun(_ a: Int32, _ b: Int32, _ c: Int32) -> [Int] {
        let run = [a, b, c]
        let counts = run.map { placeStarts[Int($0) + 1] - placeStarts[Int($0)] }
        let rarest = counts.indices.min { counts[$0] < counts[$1] } ?? 0
        let id = Int(run[rarest])
        return places[placeStarts[id] ..< placeStarts[id + 1]].compactMap { place in
            let p = Int(place) - rarest
            return p >= 0 && p + 2 < words.count && words[p] == a && words[p + 1] == b && words[p + 2] == c ? p : nil
        }
    }

    /// The hits within `length` words of book that weigh the most, each run of the photo counted once.
    private static func heaviestWindow(_ hits: [Hit], weights: [Double], length: Int) -> Range<Int>? {
        var counts = [Int](repeating: 0, count: weights.count)
        var total = 0.0, best = 0.0
        var range: Range<Int>?
        var low = 0
        for high in hits.indices {
            if counts[hits[high].photo] == 0 { total += weights[hits[high].photo] }
            counts[hits[high].photo] += 1
            while hits[high].book - hits[low].book > length {
                counts[hits[low].photo] -= 1
                if counts[hits[low].photo] == 0 { total -= weights[hits[low].photo] }
                low += 1
            }
            if total > best + 1e-9 {
                best = total
                range = low ..< high + 1
            }
        }
        return range
    }

    /// The longest sequence of hits that goes forward in the photo and the book at about the same
    /// pace, and where it starts: a stray run ahead of the page (words the previous page shares with
    /// it) isn't the start.
    private static func place(of hits: [Hit]) -> Place? {
        guard !hits.isEmpty else { return nil }
        var lengths = [Int](repeating: 1, count: hits.count)
        var previous = [Int](repeating: -1, count: hits.count)
        for k in hits.indices {
            for j in stride(from: k - 1, through: 0, by: -1) {
                let photo = hits[k].photo - hits[j].photo, book = hits[k].book - hits[j].book
                if book > 150 { break } // no page has so long a stretch with nothing recognised
                guard photo > 0, book > 0, abs(photo - book) <= 15 + min(photo, book) / 4 else { continue }
                if lengths[j] + 1 > lengths[k] {
                    lengths[k] = lengths[j] + 1
                    previous[k] = j
                }
            }
        }
        var chain: [Int] = []
        var k = lengths.indices.max { lengths[$0] < lengths[$1] } ?? 0
        while k >= 0 {
            chain.append(hits[k].book)
            k = previous[k]
        }
        chain.reverse()
        var first = 0
        while first + 2 < chain.count, chain[first + 2] - chain[first] > 20 { first += 1 }
        return Place(start: chain[first], evidence: chain.count - first)
    }
}

/// Text cut into words the way both the book and a photo of it are: folded like a search
/// (`SearchFolding`), letters and digits only, apostrophes dropped ("don’t" is "dont" whatever the
/// apostrophe was read as). Chinese and Japanese, written without spaces, are a word a character.
enum PageWords {
    struct Word {
        var text: String
        /// UTF-16 offsets in the text it was cut from.
        var range: Range<Int>
    }

    /// What may end a line in the middle of a word.
    static let hyphens: Set<Character> = ["-", "\u{2010}", "\u{2011}", "\u{00AD}", "\u{00AC}"]

    static func words(in text: String) -> [Word] {
        var result: [Word] = []
        var units: [UInt16] = []
        var start = 0, end = 0, offset = 0
        func close() {
            if !units.isEmpty { result.append(Word(text: String(decoding: units, as: UTF16.self), range: start ..< end)) }
            units = []
        }
        for character in text {
            let next = offset + character.utf16.count
            defer { offset = next }
            if character.isLetter || character.isNumber {
                let folded = SearchFolding.fold(character)
                if isUnspaced(character) {
                    close()
                    result.append(Word(text: String(decoding: folded, as: UTF16.self), range: offset ..< next))
                    continue
                }
                if units.isEmpty { start = offset }
                units += folded
                end = next
            } else {
                let folded = SearchFolding.fold(character)
                // Apostrophes and invisible characters (soft hyphens) are inside the word.
                if folded.isEmpty || folded == [0x27] { continue }
                close()
            }
        }
        close()
        return result
    }

    private static func isUnspaced(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first?.value else { return false }
        return switch scalar {
        case 0x3040 ... 0x30FF, 0x3400 ... 0x4DBF, 0x4E00 ... 0x9FFF, 0xF900 ... 0xFAFF, 0x20000 ... 0x3FFFF: true
        default: false
        }
    }
}
