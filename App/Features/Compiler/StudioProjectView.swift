import SwiftUI
import UniformTypeIdentifiers

struct StudioProjectView: View {
    @Environment(Workspace.self) private var workspace
    @State private var sources: URL?
    @State private var sdk: URL?
    @State private var choosingSDK = false
    @State private var choosing = false
    @State private var app = false
    @State private var identifier = ""
    @State private var product: URL?
    @State private var error: String?
    @State private var task: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                Toggle("Build unsigned IPA", isOn: $app)
                if app {
                    TextField("Bundle identifier", text: $identifier)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                folder("Swift sources", selection: sources, isSDK: false)
                folder("iPhoneOS SDK", selection: sdk, isSDK: true)
            } footer: {
                if app {
                    Text("Include one @main entry point. This source-only app needs external signing before installation.")
                } else {
                    Text("Choose a folder with 1–32 Swift files up to 64 KiB each and a trusted iPhoneOS SDK. Subfolders are skipped. Studio exports an ARM64 object without running it.")
                }
            }
            .disabled(task != nil)
            Section {
                if task != nil {
                    ProgressView("Compiling")
                } else {
                    Button(app ? String(localized: "Build unsigned IPA") : String(localized: "Compile Swift library")) { compile() }
                        .disabled(sources == nil || sdk == nil || (app && !StudioPackage(identifier: identifier).valid))
                }
                if let product {
                    ShareLink(app ? String(localized: "Export unsigned IPA") : String(localized: "Export object file"), item: product)
                }
                if let error { Text(error) }
            }
            if workspace.data.builds?.isEmpty == false {
                NavigationLink("Build history") { StudioHistory() }
            }
        }
        .navigationTitle("Build Swift project")
        .onChange(of: app) { reset() }
        .onChange(of: identifier) { reset() }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder, .package]) { result in
            do {
                let url = try result.get()
                reset()
                if choosingSDK { sdk = url } else { sources = url }
            } catch { self.error = error.localizedDescription }
        }
        .onDisappear {
            task?.cancel()
            reset()
        }
    }

    private func folder(_ title: LocalizedStringKey, selection: URL?, isSDK: Bool) -> some View {
        Button {
            choosingSDK = isSDK
            choosing = true
        } label: {
            LabeledContent(title, value: selection?.lastPathComponent ?? String(localized: "Choose folder"))
        }
    }

    private func reset() {
        if let product { try? FileManager.default.removeItem(at: product) }
        product = nil
        error = nil
    }

    private func compile() {
        guard let sources, let sdk, task == nil else { return }
        reset()
        let build = StudioBuild(app: app, sdk: sdk.lastPathComponent)
        task = Task {
            defer {
                if !Task.isCancelled {
                    var record = build
                    record.failure = error
                    record.finished = Date()
                    workspace.data.builds = Array(([record] + (workspace.data.builds ?? [])).prefix(50))
                    workspace.save()
                }
                task = nil
            }
            do {
                let file = try await StudioFrontend.shared.compile(sources: sources, sdk: sdk,
                    package: app ? StudioPackage(identifier: identifier) : nil)
                if Task.isCancelled { try? FileManager.default.removeItem(at: file) }
                else { product = file }
            } catch StudioProject.Issue.sdk {
                error = String(localized: "Select a complete iPhoneOS.sdk folder.")
            } catch StudioProject.Issue.sources {
                error = String(localized: "Select a folder with 1–32 Swift files.")
            } catch StudioProject.Issue.package {
                error = String(localized: "Linking failed. Check the entry point and SDK libraries.")
            } catch StudioProject.Issue.compiler {
                error = String(localized: "Compilation failed. Check the sources and SDK compatibility.")
            } catch {
                if !Task.isCancelled { self.error = String(localized: "Check source files and SDK access.") }
            }
        }
    }
}
