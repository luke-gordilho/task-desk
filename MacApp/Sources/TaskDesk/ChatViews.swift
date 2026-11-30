import SwiftUI
import TaskCore

private typealias ChatState<T> = SwiftUI.State<T>

struct CodexProjectSettings: View {
    static let folderKey = "codexDefaultProjectFolder"
    static let idKey = "codexDefaultProjectID"
    @AppStorage(Self.folderKey) private var folder = ""
    @AppStorage(Self.idKey) private var projectID = ""

    var body: some View {
        Form {
            Section("Default project for new task chats") {
                LabeledContent("Project folder") {
                    Text(folder.isEmpty ? "Use task workspace" : folder)
                        .lineLimit(2).truncationMode(.middle).help(folder)
                    Button("Choose…") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.allowsMultipleSelection = false
                        if panel.runModal() == .OK, let url = panel.url, url.path != folder {
                            folder = url.path
                            projectID = ""
                        }
                    }
                }
                if !folder.isEmpty {
                    TextField("Codex project ID", text: $projectID, prompt: Text("Optional"))
                    Text("Use the project ID when multiple Codex projects share this folder.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Use task workspace instead") { folder = ""; projectID = "" }
                }
            }
        }.formStyle(.grouped).frame(width: 510).fixedSize(horizontal: false, vertical: true)
    }
}

struct ChatSetup: Identifiable {
    let task: WorkItem
    let provider: ChatProvider
    let id = UUID()
}

struct ChatSetupView: View {
    let provider: ChatProvider
    let task: WorkItem
    @EnvironmentObject var desk: Desk
    @Environment(\.dismiss) private var dismiss
    @ChatState private var input = ""
    @ChatState private var pending = false
    @ChatState private var chats: [LinkedChat] = []
    @ChatState private var label = ""
    @ChatState private var message = ""
    private func run(_ body: () throws -> Void) {
        do { try body() } catch { message = error.localizedDescription }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(provider.rawValue + " chats for " + task.label).font(.title2.bold())
            Text(task.title)
            if !chats.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(chats) { chat in
                            Button {
                                run { try desk.launch(chat.url, provider: provider); dismiss() }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(chat.label.isEmpty ? (chat.id == chats.first?.id ? "Primary chat" : provider.rawValue + " chat") : chat.label)
                                        Text(chat.id).font(.caption.monospaced()).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.up.right.square")
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }.frame(height: min(CGFloat(chats.count) * 46, 210))
                Divider()
            }
            TextField("Chat label (optional)", text: $label).textFieldStyle(.roundedBorder)
            TextField(provider == .codex ? "Existing Codex thread ID or link" : "Existing Claude Code session ID or link", text: $input).textFieldStyle(.roundedBorder)
            if pending {
                Text("A setup composer is open. Send its prefilled message to finish linking, or paste the existing chat link above.")
                Button("Cancel unfinished setup") { run { try desk.reviewStore().cancelSetup(task.id, provider: provider); pending = false } }
            }
            if !message.isEmpty { Text(message).foregroundStyle(Ink.danger).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Button("Close") { dismiss() }
                Spacer()
                if !pending {
                    Button("New " + provider.rawValue + " chat") { run { try desk.startSetup(task, provider: provider, label: label); dismiss() } }
                }
                Button("Link existing chat") {
                    run {
                        let store = try desk.reviewStore()
                        let url: URL
                        switch provider {
                        case .codex:
                            let address = try ChatAddress(input)
                            try store.bindChat(task.id, address: address, label: label)
                            url = address.url
                        case .claude:
                            let address = try ClaudeChat.existing(input)
                            try store.bindClaudeChat(task.id, address: address, label: label)
                            url = address.url
                        }
                        reload()
                        try desk.launch(url, provider: provider)
                        dismiss()
                    }
                }.disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.padding(22).frame(width: 490).fixedSize(horizontal: false, vertical: true)
        .onAppear { reload() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in reload() }
    }

    private func reload() {
        run {
            let store = try desk.reviewStore()
            chats = try store.linkedChats(task.id, provider: provider)
            pending = try store.setupPending(task.id, provider: provider)
        }
    }
}

struct BrainUpdatesView: View {
    @EnvironmentObject var desk: Desk
    @ChatState private var showIgnored = false

    var body: some View {
        let visible = desk.results.filter { $0.ignored == showIgnored }
        let groups = Dictionary(grouping: visible, by: \.taskID).values.sorted { $0[0].id > $1[0].id }
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Brain Updates").font(.title.bold())
                Spacer()
                Picker("Messages", selection: $showIgnored) {
                    Text("Messages").tag(false)
                    Text("Ignored").tag(true)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }.padding()
            if groups.isEmpty {
                ContentUnavailableView(showIgnored ? "No ignored messages" : "No messages from Dot yet", systemImage: "bubble.left.and.bubble.right")
            } else {
                List {
                    ForEach(groups, id: \.first?.taskID) { messages in
                        Section(messages[0].title) {
                            ForEach(messages) { message in
                                BrainMessageView(message: message)
                            }
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct BrainMessageView: View {
    @EnvironmentObject var desk: Desk
    let message: BrainResult
    @ChatState private var composing = false
    @ChatState private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if message.unread {
                    Circle().fill(Ink.info).frame(width: 8, height: 8).accessibilityLabel("Unread")
                }
                Text("Dot").font(.headline)
                Spacer()
                Button { desk.openResult(message) } label: { ChatLogo(provider: .codex) }
                    .help("Open this conversation in Codex").accessibilityLabel("Open conversation in Codex")
            }
            if let previous = message.inReplyTo {
                Text("In reply to “" + previous + "”").font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
            Text(message.note.work)
            Text(message.note.result).fontWeight(.medium).textSelection(.enabled)
            Text("Next · " + message.note.next).foregroundStyle(.secondary)
            ForEach(message.replies) { reply in
                VStack(alignment: .leading, spacing: 4) {
                    Text("You").font(.caption.bold())
                    Text(reply.body).textSelection(.enabled)
                    HStack {
                        Text(desk.sendingReplies.contains(reply.id) ? "Sending…" : reply.state.label)
                            .font(.caption).foregroundStyle(.secondary)
                        if reply.state == .ready && !desk.sendingReplies.contains(reply.id) && !message.ignored {
                            Button("Retry") { desk.sendReply(reply.id, resultID: message.id) }
                        }
                    }
                }.padding(8).background(Ink.secondary, in: RoundedRectangle(cornerRadius: 6))
            }
            if message.ignored {
                Button("Restore") { desk.ignore(message, ignored: false) }
            } else {
                if composing {
                    TextField("Reply to Dot", text: $draft, axis: .vertical)
                        .lineLimit(2...7).textFieldStyle(.roundedBorder)
                }
                HStack {
                    if composing {
                        Button("Send reply") {
                            if desk.reply(to: message, body: draft) { draft = ""; composing = false }
                        }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Cancel") { composing = false }
                    } else {
                        Button("Reply") { composing = true }
                    }
                    Spacer()
                    Button("Ignore") { desk.ignore(message, ignored: true) }
                }
            }
        }.buttonStyle(.borderless).padding(.vertical, 8)
    }
}
