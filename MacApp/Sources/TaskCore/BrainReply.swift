import Foundation

public enum BrainReplyState: String {
    case ready, unconfirmed, queued, needsResume, received, answered
    case dotDraft

    public var label: String {
        switch self {
        case .ready: return "Not sent"
        case .dotDraft: return "Draft for Dot · send in your private chat"
        case .unconfirmed: return "Delivery to task chat unconfirmed"
        case .queued: return "Queued in task chat"
        case .needsResume: return "Queued in task chat · awaiting resume"
        case .received: return "Received in task chat"
        case .answered: return "Answered in task chat"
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

    // Proactive work is dispatched to the task’s linked Codex chat.
    public static func queueProcess(cli: URL, threadID: String, prompt: String) -> Process {
        let process = Process()
        process.executableURL = cli
        process.arguments = ["queue", "--thread", threadID, "--message", prompt, "--resume"]
        return process
    }
}

public enum DotConversation {
    public static func webURL(_ input: String) throws -> URL {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: text), parts.scheme == "https", parts.host == "chatgpt.com",
              parts.user == nil, parts.password == nil, parts.port == nil,
              let first = parts.path.split(separator: "/").first,
              ["c", "dot", "dots"].contains(String(first)),
              first != "c" || parts.path.split(separator: "/").count == 2,
              parts.query == nil, parts.fragment == nil, let url = parts.url else {
            throw DeskError("Use the private conversation link copied from Dot in ChatGPT.")
        }
        return url
    }

    public static func replyText(to result: BrainResult, body: String) -> String {
        """
        Re: \(result.title) (T-\(String(format: "%03d", result.taskID)))
        Your update: \(result.note.work)
        \(result.note.result)

        \(body)
        """
    }
}
