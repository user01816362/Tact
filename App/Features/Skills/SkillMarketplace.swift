import SwiftUI

struct SkillMarketplace: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    @State var repository = "anthropics/skills"
    var only: String?
    @State private var query = ""
    @State private var rows: [SkillCatalog.Listing] = []
    @State private var request = UUID()
    @State private var loading = true
    @State private var failed = false

    var body: some View {
        List {
            if only == nil {
                Section {
                    TextField("GitHub owner/repository", text: $repository)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .onSubmit { request = UUID() }
                        .onChange(of: repository) { rows = [] }
                    Button("Load catalog", systemImage: "arrow.clockwise") { request = UUID() }
                } footer: {
                    Text("Public GitHub repositories only. Review the source and license before installing.")
                }
            }
            if loading { ProgressView() }
            else if failed { Button("Try again") { request = UUID() } }
            else {
                let installed = workspace.skills(for: owner).reduce(into: [String: SkillDocument]()) { entries, item in
                    if let source = item.current.source { entries[source] = item.current }
                }
                let visible = rows.filter { query.isEmpty || $0.path.localizedCaseInsensitiveContains(query) }
                if visible.isEmpty { Text("No matching skills") }
                ForEach(visible) { row in
                    NavigationLink {
                        SkillDownload(owner: owner, listing: row)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: row.name).font(.headline)
                            Text(verbatim: row.id).font(.caption).foregroundStyle(.secondary)
                            if let current = installed[row.id] {
                                if current.matchesSource(commit: row.commit, blob: row.blob) { Text("Installed") }
                                else { Text("Review changes") }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Browse skills")
        .searchable(text: $query)
        .task(id: request) {
            let source = repository
            loading = true
            failed = false
            do {
                let result = try await SkillCatalog.browse(source)
                guard !Task.isCancelled else { return }
                if source == repository { rows = result.filter { only == nil || $0.id == only } }
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
            loading = false
        }
    }
}

private struct SkillDownload: View {
    let owner: UUID
    let listing: SkillCatalog.Listing
    @State private var doc: SkillDocument?
    @State private var failed = false
    var body: some View {
        Group {
            if let doc { SkillPreview(owner: owner, doc: doc) }
            else if failed { Text("Couldn’t read this skill. Check its name, description and size.") }
            else { ProgressView() }
        }.task(id: listing.id) {
            do { doc = try await SkillCatalog.fetch(listing) }
            catch { failed = true }
        }
    }
}

struct SkillContent: View {
    let doc: SkillDocument
    var body: some View {
        Text(verbatim: doc.summary)
        if let source = doc.source { Text(verbatim: source).font(.caption) }
        if let revision = doc.revision { Text(verbatim: revision).font(.caption.monospaced()).textSelection(.enabled) }
        Text(verbatim: doc.body).textSelection(.enabled)
    }
}

struct SkillPreview: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: UUID
    let doc: SkillDocument
    var restoring = false

    var body: some View {
        let old = workspace.skills(for: owner).first { $0.current.name == doc.name }?.current
        List {
            if let agent = workspace.pluginOwner(owner) { LabeledContent("Install for", value: agent.name) }
            if let old { DisclosureGroup("Current instructions") { SkillContent(doc: old) } }
            SkillContent(doc: doc)
            Section {
                if old?.body == doc.body && old?.summary == doc.summary && old?.source == doc.source && old?.sourceBlob == doc.sourceBlob && !restoring {
                    Text("Already up to date")
                } else {
                    Button(restoring ? String(localized: "Restore version") :
                            old == nil ? String(localized: "Install") : String(localized: "Replace skill")) {
                        if workspace.acceptSkill(doc, owner: owner) { dismiss() }
                    }
                }
            } footer: {
                Text("This adds instructions only. No tools or account access are granted.")
            }
        }.navigationTitle(doc.name)
    }
}
