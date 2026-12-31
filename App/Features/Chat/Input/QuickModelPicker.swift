import SwiftUI

struct QuickModelPicker: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let agentID: UUID
    let current: Provider
    @State private var search = ""
    @State private var expanded: Set<String> = []
    @State private var initialized = false
    @State private var more = false
    @State private var adding = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search models", text: $search)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !search.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { search = "" }
                        .labelStyle(.iconOnly)
                }
                if workspace.data.connections.count > 1 {
                    ProviderOrderMenu().labelStyle(.iconOnly)
                }
            }
            .padding(.horizontal)
            .frame(minHeight: 48)
            if workspace.data.connections.count > 1 && !search.isEmpty {
                if expanded.count < workspace.data.connections.count {
                    Button("Search all providers", systemImage: "magnifyingglass") {
                        expanded = Set(workspace.data.connections.map(\.endpoint))
                    }.frame(minHeight: 44)
                    Text("Search covers expanded providers.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(workspace.data.orderedProviders(active: current.endpoint), id: \.endpoint) { account in
                        QuickProviderModels(account: account, current: current, query: search,
                                            expanded: expanded.contains(account.endpoint)) {
                            if !expanded.insert(account.endpoint).inserted { expanded.remove(account.endpoint) }
                        } choose: { model in
                            var selected = account.endpoint == current.endpoint ? current : account
                            selected.select(model)
                            guard workspace.selectModel(selected, for: agentID) else { failed = true; return }
                            dismiss()
                        }
                        Divider()
                    }
                }
            }
            if failed { Text("Couldn’t switch models. Reopen the picker.").font(.footnote) }
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack { actions }
                VStack { actions }
            }
            .padding(.horizontal, 12)
        }
        .foregroundStyle(.primary)
        .font(.body)
        .buttonStyle(.plain)
        .frame(idealWidth: 340, idealHeight: 420)
        .presentationCompactAdaptation(typeSize.isAccessibilitySize ? .sheet : .popover)
        .onAppear {
            if !initialized {
                expanded = [current.endpoint]
                initialized = true
            }
        }
        .sheet(isPresented: $adding, onDismiss: { dismiss() }) {
            NavigationStack { ProviderSettings(showsCancel: true) }
                .buttonStyle(.automatic)
        }
        .sheet(isPresented: $more, onDismiss: {
            if workspace.data.provider(for: agentID) != current { dismiss() }
        }) {
            NavigationStack { ModelPicker(agentID: agentID) }
                .buttonStyle(.automatic)
        }
        .onChange(of: workspace.data.connections) {
            if !adding && !more { dismiss() }
        }
        .onChange(of: workspace.canSelectModel(for: agentID)) { _, available in
            if !available { dismiss() }
        }
    }

    @ViewBuilder private var actions: some View {
        Button("More", systemImage: "slider.horizontal.3") { more = true }
            .frame(maxWidth: .infinity, minHeight: 44)
        Button("Add provider", systemImage: "plus") { adding = true }
            .frame(maxWidth: .infinity, minHeight: 44)
    }
}
