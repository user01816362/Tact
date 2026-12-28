import SwiftUI

struct LiveModelList: View {
    let provider: Provider
    let token: String
    let select: (ModelInfo) -> Void
    @State private var models: [ModelInfo] = []
    @State private var search = ""
    @State private var loading = true
    @State private var issue: String?
    @State private var refresh = UUID()
    @State private var manual = ""
    @State private var entering = false

    var body: some View {
        List {
            if loading {
                ProgressView("Finding models…")
            } else if let issue {
                Section {
                    Text(DisplayText.label(issue)).foregroundStyle(.secondary)
                    Button("Try again", systemImage: "arrow.clockwise") { refresh = UUID() }
                }
            }
            let filtered = models.filter {
                search.isEmpty || $0.id.localizedStandardContains(search) || $0.name?.localizedStandardContains(search) == true
            }
            Section {
                ForEach(filtered) { model in
                    Button { select(model) } label: {
                        LiveModelRow(model: model, current: provider.model == model.id)
                    }.buttonStyle(.plain)
                }
                if !loading && filtered.isEmpty && issue == nil { Text("No matching models") }
            } header: { Text(verbatim: provider.displayName) }
            Section {
                Button("Enter model ID", systemImage: "keyboard") { manual = search; entering = true }
            }
        }
        .navigationTitle("Choose model")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search models")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Refresh", systemImage: "arrow.clockwise") { refresh = UUID() }.disabled(loading)
            }
        }
        .task(id: refresh) {
            loading = true
            issue = nil
            models = []
            do {
                let result = try await provider.models(token: token)
                try Task.checkCancellation()
                models = result
                if result.isEmpty { issue = "No models returned. Enter a model ID." }
            } catch {
                guard !Task.isCancelled else { return }
                issue = error is HTTPFailure ? error.localizedDescription : "Couldn’t list models. Enter the model ID manually."
            }
            loading = false
        }
        .alert("Enter model ID", isPresented: $entering) {
            TextField("Model ID", text: $manual).textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Cancel", role: .cancel) {}
            Button("Use model") {
                let id = manual.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !id.isEmpty else { return }
                select(models.first(where: { $0.id == id }) ?? ModelInfo(id: id))
            }
        }
    }
}

private struct LiveModelRow: View {
    let model: ModelInfo
    let current: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: model.name ?? model.id)
                if let name = model.name, name != model.id {
                    Text(verbatim: model.id).font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    if let limit = model.contextLimit {
                        Label(limit.formatted(), systemImage: "chart.pie").accessibilityLabel("Context window \(limit)")
                    }
                    if model.allowsImages == true { Image(systemName: "photo").accessibilityLabel("Images") }
                    if !model.efforts.isEmpty { Image(systemName: "brain").accessibilityLabel("Reasoning effort") }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if current { Image(systemName: "checkmark").foregroundStyle(.tint) }
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}
