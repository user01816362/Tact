import SwiftUI

struct ProviderCredits: View {
    let token: String
    @State private var loading = false
    @State private var report: Report?
    @State private var failed = false
    @State private var refreshed: Date?
    @State private var retryAt: Date?
    @State private var automatic = false
    @Environment(\.scenePhase) private var phase

    private struct Report: Decodable {
        struct Usage: Decodable {
            let usage: Double
            let limit: Double?
            let limit_remaining: Double?
            let usage_monthly: Double?
        }
        let data: Usage
    }

    var body: some View {
        Section {
            Button("Check key usage") { loading = true }
                .disabled(loading || token.isEmpty || retryAt != nil)
            Toggle("Refresh every minute while visible", isOn: $automatic)
            if let refreshed { LabeledContent("Last refresh") { Text(refreshed, style: .relative) } }
            if let retryAt { LabeledContent("Retry after") { Text(retryAt, style: .time) } }
            if loading { ProgressView() }
            if failed { Text("Usage unavailable") }
            if let usage = report?.data {
                if let limit = usage.limit, limit > 0, let remaining = usage.limit_remaining {
                    ProgressView(value: min(max(0, remaining / limit), 1)) {
                        Text("Remaining credits")
                    } currentValueLabel: {
                        Text((remaining / limit).formatted(.percent.precision(.fractionLength(1))))
                    }
                }
                LabeledContent("Credits used", value: usage.usage.formatted())
                if let value = usage.usage_monthly { LabeledContent("This month", value: value.formatted()) }
                if let value = usage.limit { LabeledContent("Credit limit", value: value.formatted()) }
                if let value = usage.limit_remaining { LabeledContent("Remaining credits", value: value.formatted()) }
            }
        } footer: {
            Text("OpenRouter reports totals for this key across all apps. Missing values are omitted.")
        }
        .onChange(of: token) {
            report = nil
            loading = false
            failed = false
            refreshed = nil
            retryAt = nil
            automatic = false
        }
        .task(id: retryAt) {
            guard let retryAt else { return }
            do { try await Task.sleep(for: .seconds(max(0, retryAt.timeIntervalSinceNow))) } catch { return }
            if self.retryAt == retryAt { self.retryAt = nil }
        }
        .task(id: automatic && phase == .active) {
            guard automatic, phase == .active else { return }
            while !Task.isCancelled {
                if retryAt == nil && !loading { loading = true }
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
        .task(id: loading) {
            guard loading else { return }
            defer { loading = false }
            failed = false
            var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/key")!)
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            do {
                let data = try await NetworkClient.data(request, kind: .read)
                try Task.checkCancellation()
                report = try JSONDecoder().decode(Report.self, from: data)
                refreshed = .now
            } catch {
                if !Task.isCancelled {
                    failed = true
                    if let delay = (error as? HTTPFailure)?.retryAfter, (0...86400).contains(delay) {
                        retryAt = Date.now.addingTimeInterval(delay)
                    }
                }
            }
        }
    }
}
