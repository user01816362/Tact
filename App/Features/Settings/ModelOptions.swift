import SwiftUI

struct ModelOptions: View {
    @Binding var provider: Provider

    var body: some View {
        if !provider.model.isEmpty {
            if let limit = provider.selectedModel?.contextLimit {
                LabeledContent("Context window", value: limit.formatted())
            } else {
                TextField("Context limit in tokens (optional)", value: $provider.manualContextLimit, format: .number)
                    .keyboardType(.numberPad)
            }
            if provider.canConfigureEffort {
                Toggle("Supports reasoning effort", isOn: Binding(
                    get: { provider.manualEffort == true },
                    set: { enabled in
                        provider.manualEffort = enabled
                        if !enabled { provider.effort = nil }
                    }
                ))
            }
            if !provider.availableEfforts.isEmpty {
                Picker("Reasoning effort", selection: $provider.effort) {
                    Text("Provider default").tag(nil as String?)
                    ForEach(provider.availableEfforts, id: \.self) { level in
                        Text(DisplayText.label(level.capitalized)).tag(Optional(level))
                    }
                }
            }
        }
    }
}
