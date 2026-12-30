import Foundation

struct StudioPackage {
    let identifier: String

    var valid: Bool {
        identifier.utf8.count <= 155 &&
        identifier.wholeMatch(of: #/[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+/#) != nil
    }

    func link(object: URL, sdk: URL, linker: ([String]) throws -> Bool) throws -> URL {
        guard valid else { throw StudioProject.Issue.package }
        let binary = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: binary) }
        let options = ["ld64.lld", "-arch", "arm64", "-platform_version", "ios", "27.0", "27.0",
                       "-syslibroot", sdk.path, "-L" + sdk.appending(path: "usr/lib/swift").path,
                       "-rpath", "/usr/lib/swift", "-o", binary.path, object.path, "-lSystem", "-lswiftCore"]
        guard try linker(options) else { throw StudioProject.Issue.package }
        let values = try binary.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize, (32...32_000_000).contains(size)
        else { throw StudioProject.Issue.package }
        let executable = try Data(contentsOf: binary)
        guard executable.starts(with: [0xcf, 0xfa, 0xed, 0xfe, 12, 0, 0, 1]),
              executable[12..<16].elementsEqual([2, 0, 0, 0]) else { throw StudioProject.Issue.package }
        let plist: [String: Any] = [
            "CFBundleIdentifier": identifier, "CFBundleExecutable": "TactProject",
            "CFBundleName": "TactProject", "CFBundlePackageType": "APPL",
            "CFBundleVersion": "1", "CFBundleShortVersionString": "1.0",
            "MinimumOSVersion": "27.0", "UIDeviceFamily": [1, 2],
            "CFBundleSupportedPlatforms": ["iPhoneOS"], "LSRequiresIPhoneOS": true,
            "UILaunchScreen": [String: String]()
        ]
        let metadata = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        let file = URL.temporaryDirectory.appending(path: "TactProject-\(UUID()).ipa")
        let archive = try StudioArchive.package(executable: executable, metadata: metadata)
        try Task.checkCancellation()
        try archive.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }
}
