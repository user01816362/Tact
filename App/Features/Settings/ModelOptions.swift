import SwiftUI

struct ModelOptions: View {
    @Binding var provider: Provider

    var body: some View {
        if !provider.model.isEmpty {
            LabeledContent("Context window", value: provider.contextLimit?.formatted() ?? String(localized: "Unknown"))
            if provider.selectedModel?.allowsEffort == true && provider.availableEfforts.isEmpty {
                LabeledContent("Reasoning effort", value: String(localized: "Provider default"))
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
