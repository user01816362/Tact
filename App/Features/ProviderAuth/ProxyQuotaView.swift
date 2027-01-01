import SwiftUI

struct ProxyQuotaView: View {
    let reading: ProxyQuota.Reading

    var body: some View {
        let quota = reading.quota
        LabeledContent("Last live check") { Text(reading.received, style: .relative) }
        if let plan = quota.subscription?.plan ?? quota.subscription?.tierName {
            LabeledContent("Subscription", value: plan)
        }
        ForEach(Array((quota.summary ?? []).enumerated()), id: \.offset) { _, metric in
            LabeledContent(metric.label, value: [metric.value.formatted(), metric.currency ?? metric.unit]
                .compactMap { $0 }.joined(separator: " "))
        }
        if (quota.summary ?? []).isEmpty && (quota.groups ?? []).allSatisfy({ ($0.buckets ?? []).isEmpty }) {
            Text("No reported quota")
        }
        ForEach(Array((quota.groups ?? []).enumerated()), id: \.offset) { _, group in
            if let name = group.displayName { Text(verbatim: name).font(.headline) }
            ForEach(Array((group.buckets ?? []).enumerated()), id: \.offset) { _, bucket in
                window(bucket)
            }
        }
    }

    @ViewBuilder private func window(_ bucket: ProxyQuota.Bucket) -> some View {
        if let title = bucket.window ?? bucket.description { Text(verbatim: title) }
        if let remaining = bucket.remaining {
            ProgressView(value: remaining) {
                Text("Remaining")
            } currentValueLabel: {
                Text(remaining, format: .percent.precision(.fractionLength(0...2)))
            }
        } else { Text("No reported quota") }
        if let reset = bucket.resetTime.flatMap(ProxyAccount.date) {
            LabeledContent("Resets") { Text(reset, format: .dateTime.month().day().hour().minute()) }
        }
    }
}
