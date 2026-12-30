import Foundation

enum ModelContextFilter: Hashable {
    case all, unknown, minimum(Int)

    static func limits(in models: [ModelInfo]) -> [Int] {
        Set(models.compactMap(\.contextLimit).filter { $0 > 0 }).sorted()
    }

    func matches(_ model: ModelInfo) -> Bool {
        let limit = model.contextLimit ?? 0
        switch self {
        case .all: return true
        case .unknown: return limit <= 0
        case .minimum(let tokens): return limit > 0 && limit >= tokens
        }
    }
}
