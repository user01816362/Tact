import SwiftUI

struct ToolApprovalView: View {
    let review: ToolReview
    let onDecision: (Bool) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    LabeledContent("Agent", value: review.agentName)

                    LabeledContent("Action", value: DisplayText.label(review.step.title))
                        .font(.body.weight(.medium))

                    if let name = review.step.filename {
                        LabeledContent("File", value: name).textSelection(.enabled)
                    }
                    if review.step.isMemory {
                        Label("This replaces the agent’s saved memory.", systemImage: "exclamationmark.triangle")
                    }
                    if let fields = try? JSONDecoder().decode([String: String].self, from: Data(review.arguments.utf8)) {
                        ForEach(fields.keys.sorted().filter { $0 != "name" }, id: \.self) { key in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(DisplayText.label(key.capitalized)).font(.subheadline.weight(.semibold))
                                Text(verbatim: fields[key] ?? "")
                                    .font(.callout.monospaced()).textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    DisclosureGroup("Request details") {
                        Text(verbatim: review.arguments).font(.footnote.monospaced()).textSelection(.enabled)
                    }
                }
                .padding(20)
                .tactContentWidth(680)
            }
            .navigationTitle("Review action")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 12) {
                    Button("Deny", role: .destructive) {
                        onDecision(false)
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)

                    Button("Allow once") {
                        onDecision(true)
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(.background)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
