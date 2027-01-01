import SwiftUI

struct HostJobs: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    let login: SSHLogin
    @State private var feedID = UUID()
    @State private var report: WorkerReport?
    @State private var page: String?
    @State private var prompt = ""
    @State private var minutes = 60
    @State private var runs = 1
    @State private var continuous = false
    @State private var carry = false
    @State private var pending: WorkerJob?
    @State private var busy = false
    @State private var failed = false

    private var scope: WorkerScope { WorkerScope(profile: workspace.profile, owner: owner.id) }
    private var connected: Bool { workspace.ssh[owner.id]?.id == login.id }

    private var stale: Bool { workspace.hostSnapshots[owner.id]?.unavailable == true || failed }

    var body: some View {
        Form {
            Section {
                Text(verbatim: login.label).font(.callout.monospaced())
                if let report {
                    Text(verbatim: report.destination)
                    LabeledContent("Model", value: report.model)
                    if let date = report.checked { LabeledContent("Last worker check") { Text(date, style: .relative) } }
                    else { Text("Worker has not checked in.") }
                }
                Button("Refresh") { Task { await send(.list(scope)) } }
                if report != nil || workspace.watchedHosts[owner.id] != nil {
                    HostRefreshPicker(owner: owner.id, login: login.id)
                }
                if busy { ProgressView() }
                if stale { Text("Worker unavailable or request unconfirmed. Refresh before submitting again.") }
            } footer: {
                Text("Requires the Tact worker on this Mac. The worker uses the host’s provider account.")
            }
            if connected, let report, report.scope == scope {
                if let agent = owner.resolve(in: workspace.data), workspace.data.bot(owner.id)?.paused != true {
                    let job = WorkerJob(scope: scope, destination: report.destination, model: report.model,
                                        instructions: agent.instructions, prompt: prompt, runs: runs, page: page, continuous: continuous,
                                        carry: (continuous || runs > 1) && carry,
                                        intervalMinutes: report.deploymentControls == true ? minutes : nil)
                    Section {
                        if !report.pages.isEmpty {
                            Picker("Watch for changes", selection: $page) {
                                Text("Off").tag(nil as String?)
                                ForEach(report.pages, id: \.self) { value in
                                    Text(verbatim: value).tag(Optional(value))
                                }
                            }
                            if page != nil {
                                Text("The Mac reads the approved public URL at each check and sends the first 12 KB to the provider on the first check and when the content changes.")
                            }
                        }
                        TextField("Task", text: $prompt, axis: .vertical).lineLimit(2...8)
                        Toggle("Repeat until stopped", isOn: $continuous)
                        if report.deploymentControls == true && (continuous || runs > 1) {
                            Picker("Interval", selection: $minutes) {
                                ForEach(WorkerJob.intervals, id: \.self) { value in
                                    Text(Duration.seconds(value * 60).formatted(.units(allowed: [.hours, .minutes]))).tag(value)
                                }
                            }
                        }
                        if continuous {
                            Text("Ongoing charges may apply. The host retains the latest 24 results.")
                        } else {
                            Stepper(value: $runs, in: 1...24) {
                                LabeledContent("Runs", value: runs.formatted())
                            }
                        }
                        if continuous || runs > 1 { Toggle("Continue from the previous result", isOn: $carry) }
                        if !prompt.isEmpty && (!job.valid || (try? WorkerCommand.submit(job).shell()) == nil) {
                            Text("Shorten the task or the identity instructions.")
                        }
                        Button("Review task") { pending = job }
                            .disabled(stale || !job.valid || (try? WorkerCommand.submit(job).shell()) == nil || report.checked == nil)
                    } footer: {
                        Text("The first run starts on the next worker check. Stop future runs here before disconnecting. Pausing a bot on this device does not stop its host jobs.")
                    }
                }
                ForEach(report.jobs.sorted { $0.id.uuidString < $1.id.uuidString }) { job in
                    Section {
                        WorkerHistory(job: job, scope: scope, login: login)
                        if !stale && !job.stopped && (job.continuous || (job.last?.run ?? 0) < job.runs) {
                            if let paused = job.paused {
                                if let minutes = job.intervalMinutes {
                                    LabeledContent("Interval", value: Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes])))
                                }
                                Button(paused ? String(localized: "Resume deployment") : String(localized: "Pause deployment")) {
                                    Task { await send(.pause(scope, job.id, !paused)) }
                                }
                                .disabled(paused && workspace.data.bot(owner.id)?.paused == true)
                            }
                            Button("Stop future runs", role: .destructive) {
                                Task { await send(.stop(scope, job.id)) }
                            }
                        }
                    }
                }
            }
        }
        .disabled(!connected || busy)
        .navigationTitle("Host jobs")
        .onAppear {
            workspace.hostFeeds[feedID] = HostFeed(login: login.id) { value in
                guard value.scope == scope, connected else { return }
                apply(value)
            }
        }
        .onDisappear { workspace.hostFeeds[feedID] = nil }
        .task(id: login.id) { await send(.list(scope)) }
        .confirmationDialog("Submit to this host?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), titleVisibility: .visible, presenting: pending) { job in
            Button("Submit task") {
                guard !stale, report?.accepts(job) == true, owner.resolve(in: workspace.data)?.instructions == job.instructions,
                      workspace.data.bot(owner.id)?.paused != true else { return }
                Task { await send(.submit(job)) }
            }
        } message: { job in
            Text(verbatim: [login.label, job.destination, job.model, job.page ?? "", job.instructions, job.prompt,
                            job.continuous == true ? String(localized: "Repeat until stopped") : String(localized: "Runs") + " · " + job.runs.formatted(),
                            Duration.seconds((job.intervalMinutes ?? 60) * 60).formatted(.units(allowed: [.hours, .minutes])),
                            job.carry == true ? String(localized: "Continue from the previous result") : "",
                            String(localized: "The host stores this text and sends it to the provider. No tools or chat history are included. Charges may apply.")].joined(separator: "\n"))
        }
    }

    private func send(_ command: WorkerCommand) async {
        guard !busy, connected else { return }
        busy = true
        defer { busy = false }
        do {
            let value = try await workspace.workerReport(command, scope: scope, login: login)
            if case .submit = command {
                prompt = ""
                continuous = false
                carry = false
                page = nil
                runs = 1
            }
            apply(value)
        } catch { if !Task.isCancelled { failed = true } }
    }

    private func apply(_ value: WorkerReport) {
        if let page, !value.pages.contains(page) { self.page = nil }
        if let pending, !value.accepts(pending) { self.pending = nil }
        report = value
        failed = false
    }
}
