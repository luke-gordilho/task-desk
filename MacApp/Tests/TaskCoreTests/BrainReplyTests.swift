import Foundation
import Testing
@testable import TaskCore

struct BrainReplyTests {
    @Test func dotDraftDoesNotDispatchToEitherTaskChat() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let db = dir.appendingPathComponent("test.db")
        let store = try TaskStore(url: db)
        var draft = WorkItem()
        draft.title = "Fixture"
        let task = try store.save(draft, actor: "fixture")
        let primary = try ChatAddress(UUID().uuidString), sender = try ChatAddress(UUID().uuidString)
        try store.bindChat(task.id, address: primary)
        try store.bindChat(task.id, address: sender)
        let note = BrainNote(work: "Investigated", result: "Two options", next: "Pick one")
        #expect(try store.recordResult(taskID: task.id, threadID: sender.threadID, key: "first", note: note))
        let message = try #require(store.brainResults().first)
        let key = try store.saveReply(to: message.id, body: "Explore option B")
        let saved = try #require(TaskStore(url: db).brainResults().first?.replies.first)
        #expect(saved.id == key && saved.state == .dotDraft)
        let text = DotConversation.replyText(to: message, body: saved.body)
        #expect(text.contains("Fixture") && text.contains("Two options") && text.hasSuffix("Explore option B"))
        for chat in [primary, sender] {
            #expect(throws: DeskError.self) {
                try store.acknowledgeReply(key.uuidString, taskID: task.id, threadID: chat.threadID)
            }
        }
        try store.ignoreResult(message.id, ignored: true)
        #expect(try !store.claimResultNotification(message.id))
        #expect(throws: DeskError.self) { try store.saveReply(to: message.id, body: "ignored") }
        let response = BrainNote(work: "Compared options", result: "B is faster", next: "Review B")
        #expect(throws: DeskError.self) {
            try store.recordResult(taskID: task.id, threadID: sender.threadID, key: key.uuidString, note: response)
        }
        #expect(try store.recordResult(taskID: task.id, threadID: sender.threadID, key: "another", note: response))
        let history = try TaskStore(url: db).brainResults()
        #expect(history.count == 2 && history.first?.unread == true && history.last?.ignored == true)
        #expect(history.last?.replies.first?.state == .dotDraft)
        try store.ignoreResult(message.id, ignored: false)
        #expect(try store.brainResults().allSatisfy { !$0.ignored })
        #expect(try store.get(task.id) == task && store.inbox().isEmpty)
    }

    @Test func privateChatSettingRejectsTaskAndShareLinks() throws {
        let conversation = "https://chatgpt.com/c/" + UUID().uuidString
        #expect(try DotConversation.webURL(conversation).absoluteString == conversation)
        for link in ["", "codex://threads/" + UUID().uuidString, "https://chatgpt.com/share/123",
                     "https://chatgpt.com.example.net/c/123", "https://chatgpt.com/"] {
            #expect(throws: DeskError.self) { try DotConversation.webURL(link) }
        }
    }
}
