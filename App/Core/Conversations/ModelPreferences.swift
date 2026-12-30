import Foundation

extension Archive {
    mutating func rememberModel(_ provider: Provider) {
        guard !provider.model.isEmpty else { return }
        var recent = recentModels ?? [:]
        let others = (recent[provider.endpoint] ?? []).filter { $0 != provider.model }
        recent[provider.endpoint] = [provider.model] + Array(others.prefix(7))
        recentModels = recent
    }

    mutating func toggleFavorite(_ model: String, endpoint: String) {
        var favorites = favoriteModels ?? [:]
        if !(favorites[endpoint, default: []].insert(model).inserted) {
            favorites[endpoint]?.remove(model)
        }
        favoriteModels = favorites
    }

    func rankedModels(_ models: [ModelInfo], account: Provider, current: Provider) -> [ModelInfo] {
        let favorites = favoriteModels?[account.endpoint] ?? []
        let recent = recentModels?[account.endpoint] ?? []
        func rank(_ model: ModelInfo) -> Int {
            if current.endpoint == account.endpoint && current.model == model.id { return 0 }
            if favorites.contains(model.id) { return 1 }
            return 2 + (recent.firstIndex(of: model.id) ?? recent.count)
        }
        return models.sorted { rank($0) < rank($1) }
    }
}
