import SwiftUI

struct RegistrySourceEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var registry: ImageRegistry = .dockerHub
    @State private var repository = ""
    @State private var name = ""

    let onSave: (RegistryImageSource) -> Void

    private var source: RegistryImageSource? {
        RegistryImageSource.create(registry: registry, repository: repository, name: name)
    }

    var body: some View {
        Form {
            Section("Registry") {
                Picker("Host", selection: $registry) {
                    Text("Docker Hub").tag(ImageRegistry.dockerHub)
                    Text("GitHub Container Registry").tag(ImageRegistry.ghcr)
                }
                .pickerStyle(.menu)
                TextField("Repository", text: $repository, prompt: Text("namespace/image"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                TextField("Display name (optional)", text: $name)
            }
            Section("Access") {
                Text("Only public HTTPS registry repositories are supported. Tact checks the selected Linux ARM64 image manifest before saving an archive.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Add registry source")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    guard let source else { return }
                    onSave(source)
                    dismiss()
                }
                .disabled(source == nil)
            }
        }
    }
}
