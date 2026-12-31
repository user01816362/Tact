import SwiftUI

struct ExecutionSettings: View {
    @Environment(Workspace.self) private var workspace

    private var limit: Binding<Int> {
        Binding {
            workspace.parallelCapacity.limit
        } set: { value in
            let previous = workspace.data.parallelLimit
            workspace.data.parallelLimit = value
            if !workspace.save() { workspace.data.parallelLimit = previous }
        }
    }

    var body: some View {
        Form {
            Section {
                Stepper(value: limit, in: ParallelCapacity.range) {
                    LabeledContent("Additional replies", value: limit.wrappedValue.formatted())
                }
                LabeledContent("Running in parallel", value: workspace.parallelCapacity.running.formatted())
            } footer: {
                Text("Each profile has one main task. Other agents and bots can reply alongside it. Set zero to run one task at a time. Lowering the limit lets current replies finish.")
            }
            Section {
                Button("Restore default") { limit.wrappedValue = ParallelCapacity.standard }
                    .disabled(limit.wrappedValue == ParallelCapacity.standard)
            } footer: {
                Text("More simultaneous replies can increase memory use and provider charges. Each identity runs one conversation at a time.")
            }
        }
        .navigationTitle("Task execution")
        .navigationBarTitleDisplayMode(.inline)
    }
}
