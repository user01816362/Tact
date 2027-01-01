import SwiftUI
import UniformTypeIdentifiers

struct SkillLibraryView: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    @State private var importing = false
    @State private var source: URL?
    @State private var preview: SkillDocument?
    @State private var failed = false

    var body: some View {
        List {
            Section {
                NavigationLink { SkillMarketplace(owner: owner) } label: {
                    Label("Browse skills", systemImage: "magnifyingglass")
                }
                NavigationLink { SkillEditor(owner: owner) } label: {
                    Label("Create skill", systemImage: "square.and.pencil")
                }
                Button("Import SKILL.md", systemImage: "square.and.arrow.down") { importing = true }
                    .disabled(source != nil)
                if source != nil { ProgressView() }
                if failed { Text("Couldn’t read this skill. Check its name, description and size.") }
            } footer: {
                Text("Review instructions before use. Only the selected text is sent with /skill. Scripts and linked files are excluded.")
            }
            Section("Installed") {
                ForEach(workspace.skills(for: owner)) { item in
                    NavigationLink {
                        SkillDetails(owner: owner, id: item.id)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: "/skill " + item.current.name).font(.body.monospaced())
                            Text(verbatim: item.current.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            if !item.enabled { Text("Off") }
                        }
                    }
                }
            }
        }
        .navigationTitle("Skills")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            guard case .success(let url) = result else { return }
            source = url
        }
        .task(id: source) {
            guard let source else { return }
            failed = false
            defer { if !Task.isCancelled { self.source = nil } }
            do {
                let doc = try await SkillDocument.readFile(source)
                try Task.checkCancellation()
                preview = doc
            } catch { if !Task.isCancelled { failed = true } }
        }
        .sheet(item: $preview) { doc in NavigationStack { SkillPreview(owner: owner, doc: doc) } }
    }
}

private struct SkillDetails: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: UUID
    let id: UUID
    @State private var removing = false

    var body: some View {
        if let item = workspace.skills(for: owner).first(where: { $0.id == id }) {
            List {
                Toggle("Enabled", isOn: Binding(get: { item.enabled }, set: { value in
                    var changed = item
                    changed.enabled = value
                    workspace.storeSkill(changed)
                }))
                SkillContent(doc: item.current)
                NavigationLink("Edit instructions") { SkillEditor(owner: owner, previous: item.current) }
                if let source = item.current.source {
                    NavigationLink("Check for updates") {
                        SkillMarketplace(owner: owner, repository: source.split(separator: "/").prefix(2).joined(separator: "/"),
                                         only: source)
                    }
                }
                if !item.history.isEmpty {
                    Section("Previous versions") {
                        ForEach(item.history) { doc in
                            NavigationLink {
                                SkillPreview(owner: owner, doc: doc, restoring: true)
                            } label: {
                                Text(doc.installed, format: .dateTime.year().month().day().hour().minute().second())
                            }
                        }
                    }
                }
                Button("Remove skill", role: .destructive) { removing = true }
                    .confirmationDialog("Remove skill and version history?", isPresented: $removing, titleVisibility: .visible) {
                        Button("Remove", role: .destructive) {
                            if workspace.storeSkill(item, remove: true) { dismiss() }
                        }
                    }
            }.navigationTitle(item.current.name)
        }
    }
}

private struct SkillEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: UUID
    var previous: SkillDocument?
    @State private var name = ""
    @State private var summary = ""
    @State private var instructions = ""

    var body: some View {
        let doc = SkillDocument(name: name, summary: summary, body: instructions)
        Form {
            Section {
                TextField("Skill name", text: $name).disabled(previous != nil)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                TextField("When to use", text: $summary, axis: .vertical)
                TextField("Instructions", text: $instructions, axis: .vertical).lineLimit(6...20)
            } footer: {
                Text("Use lowercase letters, digits and single hyphens. Local edits create a private revision.")
            }
            Button("Save") { if workspace.acceptSkill(doc, owner: owner) { dismiss() } }
                .disabled(!doc.valid || (previous == nil && workspace.skills(for: owner).contains { $0.current.name == name }))
        }
        .onAppear {
            guard let previous else { return }
            name = previous.name
            summary = previous.summary
            instructions = previous.body
        }
    }
}
