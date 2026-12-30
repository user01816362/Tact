import SwiftUI

struct AssignmentTree: View {
    let steps: [ToolStep]

    var body: some View {
        ForEach(steps.filter { $0.children?.isEmpty == false }) { parent in
            Section(DisplayText.label(parent.title)) {
                ForEach(parent.children ?? []) { child in
                    NavigationLink {
                        List {
                            Text(verbatim: child.title)
                            LabeledContent("Status", value: DisplayText.label(child.state.rawValue.capitalized))
                            LabeledContent("Task ID", value: child.id.uuidString).textSelection(.enabled)
                            if let failure = child.failure { Text(verbatim: failure).textSelection(.enabled) }
                            ForEach(steps.filter { $0.assignmentID == child.id }) { read in
                                LabeledContent(DisplayText.label(read.title), value: read.filename ?? "—")
                                Text(DisplayText.label(read.state.rawValue.capitalized)).font(.caption)
                            }
                        }
                        .navigationTitle("Assignment")
                    } label: {
                        LabeledContent(child.title, value: DisplayText.label(child.state.rawValue.capitalized))
                    }
                }
            }
        }
    }
}
