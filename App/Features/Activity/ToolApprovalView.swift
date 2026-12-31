import SwiftUI

struct ToolApprovalView: View {
    @Environment(Workspace.self) private var workspace
    let review: ToolReview
    let onDecision: (ToolDecision) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var feedback = ""

    private var hasFeedback: Bool {
        !feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    LabeledContent("Profile", value: workspace.noticeName)
                    LabeledContent(review.owner.isBot ? String(localized: "Bot") : String(localized: "Agent"), value: review.agentName)
                    DisclosureGroup("Details") {
                        LabeledContent("ID", value: review.owner.id.uuidString)
                        LabeledContent("Action ID", value: review.id.uuidString)
                    }
                    .font(.caption.monospaced()).textSelection(.enabled)

                    LabeledContent("Action", value: DisplayText.label(review.step.title))
                        .font(.body.weight(.medium))

                    if let name = review.step.filename {
                        LabeledContent("File", value: name).textSelection(.enabled)
                    }
                    if review.step.operation == "guest_console" {
                        Text("This runs the private guest and sends serial output to the provider. Boot replaces this chat’s snapshot. Each snapshot takes about 64 MiB.")
                        Text(verbatim: review.arguments).font(.callout.monospaced()).textSelection(.enabled)
                    }
                    if ToolSpec.publishes.contains(review.step.operation) {
                        Label(DisplayText.label(ToolSpec.optional.first { $0.id == review.step.operation }?.title ?? ""),
                              systemImage: "arrow.up.right.square")
                        Text("This publishes to GitHub and may notify other people.")
                    }
                    if review.step.operation == "github_update_file" {
                        Text("This replaces the entire file on the selected branch and may trigger workflows. Review the full replacement below.")
                    }
                    if review.step.operation == "github_merge" {
                        Text("Check the pull request, destination branch and head commit on GitHub before approving. Merging may trigger deployments.")
                    }
                    if review.step.operation == "github_file" {
                        Text("This sends file contents to the selected model. Check the path for sensitive data.")
                    }
                    if review.step.operation == "github_branch" {
                        Label("Create Git branch", systemImage: "arrow.triangle.branch")
                        Text("Creating a branch may trigger repository workflows.")
                    }
                    if review.step.operation == "github_dispatch" {
                        Label("Run workflow", systemImage: "play.circle")
                        Text("Choose a trusted workflow that accepts manual runs with default inputs. It can use repository secrets, publish releases and incur charges.")
                    }
                    if review.step.operation == "browser_search" {
                        Text("This site may read the search text immediately. Tact leaves submission to you.")
                    }
                    if review.step.operation == "browser_links" {
                        Text("The model will receive link labels and addresses on this site. They may contain private information.")
                    }
                    if review.step.operation == "browser_read" {
                        Text("The model will receive up to 12,000 characters of page text. It may include private information.")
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
                    TextField("Reason for denying (optional)", text: $feedback, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.roundedBorder)
                    if hasFeedback {
                        Text("Your reason goes to the model with the denial.").font(.footnote).foregroundStyle(.secondary)
                    }
                    DisclosureGroup("Request details") {
                        Text(verbatim: review.arguments).font(.footnote.monospaced()).textSelection(.enabled)
                    }
                }
                .padding(20)
                .tactContentWidth(680)
            }
            .navigationTitle("Review action")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Review later") { dismiss() }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaBar(edge: .bottom) {
                HStack(spacing: 16) {
                    Button(hasFeedback ? String(localized: "Deny with feedback") : String(localized: "Deny"), role: .destructive) {
                        onDecision(.deny(feedback))
                    }
                    .buttonStyle(.glass)
                    .disabled(feedback.count > 500)
                    if !hasFeedback {
                        Button("Allow once") { onDecision(.allowOnce) }
                            .tactPrimaryAction()
                    } else {
                        Text("\(feedback.count)/500").font(.caption.monospacedDigit())
                    }
                }
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
