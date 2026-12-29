import Foundation

// Automatic downloads must not follow a source to an unrelated destination.
final class ImageTransfer: NSObject, URLSessionDownloadDelegate {
    let limit: Int64
    private let isolated: Bool

    init(directory: URL, isolated: Bool) throws {
        let attributes = try FileManager.default.attributesOfFileSystem(forPath: directory.path)
        guard let free = attributes[.systemFreeSize] as? NSNumber else { throw CocoaError(.fileReadUnknown) }
        let available = min(8_000_000_000, free.int64Value - 128 * 1_024 * 1_024)
        guard available > 0 else { throw CocoaError(.fileWriteOutOfSpace) }
        limit = available
        self.isolated = isolated
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(!isolated && request.url?.scheme == "https" ? request : nil)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if totalBytesWritten > limit || totalBytesExpectedToWrite > limit { downloadTask.cancel() }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // The async download caller owns the temporary file.
    }
}
