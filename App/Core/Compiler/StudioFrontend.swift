import Darwin
import Foundation

// The compiler has global LLVM state. Keep a single loaded image and serialize all callers.
actor StudioFrontend {
    static let shared = StudioFrontend()

    enum Failure: LocalizedError {
        case missing, signing, incompatible, unavailable

        var errorDescription: String? {
            switch self {
            case .missing: "Install Tact Studio with its complete compiler framework."
            case .signing: "iOS could not load the compiler. Check the framework signature and dependencies."
            case .incompatible: "The compiler interface is incompatible with this version of Tact."
            case .unavailable: "The Swift compiler couldn’t start a check."
            }
        }
    }

    private typealias Frontend = @convention(c) (Int32, UnsafePointer<UnsafePointer<CChar>?>) -> Int32
    private typealias Version = @convention(c) () -> Int32
    private var frontend: Frontend?
    private var linker: Frontend?

    private func load() throws -> Frontend {
        if let frontend { return frontend }
        let installation = StudioInstallation.current
        guard installation.isComplete, let binary = installation.executable else { throw Failure.missing }
        guard let handle = dlopen(binary.path, RTLD_LOCAL | RTLD_NOW) else { throw Failure.signing }
        guard let version = dlsym(handle, "otc_abi_version"),
              unsafeBitCast(version, to: Version.self)() == 2,
              let entry = dlsym(handle, "otc_frontend") else {
            dlclose(handle)
            throw Failure.incompatible
        }
        let function = unsafeBitCast(entry, to: Frontend.self)
        if let link = dlsym(handle, "otc_link") { linker = unsafeBitCast(link, to: Frontend.self) }
        frontend = function
        return function
    }

    func check(_ source: String) throws -> Bool {
        try Task.checkCancellation()
        guard source.utf8.count <= SwiftSource.limit else { throw SwiftSource.Issue.invalid }
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".swift")
        try Data(source.utf8).write(to: file, options: [.withoutOverwriting, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: file) }

        // Never forward a user-supplied path or flags to the frontend.
        let arguments = ["swift-frontend", "-parse", "-target", "arm64-apple-ios27.0",
                         "-module-name", "TactSource", file.path]
        return try invoke(arguments)
    }

    private func invoke(_ arguments: [String], linking: Bool = false) throws -> Bool {
        try Task.checkCancellation()
        let compiler = try load()
        let run: Frontend
        if linking {
            guard let linker else { throw Failure.incompatible }
            run = linker
        } else { run = compiler }
        let storage = arguments.map { strdup($0) }
        defer { for pointer in storage { free(pointer) } }
        guard !storage.contains(where: { $0 == nil }) else { throw Failure.unavailable }
        let pointers: [UnsafePointer<CChar>?] = storage.map { pointer in
            pointer.map { UnsafePointer<CChar>($0) }
        }
        let status = pointers.withUnsafeBufferPointer { buffer in
            run(Int32(buffer.count), buffer.baseAddress!)
        }
        try Task.checkCancellation()
        switch status {
        case 0: return true
        case 1: return false
        default: throw Failure.unavailable
        }
    }

    func compile(sources: URL, sdk: URL, package: StudioPackage?) throws -> URL {
        let project = StudioProject(sources: sources, sdk: sdk)
        return try project.build(package: package, frontend: { try invoke($0) },
                                 linker: { try invoke($0, linking: true) })
    }

    func test() throws {
        guard try check("let sample = 1"), try !check("let =") else { throw Failure.unavailable }
    }
}
