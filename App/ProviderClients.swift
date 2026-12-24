import Foundation
import IllBeBackKit

/// Raised when a provider is not set up, e.g. signed out or its CLI is missing.
struct NotSetUpError: LocalizedError {
    var errorDescription: String?
}

protocol ProviderClient: Sendable {
    func fetch(now: Date) async throws -> ProviderReading
}

extension ProviderID {
    var client: any ProviderClient {
        switch self {
        case .copilot: CopilotClient()
        case .claude: ClaudeClient()
        case .chatgpt: CodexClient()
        }
    }

    /// What the user has to do before the provider can be read.
    var setupHint: String {
        switch self {
        case .copilot: "Sign in to GitHub from the settings."
        case .claude: "Install Claude Code and sign in with your Claude subscription (run `claude`, then `/login`)."
        case .chatgpt: "Install the Codex CLI (`brew install codex`) and sign in with ChatGPT (`codex login`)."
        }
    }
}

/// GitHub Copilot: the entitlement endpoint behind the GitHub web session.
struct CopilotClient: ProviderClient {
    func fetch(now: Date) async throws -> ProviderReading {
        let cookies = await GitHubSession.cookies()
        do {
            let entitlement = try await EntitlementClient().fetch(cookies: cookies)
            guard let reading = entitlement.reading else { throw EntitlementError.invalidResponse }
            return reading
        } catch EntitlementError.signedOut {
            throw NotSetUpError(errorDescription: "Not signed in to GitHub")
        }
    }
}

/// Claude: the `usage_report` of Claude Code's `/usage` command. It is answered
/// locally from the subscription's rate limit headers and uses no tokens.
struct ClaudeClient: ProviderClient {
    func fetch(now: Date) async throws -> ProviderReading {
        guard let claude = await CommandRunner.locate("claude") else {
            throw NotSetUpError(errorDescription: "Claude Code not found")
        }

        let output = try await CommandRunner.run(claude, arguments: [
            "-p", "/usage",
            "--output-format", "stream-json", "--verbose",
            "--max-turns", "1",
            "--no-session-persistence",
            "--strict-mcp-config",
        ], timeout: 60)

        do {
            return try ClaudeUsage.decode(streamJSON: output).reading(now: now)
        } catch ClaudeUsage.DecodingError.missingUsageReport {
            throw NotSetUpError(errorDescription: "Claude Code is not signed in with a Claude subscription")
        }
    }
}

/// ChatGPT: the `account/rateLimits/read` request of `codex app-server`.
struct CodexClient: ProviderClient {
    func fetch(now: Date) async throws -> ProviderReading {
        guard let codex = await CommandRunner.locate("codex") else {
            throw NotSetUpError(errorDescription: "Codex CLI not found")
        }

        let result = try await CommandRunner.converse(codex, arguments: ["app-server"], timeout: 30) { send in
            send(Self.message(["method": "initialize", "id": 0, "params": ["clientInfo": ["name": "illbeback", "title": "IllBeBack", "version": "1.0"]]]))
        } handle: { line, send -> Data? in
            guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let id = message["id"] as? Int
            else { return nil }

            if let error = message["error"] as? [String: Any] {
                let text = error["message"] as? String ?? "Codex returned an error"
                let lowercased = text.lowercased()
                if lowercased.contains("auth") || lowercased.contains("login") || lowercased.contains("sign in") {
                    throw NotSetUpError(errorDescription: "Codex is not signed in with ChatGPT")
                }
                throw CommandError.failed(text)
            }

            switch id {
            case 0:
                send(Self.message(["method": "initialized", "params": [String: Any]()]))
                send(Self.message(["method": "account/rateLimits/read", "id": 1, "params": ["excludeResetCreditDetails": true]]))
                return nil
            case 1:
                guard let result = message["result"] else { throw CommandError.failed("Unexpected response from Codex") }
                return try JSONSerialization.data(withJSONObject: result)
            default:
                return nil
            }
        }

        let usage = try CodexUsage.decode(from: result)
        guard usage.rateLimits != nil else {
            throw NotSetUpError(errorDescription: "Codex is not signed in with ChatGPT")
        }
        return usage.reading(now: now)
    }

    private static func message(_ object: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
    }
}
