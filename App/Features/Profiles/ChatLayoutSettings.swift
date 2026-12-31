import SwiftUI

extension Archive {
    func usesFocus(_ width: UserInterfaceSizeClass?) -> Bool {
        focusedChat == true && width == .compact
    }
}

extension View {
    func chatTabVisibility() -> some View { modifier(ChatTabVisibility()) }
}

private struct ChatTabVisibility: ViewModifier {
    @Environment(Workspace.self) private var workspace
    @Environment(\.horizontalSizeClass) private var width

    func body(content: Content) -> some View {
        content.toolbarVisibility(workspace.data.usesFocus(width) ? .hidden : .automatic, for: .tabBar)
    }
}

struct ChatLayoutSettings: View {
    @Environment(Workspace.self) private var workspace

    private var focused: Binding<Bool> {
        Binding {
            workspace.data.focusedChat == true
        } set: { value in
            let previous = workspace.data.focusedChat
            workspace.data.focusedChat = value
            if !workspace.save() { workspace.data.focusedChat = previous }
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("Chat layout", selection: focused) {
                    Text("Tabs").tag(false)
                    Text("Focus").tag(true)
                }
                .pickerStyle(.segmented)
                preview.accessibilityHidden(true)
            } footer: {
                if focused.wrappedValue {
                    Text("On narrow screens, chats hide the tab bar. Use the Chat menu to switch sections or go back from a bot or group.")
                } else {
                    Text("Keep the tab bar visible while chatting. Wider layouts always use system navigation.")
                }
            }
        }
        .navigationTitle("Chat layout")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var preview: some View {
        VStack(spacing: 14) {
            HStack {
                Image(systemName: focused.wrappedValue ? "line.3.horizontal" : "clock.arrow.circlepath")
                Spacer()
                Text("Chat").font(.headline)
                Spacer()
                Image(systemName: "square.and.pencil")
            }
            HStack { Spacer(); Capsule().fill(.tint).frame(width: 76, height: 13) }
            HStack { Capsule().fill(.quaternary).frame(width: 120, height: 13); Spacer() }
            HStack {
                Image(systemName: "plus.circle")
                Capsule().stroke(.tertiary).frame(height: 24)
                Image(systemName: "mic")
            }
            if !focused.wrappedValue {
                HStack {
                    ForEach(["bubble.left", "person.2", "text.bubble", "clock", "folder"], id: \.self) { symbol in
                        Image(systemName: symbol).frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .font(.callout)
        .frame(maxWidth: 260)
        .frame(maxWidth: .infinity)
        .padding(.vertical)
    }
}
