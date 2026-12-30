import SwiftUI

struct GitFiles: View {
    let repository: OfflineRepository
    let stage: (String, Data?) -> Bool
    @State private var search = ""

    var body: some View {
        List {
            ForEach(repository.tracked.keys.sorted().filter {
                search.isEmpty || $0.localizedCaseInsensitiveContains(search)
            }, id: \.self) { path in
                if let id = repository.tracked[path], let object = repository.objects[id] {
                    NavigationLink {
                        GitFileEditor(path: path, original: repository.staged[path] ?? object.bytes, stage: stage)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: path)
                            if repository.removed?.contains(path) == true { Text("Staged for deletion").font(.caption) }
                        }
                    }
                }
            }
        }
        .searchable(text: $search)
        .navigationTitle("Tracked files")
    }
}

private struct GitFileEditor: View {
    @Environment(\.dismiss) private var dismiss
    let path: String
    let original: Data
    let stage: (String, Data?) -> Bool
    @State private var content = ""
    @State private var editable = false
    @State private var deleting = false
    @State private var failed = false

    var body: some View {
        Form {
            Text(verbatim: path).textSelection(.enabled)
            if editable {
                TextEditor(text: $content)
                    .font(.body.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .frame(minHeight: 240).accessibilityLabel("File contents")
                Button("Stage changes") { apply(Data(content.utf8)) }
                    .disabled(content.utf8.count > 262144 || Data(content.utf8) == original)
            } else {
                Text("Editing requires a UTF-8 text file up to 256 KiB.")
            }
            Button("Stage deletion", role: .destructive) { deleting = true }
            if failed { Text("Could not stage this change.") }
        }
        .navigationTitle("Tracked files")
        .onAppear {
            if original.count <= 262144, !original.contains(0), let text = String(data: original, encoding: .utf8) {
                content = text
                editable = true
            }
        }
        .confirmationDialog("Stage deletion", isPresented: $deleting) {
            Button("Stage deletion", role: .destructive) { apply(nil) }
        } message: { Text(verbatim: path) }
    }

    private func apply(_ value: Data?) {
        if stage(path, value) { dismiss() }
        else { failed = true }
    }
}
