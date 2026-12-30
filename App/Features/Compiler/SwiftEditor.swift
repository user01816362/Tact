import SwiftUI

struct SwiftEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let directory: URL
    let original: String?
    @State private var name: String
    @State private var text: String
    @State private var issue: String?
    @State private var errors: [String] = []
    @State private var checking = false
    @State private var result: String?
    @State private var confirmDiscard = false

    init(directory: URL, name: String = "", original: String? = nil) {
        self.directory = directory
        self.original = original
        _text = State(initialValue: original ?? "")
        _name = State(initialValue: name)
    }

    private var changed: Bool {
        if let original { return !text.utf8.elementsEqual(original.utf8) }
        return !name.isEmpty || !text.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                if original == nil {
                    TextField("File name", text: $name)
                        .padding()
                    Divider()
                }
                TextEditor(text: $text)
                    .font(.body.monospaced())
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityLabel("Swift source")
                    .padding(.horizontal, 10)
                    .onChange(of: text) { result = nil; errors = [] }
                if text.utf8.count > SwiftSource.limit {
                    Text("Reduce the file to 64 KiB to save or check it.").foregroundStyle(.red).padding()
                } else {
                    if !errors.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(errors.indices, id: \.self) { i in
                                    Text(verbatim: errors[i]).textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .font(.footnote.monospaced())
                            .environment(\.layoutDirection, .leftToRight)
                        }
                        .frame(maxHeight: 140).padding(.horizontal)
                    }
                    Divider()
                    ViewThatFits(in: .horizontal) {
                        HStack { checkControls }.fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading) { checkControls }
                    }
                    .padding()
                }
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .navigationTitle(original == nil ? String(localized: "New Swift file") : name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if changed { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Discard changes?", isPresented: $confirmDiscard) {
                        Button("Discard changes", role: .destructive) { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!changed || name.isEmpty || text.utf8.count > SwiftSource.limit)
                }
            }
            .alert("Couldn’t save", isPresented: Binding(
                get: { issue != nil }, set: { if !$0 { issue = nil } }
            )) { Button("OK") { issue = nil } } message: { Text(DisplayText.label(issue ?? "")) }
        }
        .interactiveDismissDisabled(changed)
    }

    @ViewBuilder private var checkControls: some View {
        Button("Check syntax", systemImage: "checkmark.circle", action: check)
            .disabled(checking || text.isEmpty)
        if checking {
            ProgressView()
        } else if let result {
            Text(DisplayText.label(result)).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func check() {
        checking = true
        let snapshot = text
        Task {
            defer { checking = false }
            do {
                let findings = try await SourceDiagnostics.errors(snapshot)
                var passed = findings.isEmpty
                if passed && StudioInstallation.current.isComplete {
                    passed = try await StudioFrontend.shared.check(snapshot)
                }
                guard text.utf8.elementsEqual(snapshot.utf8) else { return }
                errors = findings
                result = passed ? "Syntax passed" : "Swift couldn’t parse this file."
            } catch { result = error.localizedDescription }
        }
    }

    private func save() {
        do {
            try SwiftSource.save(text, directory: directory, name: name, original: original)
            workspace.filesRevision += 1
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}
