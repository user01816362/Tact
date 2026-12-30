import Foundation

struct CTCDecoder {
    let vocabulary: [String]
    private(set) var text = ""
    private var previous = 0

    init(vocabulary: [String]) { self.vocabulary = vocabulary }

    mutating func append(_ index: Int) throws {
        guard vocabulary.indices.contains(index) else { throw Provider.Failure.incomplete }
        // Blank separates repeated characters. Preserve the last token across windows.
        if index != previous && index != 0 {
            text += vocabulary[index]
            guard text.utf8.count <= 65536 else { throw Provider.Failure.limit }
        }
        previous = index
    }
}
