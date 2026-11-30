import Foundation
import Testing
@testable import TaskCore

struct BrainReplyTests {
    @Test func repliesReturnToSenderAndIgnoreIsPerMessage() throws {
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
        let cli = dir.appendingPathComponent("codex")
        let log = dir.appendingPathComponent("args")
        try """
        #!/bin/sh
        if [ "$1" = app-server ]; then exit 0; fi
        printf '%s\\n' "$@" >> "$(dirname "$0")/args"
        """.write(to: cli, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cli.path)
        func send() throws {
            try BrainDelivery.send(key, resultID: message.id, store: store, helper: dir.appendingPathComponent("taskctl"), database: db, cli: cli)
        }
        #expect(throws: (any Error).self) {
            try BrainDelivery.send(key, resultID: message.id, store: store, helper: cli, database: db, cli: dir.appendingPathComponent("missing"))
        }
        #expect(try store.brainResults().first?.replies.first?.state == .ready)
        try send()
        let args = try String(contentsOf: log)
        #expect(args.hasPrefix("queue\n--thread\n" + sender.threadID + "\n--message\n"))
        #expect(args.contains("Explore option B") && args.contains("Two options") && args.contains(key.uuidString))
        #expect(args.hasSuffix("--resume\n"))
        try send()
        #expect(try String(contentsOf: log) == args)
        #expect(try store.brainResults().first?.replies.first?.state == .queued)
        #expect(throws: DeskError.self) { try store.acknowledgeReply(key.uuidString, taskID: task.id, threadID: primary.threadID) }
        try store.acknowledgeReply(key.uuidString, taskID: task.id, threadID: sender.threadID)
        #expect(try store.brainResults().first?.replies.first?.state == .received)
        try store.ignoreResult(message.id, ignored: true)
        #expect(try !store.claimResultNotification(message.id))
        #expect(throws: DeskError.self) { try store.saveReply(to: message.id, body: "ignored") }
        let response = BrainNote(work: "Compared options", result: "B is faster", next: "Review B")
        #expect(try store.recordResult(taskID: task.id, threadID: sender.threadID, key: key.uuidString, note: response))
        #expect(try !store.recordResult(taskID: task.id, threadID: sender.threadID, key: key.uuidString, note: response))
        let history = try TaskStore(url: db).brainResults()
        #expect(history.count == 2)
        #expect(history.first?.inReplyTo == "Explore option B" && history.first?.unread == true)
        #expect(history.last?.ignored == true && history.last?.replies.first?.state == .answered)
        try store.ignoreResult(message.id, ignored: false)
        #expect(try store.brainResults().allSatisfy { !$0.ignored })
        let failed = try store.saveReply(to: message.id, body: "Follow up")
        try "#!/bin/sh\n[ \"$1\" = app-server ]\n".write(to: cli, atomically: false, encoding: .utf8)
        #expect(throws: DeskError.self) {
            try BrainDelivery.send(failed, resultID: message.id, store: store, helper: cli, database: db, cli: cli)
        }
        #expect(try store.brainResults().last?.replies.last?.state == .unconfirmed)
        #expect(try store.get(task.id) == task && store.inbox().isEmpty)
    }
}
