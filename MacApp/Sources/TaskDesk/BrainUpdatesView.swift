import SwiftUI
import TaskCore

private typealias MessageState<Value> = SwiftUI.State<Value>

struct BrainUpdatesView: View {
    @EnvironmentObject private var desk: Desk
    @MessageState private var ignored = false
    @MessageState private var selectedID: Int?
    @MessageState private var drafts: [Int: String] = [:]

    private var messages: [BrainResult] { desk.results.filter { $0.ignored == ignored } }
    private var groups: [[BrainResult]] {
        Dictionary(grouping: messages, by: \.taskID).values.sorted { $0[0].id > $1[0].id }
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 800
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    Text("Brain Updates").font(.system(size: 25, weight: .semibold))
                    Spacer()
                    HStack(spacing: 2) {
                        folder("Messages", archived: false)
                        folder("Ignored", archived: true)
                    }
                    .padding(3).background(Ink.mutedSurface, in: RoundedRectangle(cornerRadius: 9))
                }.padding(.horizontal, 22).frame(height: 67)
                Divider()
                if let item = messages.first(where: { $0.id == selectedID }) ?? messages.first {
                    if compact {
                        Menu {
                            ForEach(groups, id: \.first?.taskID) { group in
                                Section(group[0].title) {
                                    ForEach(group) { message in
                                        Button(message.note.work) { selectedID = message.id }
                                    }
                                }
                            }
                        } label: {
                            Label("Choose update (\(messages.count))", systemImage: "rectangle.split.2x1")
                        }.fixedSize().frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 8)
                        Divider()
                    }
                    HStack(spacing: 0) {
                        if !compact {
                            messageList(selected: item.id)
                                .frame(width: min(305, max(232, geometry.size.width * 0.24)))
                            Divider()
                        }
                        BrainReader(message: item, draft: Binding(
                            get: { drafts[item.id] ?? "" },
                            set: { drafts[item.id] = $0.isEmpty ? nil : $0 }
                        )).id(item.id)
                    }
                } else {
                    ContentUnavailableView(ignored ? "No ignored updates" : "No messages from Dot yet",
                                           systemImage: ignored ? "archivebox" : "bubble.left.and.bubble.right")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Ink.background)
            .onChange(of: messages.map(\.id), initial: true) { _, ids in
                if !ids.contains(selectedID ?? -1) { selectedID = ids.first }
            }
        }
    }

    private func folder(_ name: String, archived: Bool) -> some View {
        let selected = ignored == archived
        return Button { ignored = archived } label: {
            HStack(spacing: 6) {
                Image(systemName: archived ? "archivebox" : "tray")
                Text(name)
                Text("\(desk.results.filter { $0.ignored == archived }.count)").monospacedDigit().foregroundStyle(Ink.muted)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(selected ? Ink.text : Ink.muted)
            .padding(.horizontal, 10).frame(height: 27)
            .background(selected ? Ink.surface : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay { if selected { RoundedRectangle(cornerRadius: 6).strokeBorder(Ink.border) } }
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func messageList(selected: Int) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(groups, id: \.first?.taskID) { group in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(group[0].title).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Ink.muted).padding(.horizontal, 12).padding(.bottom, 4)
                        ForEach(group) { message in
                            Button { selectedID = message.id } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 7) {
                                    Circle().fill(message.unread ? Ink.info : Color.clear).frame(width: 6, height: 6)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(message.note.work).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                                        Text(message.note.result).font(.system(size: 12)).foregroundStyle(Ink.muted).lineLimit(2)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .multilineTextAlignment(.leading)
                                .padding(.horizontal, 10).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
                                .background(message.id == selected ? Ink.secondary : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(message.id == selected ? .isSelected : [])
                            .accessibilityValue(message.unread ? "Unread" : "")
                        }
                    }
                }
            }.padding(.horizontal, 9).padding(.vertical, 20)
        }.background(Ink.surface)
    }
}

