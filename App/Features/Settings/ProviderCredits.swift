import SwiftUI

struct ProviderCredits: View {
    let token: String
    @State private var loading = false
    @State private var report: Report?
    @State private var failed = false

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
                .disabled(loading || token.isEmpty)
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
        .onChange(of: token) { report = nil; loading = false; failed = false }
        .task(id: loading) {
            guard loading else { return }
            defer { loading = false }
            failed = false
            report = nil
            var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/key")!)
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            do {
                let data = try await NetworkClient.data(request, kind: .read)
                try Task.checkCancellation()
                report = try JSONDecoder().decode(Report.self, from: data)
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}
