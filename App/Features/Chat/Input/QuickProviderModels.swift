import SwiftUI

struct QuickProviderModels: View {
    @Environment(Workspace.self) private var workspace
    let account: Provider
    let current: Provider
    let query: String
    let expanded: Bool
    let toggle: () -> Void
    let choose: (ModelInfo) -> Void
    @State private var models: [ModelInfo]?
    @State private var failed = false
    @State private var revision = UUID()

    private var active: Bool { account.endpoint == current.endpoint }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: toggle) {
                    HStack {
                        Image(systemName: expanded ? "chevron.down" : "chevron.forward").font(.caption)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: account.displayName).font(.subheadline.weight(.semibold))
                            if let host = account.url?.host {
                                Text(verbatim: host).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .lineLimit(1)
                        Spacer()
                        if active { Image(systemName: "checkmark.circle.fill").accessibilityLabel("Selected") }
                    }
                    .frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .accessibilityValue(expanded ? Text("Expanded") : Text("Collapsed"))
                if expanded {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        models = nil
                        revision = UUID()
                    }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                }
            }
            if expanded {
                if let models {
                    let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                    let matches = models.filter { model in
                        guard model.chatCompatible != false else { return false }
                        let fields = [account.displayName, account.url?.host ?? "", model.id, model.name ?? ""]
                        return words.allSatisfy { word in fields.contains { $0.localizedStandardContains(word) } }
                    }
                    if matches.isEmpty {
                        Text("No matching models").font(.footnote).foregroundStyle(.secondary).padding(.vertical, 8)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(workspace.data.rankedModels(matches, account: account, current: current)) { model in
                            let favorite = workspace.data.favoriteModels?[account.endpoint]?.contains(model.id) == true
                            HStack {
                                Button {
                                    let before = workspace.data.favoriteModels
                                    workspace.data.toggleFavorite(model.id, endpoint: account.endpoint)
                                    if !workspace.save() { workspace.data.favoriteModels = before }
                                } label: {
                                    Image(systemName: favorite ? "star.fill" : "star")
                                        .frame(width: 44, height: 44)
                                }
                                .accessibilityLabel(favorite ? Text("Remove favorite") : Text("Add favorite"))
                                .accessibilityValue(Text(verbatim: model.id))
                                Button { choose(model) } label: {
                                    LiveModelRow(model: model, current: active && model.id == current.model)
                                        .frame(minHeight: 44)
                                        .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                } else if failed {
                    Text("Couldn’t load models. Check the connection or use More.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Try again", systemImage: "arrow.clockwise") { revision = UUID() }
                        .frame(minHeight: 44)
                } else {
                    ProgressView("Finding models…").controlSize(.small).padding(.vertical, 8)
                }
            }
        }
        .padding(.horizontal, 12)
        .task(id: expanded ? revision : nil) {
            guard expanded, models == nil else { return }
            failed = false
            do {
                let token = try account.key()
                guard !token.isEmpty else { throw Provider.Failure.credentials }
                let result = try await account.models(token: token)
                try Task.checkCancellation()
                models = result
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}
