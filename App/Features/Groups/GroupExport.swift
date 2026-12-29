import SwiftUI

struct GroupExport: View {
    let room: BotRoom
    @State private var selected: Set<UUID> = []
    @State private var preview = false

    var body: some View {
        let messages = room.messages.filter { $0.state == "Completed" && !$0.body.isEmpty }
        let included = messages.filter { selected.contains($0.id) }
        let output = included.map { $0.displaySpeaker + "\n" + $0.body }.joined(separator: "\n\n")
        List {
            Section {
                ForEach(messages) { message in
                    Button {
                        if !selected.insert(message.id).inserted { selected.remove(message.id) }
                    } label: {
                        HStack {
                            Image(systemName: selected.contains(message.id) ? "checkmark.circle.fill" : "circle")
                            VStack(alignment: .leading) {
                                Text(verbatim: message.displaySpeaker).font(.headline)
                                Text(verbatim: message.body).lineLimit(3)
                            }
                        }
                    }
                    .accessibilityAddTraits(selected.contains(message.id) ? .isSelected : [])
                }
            } footer: {
                Text("Only selected messages and speaker names are included. Review the text for private information.")
            }
        }
        .navigationTitle("Share messages")
        .toolbar {
            Button("Preview") { preview = true }.disabled(included.isEmpty)
        }
        .navigationDestination(isPresented: $preview) {
            ScrollView {
                Text(verbatim: output).textSelection(.enabled).padding()
            }
            .navigationTitle("Preview")
            .toolbar { ShareLink(item: output) }
        }
    }
}
