import SwiftUI

struct UsageLimits: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if let provider = workspace.data.connections.first(where: { $0.endpoint == ProviderService.openRouter.endpoint }) {
            Section("Providers") {
                NavigationLink {
                    CreditDetails(provider: provider)
                } label: {
                    Text(verbatim: provider.displayName)
                }
            }
        }
        Section("Run limits") {
            ForEach(workspace.data.participants, id: \.id) { participant in
                if let owner = workspace.data.identity(for: participant.id) {
                    let budget = workspace.data.budgets?[owner.id] ?? RunBudget()
                    NavigationLink {
                        RunBudgetView(owner: owner)
                    } label: {
                        VStack(alignment: .leading) {
                            Label(participant.name, systemImage: owner.isBot ? "text.bubble" : "person")
                            LabeledContent("Model rounds", value: budget.roundLimit.formatted())
                            LabeledContent("Child assignments", value: budget.childLimit.formatted())
                        }.font(.subheadline).monospacedDigit()
                    }
                }
            }
        }
    }
}

private struct CreditDetails: View {
    let provider: Provider
    @State private var token: String?

    var body: some View {
        List {
            if let token {
                if token.isEmpty { Text("Usage unavailable") }
                else { ProviderCredits(token: token) }
            } else { ProgressView() }
        }
        .navigationTitle(provider.displayName)
        .task(id: provider.endpoint) { token = (try? provider.key()) ?? "" }
    }
}
