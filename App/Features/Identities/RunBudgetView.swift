import SwiftUI

struct RunBudgetView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity

    private var budget: RunBudget { workspace.data.budgets?[owner.id] ?? RunBudget() }

    private func setting(_ path: WritableKeyPath<RunBudget, Int>) -> Binding<Int> {
        Binding(get: { budget[keyPath: path] }, set: { value in
            guard owner.resolve(in: workspace.data) != nil else { return }
            let old = workspace.data.budgets
            var all = old ?? [:]
            all[owner.id, default: RunBudget()][keyPath: path] = value
            workspace.data.budgets = all
            if !workspace.save() { workspace.data.budgets = old }
        })
    }

    var body: some View {
        Form {
            Section {
                Stepper(value: setting(\.rounds), in: 1...10) {
                    LabeledContent("Model rounds", value: budget.roundLimit.formatted())
                }
                Stepper(value: setting(\.children), in: 0...3) {
                    LabeledContent("Child assignments", value: budget.childLimit.formatted())
                }
            } footer: {
                Text("Limits apply to each tool-enabled reply. Child calls and provider retries can incur additional charges.")
            }
            Section {
                Picker("Workspace write limit", selection: setting(\.storageMiB)) {
                    Text("Unlimited").tag(0)
                    ForEach([1, 10, 50, 100, 500, 1024, 4096], id: \.self) { size in
                        Text(verbatim: "\(size) MiB").tag(size)
                    }
                }
            } footer: {
                Text("File and memory tools check total folder size before writing. Manual imports, image downloads and remote tools have separate storage.")
            }
        }
        .disabled(workspace.running != nil || !workspace.parallelReplies.isEmpty)
        .navigationTitle("Run limits")
    }
}
