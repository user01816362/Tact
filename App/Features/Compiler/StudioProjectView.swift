import SwiftUI
import UniformTypeIdentifiers

struct StudioProjectView: View {
    @State private var sources: URL?
    @State private var sdk: URL?
    @State private var choosingSDK = false
    @State private var choosing = false
    @State private var product: URL?
    @State private var error: String?
    @State private var task: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                folder("Swift sources", selection: sources, isSDK: false)
                folder("iPhoneOS SDK", selection: sdk, isSDK: true)
            } footer: {
                Text("Choose a folder with 1–32 Swift files up to 64 KiB each and a trusted iPhoneOS SDK. Subfolders are skipped. Studio exports an ARM64 object without running it.")
            }
            .disabled(task != nil)
            Section {
                if task != nil {
                    ProgressView("Compiling")
                } else {
                    Button("Compile Swift library") { compile() }
                        .disabled(sources == nil || sdk == nil)
                }
                if let product { ShareLink("Export object file", item: product) }
                if let error { Text(error) }
            }
        }
        .navigationTitle("Compile Swift library")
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
        task = Task {
            defer { task = nil }
            do {
                let file = try await SwiftParser.shared.compile(sources: sources, sdk: sdk)
                if Task.isCancelled { try? FileManager.default.removeItem(at: file) }
                else { product = file }
            } catch StudioProject.Issue.sdk {
                error = String(localized: "Select a complete iPhoneOS.sdk folder.")
            } catch StudioProject.Issue.sources {
                error = String(localized: "Select a folder with 1–32 Swift files.")
            } catch StudioProject.Issue.compiler {
                error = String(localized: "Compilation failed. Check the sources and SDK compatibility.")
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
