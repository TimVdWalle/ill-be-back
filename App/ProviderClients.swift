import AppKit
import IllBeBackKit

/// What keeps a provider from being read.
enum SetupIssue: Equatable, Sendable {
    /// Its command line tool is not installed.
    case missingTool
    case signedOut
}

/// Raised when a provider is not set up, e.g. signed out or its CLI is missing.
struct NotSetUpError: LocalizedError {
    var issue: SetupIssue = .signedOut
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
        case .chatgpt: "Install the Codex CLI and sign in with ChatGPT from the settings."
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
            throw NotSetUpError(issue: .missingTool, errorDescription: "Claude Code not found")
        }

        let result = try await CommandRunner.run(claude, arguments: [
            "-p", "/usage",
            "--output-format", "stream-json", "--verbose",
            "--max-turns", "1",
            "--no-session-persistence",
            "--strict-mcp-config",
        ], timeout: 60)

        do {
            return try ClaudeUsage.decode(streamJSON: result.output).reading(now: now)
        } catch ClaudeUsage.DecodingError.missingUsageReport where result.status != 0 {
            // A failed run says why, e.g. a network error or an expired sign-in.
            let message = result.lastMessage ?? "exit status \(result.status)"
            if message.lowercased().contains("login") {
                throw NotSetUpError(errorDescription: "Claude Code is not signed in: \(message)")
            }
            throw CommandError.failed("Claude Code failed: \(message)")
        } catch ClaudeUsage.DecodingError.missingUsageReport {
            throw NotSetUpError(errorDescription: "Claude Code is not signed in with a Claude subscription")
        }
    }
}

/// ChatGPT: the `account/rateLimits/read` request of `codex app-server`.
struct CodexClient: ProviderClient {
    func fetch(now: Date) async throws -> ProviderReading {
        let result = try await Self.request("account/rateLimits/read", params: ["excludeResetCreditDetails": true])
        let usage = try CodexUsage.decode(from: JSONSerialization.data(withJSONObject: result))
        guard usage.rateLimits != nil else {
            throw NotSetUpError(errorDescription: "Codex is not signed in with ChatGPT")
        }
        return usage.reading(now: now)
    }

    private static func locate() async throws -> URL {
        guard let codex = await CommandRunner.locate("codex") else {
            throw NotSetUpError(issue: .missingTool, errorDescription: "Codex CLI not found")
        }
        return codex
    }

    /// Sends a single request to `codex app-server` and returns its result.
    private static func request(_ method: String, params: [String: Any] = [:], timeout: TimeInterval = 30) async throws -> Any {
        let request = message(["method": method, "id": 1, "params": params])
        let result: UncheckedSendable = try await converse(timeout: timeout) { send in
            send(request)
        } handle: { message, _ in
            guard message["id"] as? Int == 1 else { return nil }
            guard let result = message["result"] else { throw CommandError.failed("Unexpected response from Codex") }
            return UncheckedSendable(result)
        }
        return result.value
    }

    /// Starts `codex app-server`, initializes the connection, then hands every
    /// message to `handle` until it returns a result. Errors are thrown; with
    /// `readsSignIn`, those about signing in mean Codex is not signed in.
    private static func converse<Result: Sendable>(
        timeout: TimeInterval,
        readsSignIn: Bool = true,
        initialized: @escaping @Sendable (_ send: (Data) -> Void) -> Void,
        handle: @escaping @Sendable (_ message: [String: Any], _ send: (Data) -> Void) throws -> Result?
    ) async throws -> Result {
        let codex = try await locate()
        return try await CommandRunner.converse(codex, arguments: ["app-server"], timeout: timeout) { send in
            send(message(["method": "initialize", "id": 0, "params": ["clientInfo": ["name": "illbeback", "title": "IllBeBack", "version": "1.0"]]]))
        } handle: { line, send -> Result? in
            guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return nil }

            if let error = message["error"] as? [String: Any] {
                let text = error["message"] as? String ?? "Codex returned an error"
                let lowercased = text.lowercased()
                if readsSignIn, lowercased.contains("auth") || lowercased.contains("login") || lowercased.contains("sign in") {
                    throw NotSetUpError(errorDescription: "Codex is not signed in with ChatGPT")
                }
                throw CommandError.failed(text)
            }

            if message["id"] as? Int == 0, message["method"] == nil {
                send(Self.message(["method": "initialized", "params": [String: Any]()]))
                initialized(send)
                return nil
            }
            return try handle(message, send)
        }
    }

    private static func message(_ object: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
    }

    // MARK: - Setup

    /// Signs in with ChatGPT through the browser: Codex hosts the callback and
    /// stores the credentials itself. Waits up to 10 minutes for the user.
    static func signIn() async throws {
        do {
            // Errors while signing in are about the sign-in itself, so they are shown as they are.
            let _: Bool = try await converse(timeout: 10 * 60, readsSignIn: false) { send in
                send(message(["method": "account/login/start", "id": 1, "params": ["type": "chatgpt"]]))
            } handle: { message, _ in
                if message["id"] as? Int == 1, let result = message["result"] as? [String: Any] {
                    guard let string = result["authUrl"] as? String, let url = URL(string: string) else {
                        throw CommandError.failed("Codex did not return a sign-in page")
                    }
                    DispatchQueue.main.async { NSWorkspace.shared.open(url) }
                    return nil
                }
                guard message["method"] as? String == "account/login/completed",
                      let params = message["params"] as? [String: Any]
                else { return nil }
                if params["success"] as? Bool == true { return true }
                throw CommandError.failed(params["error"] as? String ?? "Sign-in did not complete")
            }
        } catch CommandError.timedOut where Task.isCancelled {
            throw CancellationError()
        } catch CommandError.timedOut {
            throw CommandError.failed("Sign-in timed out")
        }
    }

    static func signOut() async throws {
        _ = try await request("account/logout")
    }

    /// Installs the Codex CLI with Homebrew or, failing that, npm.
    static func install() async throws {
        let command: (URL, [String])
        if let brew = await CommandRunner.locate("brew") {
            command = (brew, ["install", "codex"])
        } else if let npm = await CommandRunner.locate("npm") {
            command = (npm, ["install", "--global", "@openai/codex"])
        } else {
            throw CommandError.failed("Neither Homebrew nor npm was found. Install Homebrew from brew.sh, or the Codex CLI from github.com/openai/codex.")
        }

        let result = try await CommandRunner.run(command.0, arguments: command.1, timeout: 15 * 60)
        guard result.status == 0, await CommandRunner.locate("codex") != nil else {
            throw CommandError.failed("Installing Codex failed: \(result.lastMessage ?? "unknown error")")
        }
    }
}

/// Passes a JSON value, which is immutable once parsed, across concurrency domains.
private struct UncheckedSendable: @unchecked Sendable {
    let value: Any
    init(_ value: Any) { self.value = value }
}
