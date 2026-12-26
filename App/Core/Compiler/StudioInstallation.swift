import Foundation

struct StudioInstallation: Sendable {
    static let current = StudioInstallation()
    static let release = URL(string: "https://github.com/user01816362/Tact/releases/tag/compiler")!

    let executable: URL?
    let swift: String?
    let sdk: String?
    let missing: [String]
    var isComplete: Bool { executable != nil && missing.isEmpty }

    private init() {
        let manager = FileManager.default
        guard let folder = Bundle.main.privateFrameworksURL?.appending(path: "LCToolchain.framework"),
              manager.fileExists(atPath: folder.path) else {
            executable = nil
            swift = nil
            sdk = nil
            missing = []
            return
        }

        let binary = folder.appending(path: "LCToolchain")
        executable = binary
        let info = Bundle(url: folder)?.infoDictionary
        swift = info?["LCSwiftReleaseTag"] as? String
        sdk = info?["LCBuiltWithSDKVersion"] as? String
        let required = [
            "ResourceDir/clang/include/stddef.h",
            "ResourceDir/libclang_rt.ios.a.lzfse",
            "Plugins/libMacroOSCompat.dylib",
            "Plugins/libSwiftInProcPluginServer.dylib"
        ]
        var issues = required.filter { !manager.isReadableFile(atPath: folder.appending(path: $0).path) }
        if !manager.isExecutableFile(atPath: binary.path) { issues.append("LCToolchain") }
        if swift == nil || sdk == nil || info?["MinimumOSVersion"] as? String != "27.0" {
            issues.append("Compatible compiler metadata")
        }
        missing = issues
    }
}
