import Foundation

public enum BrainReplyState: String {
    case ready, unconfirmed, queued, needsResume, received, answered
    case dotDraft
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
