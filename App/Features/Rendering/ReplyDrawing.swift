import Foundation

struct ReplyDrawing: Decodable, Sendable {
    struct Part: Decodable, Sendable {
        enum Shape: String, Decodable, Sendable { case box, ellipse, line, label }
        let shape: Shape
        let x: Int
        let y: Int
        let w: Int?
        let h: Int?
        let text: String?
        let ink: Int?

        var valid: Bool {
            guard (0...600).contains(x), (0...400).contains(y), (0...4).contains(ink ?? 0),
                  (-600...600).contains(w ?? 0), (-400...400).contains(h ?? 0),
                  (0...600).contains(x + (w ?? 0)), (0...400).contains(y + (h ?? 0)),
                  (text?.count ?? 0) <= 60 else { return false }
            switch shape {
            case .line: return (w ?? 0) != 0 || (h ?? 0) != 0
            case .box, .ellipse: return (w ?? 0) > 0 && (h ?? 0) > 0
            case .label: return text?.isEmpty == false
            }
        }
    }

    let title: String
    let parts: [Part]

    static func parse(_ source: String) -> Self? {
        guard source.utf8.count <= 32768,
              let value = try? JSONDecoder().decode(Self.self, from: Data(source.utf8)),
              (1...100).contains(value.title.count), (1...96).contains(value.parts.count),
              value.parts.allSatisfy(\.valid) else { return nil }
        return value
    }

    static let instruction = """

    When asked to draw, use a fenced drawing block containing JSON {"title":"Overview","parts":[{"shape":"box","x":20,"y":20,"w":180,"h":80,"text":"Start","ink":1}]}. Canvas 600x400, integer coordinates from top left. Up to 96 parts. Shapes box, ellipse, label, line. Line w,h are signed deltas. Label x,y is center. Optional ink 0...4. Keep labels short.
    """
}
