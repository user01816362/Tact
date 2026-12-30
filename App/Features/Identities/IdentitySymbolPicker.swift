import SwiftUI

struct IdentitySymbolPicker: View {
    @Binding var selection: String?
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @ScaledMetric private var size: CGFloat = 24

    // Names only. UIKit supplies the artwork and checks symbols introduced after this index.
    private static let names: [String] = {
        guard let url = Bundle.main.url(forResource: "SymbolNames", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").map(String.init)
    }()

    private static let common = ["person", "text.bubble.fill", "pencil", "chevron.left.forwardslash.chevron.right",
                                 "magnifyingglass", "folder", "globe", "calendar", "checklist", "chart.bar",
                                 "gearshape.2", "bubble.left.and.bubble.right"]

    private var matches: [String] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if term.isEmpty {
            let favorites = Self.common + (selection.map { Self.common.contains($0) ? [] : [$0] } ?? [])
            let first = Set(favorites)
            return favorites + Self.names.filter { !first.contains($0) }
        }
        let exact = term.utf8.count < 200 && UIImage(systemName: term) != nil ? [term] : []
        let words = term.split(separator: " ").map(String.init)
        return exact + Self.names.filter { name in name != term && words.allSatisfy { name.contains($0) } }
    }

    var body: some View {
        let names = matches
        ScrollView {
            Button("Initials") {
                selection = nil
                dismiss()
            }
            .buttonStyle(.glass)
            .accessibilityAddTraits(selection == nil ? .isSelected : [])
            if names.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: max(52, size + 24)))]) {
                    ForEach(names, id: \.self) { name in
                        if let image = UIImage(systemName: name) {
                            Button {
                                selection = name
                                dismiss()
                            } label: {
                                Image(uiImage: image).font(.system(size: size))
                                    .frame(maxWidth: .infinity, minHeight: max(52, size + 24))
                                    .background(.primary.opacity(selection == name ? 0.14 : 0), in: .rect(cornerRadius: 14))
                                    .overlay {
                                        if selection == name { RoundedRectangle(cornerRadius: 14).stroke(.primary) }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name.replacingOccurrences(of: ".", with: " "))
                            .accessibilityAddTraits(selection == name ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .padding(.horizontal)
        .navigationTitle("Icon")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search SF Symbols")
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
    }
}
