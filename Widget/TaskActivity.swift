import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct TactWidgets: WidgetBundle {
    var body: some Widget {
        TactWidget()
        TaskActivity()
    }
}

struct TaskActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TaskAttributes.self) { context in
            HStack {
                Image(systemName: "bubble.left")
                Text("Tact").bold()
                status(context)
                Spacer()
                if context.state.result == nil && !context.isStale {
                    Text(context.attributes.started, style: .timer).monospacedDigit().fixedSize()
                }
                Button(intent: OpenActivityIntent()) {
                    Label("Activity", systemImage: "arrow.up.right").labelStyle(.iconOnly)
                }
            }.padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text("Tact") }
                DynamicIslandExpandedRegion(.trailing) { status(context) }
                DynamicIslandExpandedRegion(.bottom) {
                    Button(intent: OpenActivityIntent()) { Label("Activity", systemImage: "clock") }
                }
            } compactLeading: { Image(systemName: "bubble.left") }
              compactTrailing: { mark(context) }
              minimal: { mark(context) }
        }
    }

    private func mark(_ context: ActivityViewContext<TaskAttributes>) -> some View {
        Image(systemName: context.state.result != nil ? "stop.circle" :
            context.isStale ? "clock" : context.state.reviewing ? "hand.raised" : "ellipsis")
    }

    @ViewBuilder private func status(_ context: ActivityViewContext<TaskAttributes>) -> some View {
        if let result = context.state.result {
            if result == "Completed" { Text("Completed") }
            else if result == "Failed" { Text("Failed") }
            else { Text("Stopped") }
        } else if context.isStale { Text("Refresh needed") }
        else if context.state.reviewing { Text("Approval needed") }
        else { Text("Running") }
    }
}
