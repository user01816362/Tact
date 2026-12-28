import Foundation
import Synchronization

// Only installed in the disposable simulator checkout. No external connections are allowed.
final class FixtureTransport: URLProtocol, @unchecked Sendable {
    static let calls = Mutex(0)
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, url.host == "fixture.invalid" else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        var status = 200
        let payload: String
        switch url.lastPathComponent {
        case "models":
            payload = #"{"data":[{"id":"custom"},{"id":"custom"}]}"#
        case "completions" where url.path.hasPrefix("/custom/"):
            payload = #"{"choices":[{"message":{"content":"Notes."},"finish_reason":"stop"}],"usage":{"prompt_tokens":80,"completion_tokens":5,"total_tokens":85}}"#
        case "completions":
            let index = Self.calls.withLock { count in count += 1; return count }
            switch index {
            case 1:
                payload = #"{"choices":[{"message":{"tool_calls":[{"id":"write","function":{"name":"write_file","arguments":"{\"name\":\"Note.txt\",\"text\":\"Once\"}"}}]},"finish_reason":"tool_calls"}]}"#
            case 2:
                status = 503
                payload = "{}"
            case 3:
                payload = #"{"choices":[{"message":{"content":"Saved once."},"finish_reason":"stop"}]}"#
            default: fatalError("Duplicate provider request")
            }
        case "group":
            payload = #"{"choices":[{"message":{"content":"Group reply."},"finish_reason":"stop"}]}"#
        case "getMe": payload = #"{"ok":true,"result":{"id":77,"username":"Helper"}}"#
        case "getWebhookInfo": payload = #"{"ok":true,"result":{"url":""}}"#
        case "getFile": payload = #"{"ok":true,"result":{"file_path":"documents/note.txt","file_size":4}}"#
        case "note.txt": payload = "Note"
        case "sendDocument", "sendMessage": payload = #"{"ok":true,"result":{"message_id":123}}"#
        case "editMessageText", "deleteMessage", "setMessageReaction": payload = #"{"ok":true,"result":true}"#
        default: fatalError("Unexpected channel method")
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil,
                                       headerFields: ["Content-Type": "application/json", "x-should-retry": "false"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(payload.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