private struct BrainReader: View {
    @EnvironmentObject private var desk: Desk
    let message: BrainResult
    @Binding var draft: String
    @FocusState private var writing: Bool
    @MessageState private var transcriptHeight: CGFloat?
    private static let mark = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap(NSImage.init(contentsOf:))
    private var task: WorkItem? { desk.tasks.first { $0.id == message.taskID } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text(task?.label ?? "T-\(message.taskID)").monospacedDigit()
                        if let group = task?.group, !group.name.isEmpty {
                            Text("·")
                            Text(group.name)
                        }
                    }.font(.caption).foregroundStyle(Ink.muted)
                    Text(message.title).font(.system(size: 17, weight: .semibold)).lineLimit(2)
                }
                Spacer()
                Button { desk.openResult(message) } label: {
                    HStack(spacing: 6) { ChatLogo(provider: .codex); Text("Open chat") }
                }.controlSize(.regular).help("Open this conversation in Codex")
            }.frame(maxWidth: 670).padding(.horizontal, 22).padding(.vertical, 15).frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true).layoutPriority(1)
            Divider()
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 19) {
                        HStack(spacing: 8) {
                            Group {
                                if let mark = Self.mark {
                                    Image(nsImage: mark).resizable()
                                } else {
                                    Text("M.").font(.system(size: 16, weight: .black)).foregroundStyle(.white)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(Color(red: 0.45, green: 0, blue: 0), in: RoundedRectangle(cornerRadius: 6))
                                }
                            }.frame(width: 30, height: 30).accessibilityHidden(true)
                            Text("Dot").font(.headline)
                            Spacer()
                            Button {
                                desk.ignore(message, ignored: !message.ignored)
                            } label: {
                                Label(message.ignored ? "Restore" : "Ignore", systemImage: message.ignored ? "arrow.uturn.backward" : "archivebox")
                            }.controlSize(.small)
                        }
                        if let previous = message.inReplyTo {
                            Label(previous, systemImage: "arrowshape.turn.up.left")
                                .font(.callout).foregroundStyle(Ink.muted).lineLimit(3)
                                .accessibilityLabel("In reply to " + previous)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text(message.note.work).font(.system(size: 21, weight: .semibold))
                            Text(message.note.result).font(.system(size: 15)).lineSpacing(3)
                        }.textSelection(.enabled)
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Next step", systemImage: "arrow.turn.down.right")
                                .font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.muted)
                            Text(message.note.next).font(.system(size: 14)).lineSpacing(2).textSelection(.enabled)
                        }
                        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Ink.mutedSurface, in: RoundedRectangle(cornerRadius: 9))
                        ForEach(message.replies) { reply in
                            VStack(alignment: .trailing, spacing: 5) {
                                Text("You").font(.caption.weight(.semibold)).foregroundStyle(Ink.muted)
                                Text(reply.body).font(.system(size: 14)).textSelection(.enabled)
                                    .padding(11).background(Ink.secondary, in: RoundedRectangle(cornerRadius: 10))
                                HStack {
                                    Text(desk.sendingReplies.contains(reply.id) ? "Sending…" : reply.state.label)
                                        .font(.caption).foregroundStyle(Ink.muted)
                                    if reply.state == .ready && !desk.sendingReplies.contains(reply.id) && !message.ignored {
                                        Button("Retry") { desk.sendReply(reply.id, resultID: message.id) }.controlSize(.small)
                                    }
                                }
                            }.padding(.leading, 30).frame(maxWidth: .infinity, alignment: .trailing).id(reply.id)
                        }
                    }
                    .padding(20)
                    .background(Ink.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Ink.border) }
                    .frame(maxWidth: 670, alignment: .leading).padding(.horizontal, 20).padding(.top, 20)
                    .padding(.bottom, 2).frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { transcriptHeight = $0 }
                }
                .onChange(of: message.replies.last?.id) { _, id in
                    if let id { withAnimation { scroll.scrollTo(id, anchor: .bottom) } }
                }
            }
            .frame(maxHeight: transcriptHeight)
            .layoutPriority(0.5)
            if !message.ignored {
                VStack(alignment: .leading, spacing: 9) {
                    TextField("Reply to Dot…", text: $draft, axis: .vertical)
                        .textFieldStyle(.plain).font(.system(size: 14)).lineLimit(2...5)
                        .focused($writing).accessibilityLabel("Reply to Dot")
                    HStack {
                        Spacer()
                        Button {
                            if desk.reply(to: message, body: draft) { draft = "" }
                        } label: {
                            Label("Send reply", systemImage: "arrow.up")
                        }.buttonStyle(PrimaryButton()).keyboardShortcut(.return, modifiers: .command)
                            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .help("Send reply (⌘Return)")
                    }
                }
                .padding(12).background(Ink.surface, in: RoundedRectangle(cornerRadius: 11))
                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(writing ? Ink.focusRing : Ink.inputBorder) }
                .frame(maxWidth: 670).padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true).layoutPriority(1)
            }
            Spacer(minLength: 0)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.background)
    }
}
