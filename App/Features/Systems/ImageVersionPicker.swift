import SwiftUI

struct ImageVersionPicker: View {
    let versions: [RegistryVersion]
    @Binding var selectedVersion: String
    @Binding var versionSearch: String
    let loading: Bool
    let downloading: Bool
    let failure: String
    let search: () -> Void

    var body: some View {
        Section {
            HStack(spacing: 10) {
                TextField("Find a version", text: $versionSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { search() }
                Button("Search versions", systemImage: "magnifyingglass") {
                    search()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
            .disabled(loading || downloading)

            if loading {
                ProgressView("Loading registry tags")
            } else if versions.isEmpty {
                ContentUnavailableView(
                    failure.isEmpty ? String(localized: "No versions loaded") : String(localized: "Versions unavailable"),
                    systemImage: "shippingbox",
                    description: Text(failure.isEmpty ? String(localized: "Refresh to fetch image tags.") : DisplayText.label(failure))
                )
                .listRowBackground(Color.clear)
            } else {
                Picker("Version", selection: $selectedVersion) {
                    ForEach(versions) { version in
                        Text(version.subtitle.isEmpty ? version.name : "\(version.name) · \(version.subtitle)")
                            .tag(version.name)
                    }
                }
                .pickerStyle(.menu)
                .disabled(downloading)
                LabeledContent("Target platform", value: "Linux · ARM64")
            }
        } header: {
            Text("Available versions")
        } footer: {
            Text("Tact checks Linux ARM64 compatibility before saving the image.")
        }
    }
}
