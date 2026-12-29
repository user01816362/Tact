import Foundation

extension Agent {
    var allowedSite: URL? {
        guard let input = browserOrigin, let url = Provider.secureURL(input),
              url.path.isEmpty || url.path == "/" else { return nil }
        return url
    }
}

extension URL {
    func allowsNavigation(to target: URL) -> Bool {
        guard let host, target.scheme?.lowercased() == "https", target.user == nil, target.password == nil else {
            return false
        }
        return target.host?.lowercased() == host.lowercased() && (target.port ?? 443) == (port ?? 443)
    }
}
