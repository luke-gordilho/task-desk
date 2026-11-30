import Foundation

public enum BrainReplyState: String {
    case ready, unconfirmed, queued, needsResume, received, answered

    public var label: String {
        switch self {
        case .ready: return "Not sent"
        case .unconfirmed: return "Delivery unconfirmed · check chat before resending"
        case .queued: return "Queued for Dot"
        case .needsResume: return "Queued · open the chat to resume"
        case .received: return "Received by Dot"
        case .answered: return "Answered by Dot"
        }
    }
}

public struct BrainReply: Identifiable {
    public let id: UUID, resultID: Int, body: String, state: BrainReplyState
}

public enum BrainDelivery {
    public static func codexCLI() throws -> URL {
        let paths = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        for folder in paths + ["/opt/homebrew/bin", "/usr/local/bin"] where folder.hasPrefix("/") {
            let url = URL(fileURLWithPath: folder).appendingPathComponent("codex")
            if FileManager.default.isExecutableFile(atPath: url.path) { return url }
        }
        throw DeskError("The Codex CLI is unavailable on this Mac.")
    }

    // Shared by proactive dispatch and replies. Pass the prompt as one argument, including its newlines.
    public static func queueProcess(cli: URL, threadID: String, prompt: String) -> Process {
        let process = Process()
        process.executableURL = cli
        process.arguments = ["queue", "--thread", threadID, "--message", prompt, "--resume"]
        return process
    }

    static func send(_ id: UUID, resultID: Int, store: TaskStore, helper: URL, database: URL?, cli: URL) throws {
        guard let result = try store.brainResults().first(where: { $0.id == resultID }),
              let reply = result.replies.first(where: { $0.id == id }) else { throw DeskError("Reply is unavailable.") }
        guard reply.state == .ready else { return }
        guard result.chat.hostID == nil else { throw DeskError("This chat is on another host. Open the linked chat to reply there.") }
        let tool = Handoff.command(helper, database)
        let prompt = """
        Luke replied to your Task Desk update on \(result.title). The earlier message below is context.
        \(result.note.work)
        \(result.note.result)
        \(result.note.next)

        First acknowledge delivery by running \(tool) brain-received \(result.taskID) \(id.uuidString) in this chat.
        Act on Luke’s reply within the scope he gives. Return your answer, result, or blocking question to Brain Updates
        using \(tool) brain-result \(result.taskID) \(id.uuidString) with {"work":"…","result":"…","next":"…"} on stdin.
        For another distinct update, use a fresh UUID and reuse it for retries. Propose changes to live tasks through
        the Task Desk Inbox. Customer or teammate outreach requires Luke’s consent.

        Luke’s reply:
        \(reply.body)
        """
        // Resuming a queued turn uses the local app-server. Starting it is idempotent.
        let daemon = Process()
        daemon.executableURL = cli
        daemon.arguments = ["app-server", "daemon", "start"]
        daemon.standardOutput = FileHandle.nullDevice
        daemon.standardError = FileHandle.nullDevice
        try daemon.run()
        daemon.waitUntilExit()
        guard daemon.terminationStatus == 0 else {
            throw DeskError("Could not start the local Codex service. Your reply is saved and can be retried.")
        }
        let process = queueProcess(cli: cli, threadID: result.chat.threadID, prompt: prompt)
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        guard try store.changeReply(id, from: .ready, to: .unconfirmed) else { return }
        do { try process.run() } catch {
            _ = try store.changeReply(id, from: .unconfirmed, to: .ready)
            throw error
        }
        let report = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).lowercased()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw DeskError("Codex could not confirm delivery. Check the linked chat before sending again.")
        }
        let resumeWarning = report.contains("resume") && (report.contains("warn") || report.contains("failed") || report.contains("could not"))
        _ = try store.changeReply(id, from: .unconfirmed, to: resumeWarning ? .needsResume : .queued)
    }

    public static func send(_ id: UUID, resultID: Int, helper: URL, database: URL?) throws {
        let store = try TaskStore(url: database ?? DeskPaths.database)
        try send(id, resultID: resultID, store: store, helper: helper, database: database, cli: codexCLI())
    }
}
