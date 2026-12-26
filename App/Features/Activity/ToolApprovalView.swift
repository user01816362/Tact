import SwiftUI

struct ToolApprovalView: View {
    let review: ToolReview
    let onDecision: (Bool) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    LabeledContent("Agent", value: review.agentName)

                    LabeledContent("Tool", value: review.operation)
                        .font(.body.weight(.medium))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Arguments")
                            .font(.subheadline.weight(.semibold))
                        Text(verbatim: review.arguments)
                            .font(.callout.monospaced())
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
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
