import SwiftUI

struct CompilerSettings: View {
    private let installation = StudioInstallation.current
    @State private var testing = false
    @State private var result: String?

    var body: some View {
        Form {
            Section("On this device") {
                if installation.executable == nil {
                    LabeledContent("Swift compiler", value: String(localized: "Not bundled"))
                } else {
                    LabeledContent("Compiler", value: installation.isComplete ? String(localized: "Bundled") : String(localized: "Incomplete"))
                    if let version = installation.swift {
                        LabeledContent("Swift", value: version.replacingOccurrences(of: "swift-", with: "")
                            .replacingOccurrences(of: "-RELEASE", with: ""))
                    }
                    if let sdk = installation.sdk {
                        LabeledContent("Built with", value: "iOS \(sdk) SDK")
                    }
                }
            }

            if !installation.missing.isEmpty {
                Section("Missing components") {
                    ForEach(installation.missing, id: \.self) { name in
                        Text(name).font(.callout.monospaced()).textSelection(.enabled)
                    }
                }
            }
            if installation.isComplete {
                Section {
                    NavigationLink("Compile Swift library") { StudioProjectView() }
                    Button("Test compiler") { test() }.disabled(testing)
                    if testing {
                        ProgressView("Checking Swift syntax")
                    } else if let result {
                        Text(DisplayText.label(result))
                    }
                } footer: {
                    Text("Checks one valid and one invalid Swift sample. Source stays on this device.")
                }
            }
            Section {
                Link(destination: StudioInstallation.release) {
                    Label("Studio and compiler downloads", systemImage: "arrow.up.right.square")
                }
            } footer: {
                Text("Open a Swift file in Library to check syntax in Studio. Compiling a library requires a separate SDK.")
            }
        }
        .navigationTitle("Developer tools")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func test() {
        testing = true
        Task {
            defer { testing = false }
            do {
                try await SwiftParser.shared.test()
                result = "Both syntax checks passed."
            } catch { result = error.localizedDescription }
        }
    }
}
