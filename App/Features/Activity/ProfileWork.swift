import SwiftUI

extension Profiles {
    var approvalCount: Int { workspaces.reduce(0) { $0 + $1.pendingReviews.count } }

    var working: Bool {
        workspaces.contains { $0.running != nil || !$0.parallelReplies.isEmpty }
    }

    var latestReceipt: WorkReceipt? {
        workspaces.compactMap { $0.recentWork.first }.max { $0.date < $1.date }
    }

    var otherWork: [Workspace] {
        workspaces.filter {
            $0.profile != current && ($0.running != nil || !$0.parallelReplies.isEmpty ||
                !$0.pendingReviews.isEmpty || !$0.recentWork.isEmpty || !$0.hostSnapshots.isEmpty)
        }
    }
}

struct ProfileWork: View {
    @Environment(Profiles.self) private var profiles

    var body: some View {
        if !profiles.otherWork.isEmpty {
            Section("Other profiles") {
                ForEach(profiles.otherWork, id: \.profile) { session in
                    let name = profiles.entries.first { $0.id == session.profile }?.name ?? ""
                    NavigationLink {
                        WorkList(includeOthers: false)
                            .environment(session)
                            .navigationTitle(name)
                    } label: {
                        LabeledContent {
                            if !session.pendingReviews.isEmpty {
                                Label("Approval needed", systemImage: "exclamationmark.circle.fill")
                                    .foregroundStyle(.orange)
                            } else if session.running != nil || !session.parallelReplies.isEmpty {
                                Text("In progress")
                            } else if let receipt = session.recentWork.first {
                                Text(DisplayText.label(receipt.status))
                            } else {
                                Text("Host jobs")
                            }
                        } label: {
                            Label(name, systemImage: "person.crop.circle")
                        }
                    }
                }
            }
        }
    }
}
