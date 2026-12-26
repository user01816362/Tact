import SwiftUI

@main
struct TactApp: App {
    @State private var profiles = Profiles()

    var body: some Scene {
        WindowGroup {
            @Bindable var workspace = profiles.active

            TabView(selection: $workspace.tab) {
                Tab("Chat", systemImage: "bubble.left.and.bubble.right", value: 0) {
                    ChatView()
                }
                Tab("Agents", systemImage: "person.2", value: 1) {
                    AgentsView()
                }
                Tab("Bots", systemImage: "bubble.left.and.bubble.right", value: 4) {
                    BotsView()
                }
                Tab("Activity", systemImage: "clock", value: 2) {
                    ActivityView()
                }
                Tab("Library", systemImage: "folder", value: 3) {
                    LibraryView()
                }
            }
            .tabViewStyle(.sidebarAdaptable)
            .sheet(item: $workspace.presentation, onDismiss: {
                if workspace.review != nil { workspace.decide(false) }
            }) { presentation in
                switch presentation {
                case .providerSettings:
                    ProviderSettings(provider: workspace.data.provider)
                case .profileSettings:
                    NavigationStack {
                        ProfileSettings()
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { workspace.presentation = nil }
                                }
                            }
                    }
                case .toolReview(let review):
                    ToolApprovalView(review: review) { allowed in
                        workspace.decide(allowed)
                    }
                }
            }
            .alert("Tact", isPresented: Binding(
                get: { workspace.issue != nil },
                set: { if !$0 { workspace.issue = nil } }
            )) {
                Button("OK") { workspace.issue = nil }
            } message: {
                Text(workspace.issue ?? "")
            }
            .onChange(of: [workspace.running, workspace.review?.id, workspace.profile], initial: true) {
                workspace.publishSnapshot()
            }
            .onChange(of: workspace.data.chats.count + (workspace.data.rooms?.count ?? 0)) {
                workspace.publishSnapshot()
            }
            .environment(workspace)
            .environment(profiles)
            .id(workspace.profile)
        }
    }
}

private struct ToolApprovalView: View {
    let review: ToolReview
    let onDecision: (Bool) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Agent approval", systemImage: "hand.raised")
                            .font(.headline)
                        Text("Review the requested action before it runs.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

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
