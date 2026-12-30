import SwiftUI

struct ProviderOrderMenu: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Menu("Sort providers", systemImage: "arrow.up.arrow.down") {
            Picker("Sort providers", selection: Binding(
                get: { workspace.data.providerOrder ?? .recent },
                set: { order in
                    let previous = workspace.data.providerOrder
                    workspace.data.providerOrder = order
                    if !workspace.save() { workspace.data.providerOrder = previous }
                }
            )) {
                Text("Recently used").tag(ProviderOrder.recent)
                Text("Newest first").tag(ProviderOrder.newest)
                Text("Oldest first").tag(ProviderOrder.oldest)
                Text("Name").tag(ProviderOrder.name)
            }
        }
    }
}
