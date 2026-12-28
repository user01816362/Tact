import Foundation

/// Counts reported by one API request. Cached and reasoning tokens are subsets.
struct TokenUsage: Codable, Equatable, Sendable {
    let input: Int
    let output: Int
    let total: Int
    var cached: Int?
    var reasoning: Int?

    static func decode(_ raw: [String: Any]) -> Self? {
        func count(_ value: Any?) -> Int? {
            guard let value = value as? Int, (0...1_000_000_000).contains(value) else { return nil }
            return value
        }
        guard let input = count(raw["prompt_tokens"] ?? raw["input_tokens"]),
              let output = count(raw["completion_tokens"] ?? raw["output_tokens"]) else { return nil }
        let prompt = (raw["prompt_tokens_details"] ?? raw["input_tokens_details"]) as? [String: Any]
        let completion = (raw["completion_tokens_details"] ?? raw["output_tokens_details"]) as? [String: Any]
        return Self(input: input, output: output, total: count(raw["total_tokens"]) ?? input + output,
                    cached: count(prompt?["cached_tokens"]), reasoning: count(completion?["reasoning_tokens"]))
    }

    static func sum(_ values: [Self]) -> Self? {
        guard !values.isEmpty else { return nil }
        let cached = values.compactMap(\.cached)
        let thinking = values.compactMap(\.reasoning)
        return Self(input: values.reduce(0) { $0 + $1.input }, output: values.reduce(0) { $0 + $1.output },
                    total: values.reduce(0) { $0 + $1.total },
                    cached: cached.isEmpty ? nil : cached.reduce(0, +),
                    reasoning: thinking.isEmpty ? nil : thinking.reduce(0, +))
    }
}
