@main
enum GroupRunner {
    static func main() throws {
        try GroupChecks.verify()
        try WorkspaceChecks.verify()
    }
}
