import SwiftUI

struct SourceList: View {
    @Environment(Workspace.self) private var workspace
    @State private var adding = false
    @State private var source = ImageSource()

    private var sources: [ImageSource] { workspace.data.sources ?? [] }

    var body: some View {
        Section {
            ForEach(sources) { item in
                NavigationLink {
                    SourceDetail(source: item)
                } label: {
                    SourceRow(source: item)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Remove", systemImage: "trash", role: .destructive) {
                        workspace.data.sources?.removeAll { $0.id == item.id }
                        workspace.save()
                    }
                }
            }
            Button("Add file or catalog", systemImage: "plus") {
                source = ImageSource()
                adding = true
            }
        } header: {
            Text("Custom sources")
        } footer: {
            Text("Downloads are checked against each file’s SHA-256 value before they are saved.")
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                Form {
                    Section("Source") {
                        Picker("Type", selection: $source.catalog) {
                            Text("Direct file").tag(false)
                            Text("JSON catalog").tag(true)
                        }
                        .pickerStyle(.segmented)
                        TextField("Name", text: $source.name)
                    }
                    Section("Address") {
                        TextField("HTTPS URL", text: $source.address)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    if !source.catalog {
                        Section("Verification") {
                            TextField("SHA-256", text: $source.checksum)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    } else {
                        Section("Catalog format") {
                            Text("Use a JSON array with name, url, and sha256 for each file. Only add catalogs you trust.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("Add source")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { adding = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            workspace.data.sources = sources + [source]
                            workspace.save()
                            adding = false
                        }
                        .disabled(!source.valid)
                    }
                }
            }
        }
    }
}

private struct SourceRow: View {
    let source: ImageSource

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(source.name)
                .font(.headline)
            Label(source.catalog ? String(localized: "JSON catalog") : String(localized: "Direct file"), systemImage: source.catalog ? "list.bullet" : "doc")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}
