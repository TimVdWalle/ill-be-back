import Foundation

enum CommandError: LocalizedError {
    case timedOut(String)
    case failed(String)

    var errorDescription: String? {
        switch self {
        case let .timedOut(name): "\(name) did not respond in time"
        case let .failed(message): message
        }
    }
}

/// What a finished command returned.
struct CommandResult: Sendable {
    var status: Int32
    var output: Data
    var errorOutput: Data

    /// The last non-empty line of the error output, or else of the output,
    /// which usually says why a command failed.
    var lastMessage: String? {
        for data in [errorOutput, output] {
            let line = String(decoding: data, as: UTF8.self)
                .split(separator: "\n")
                .last { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            if let line { return line.trimmingCharacters(in: .whitespaces) }
        }
        return nil
    }
}

/// Finds and runs command line tools. Apps launched from Finder do not inherit
/// the shell's `PATH`, so common install locations are searched as well.
enum CommandRunner {
    private static var home: String { FileManager.default.homeDirectoryForCurrentUser.path }

    static var searchPaths: [String] {
        [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/.claude/local",
            "\(home)/.npm-global/bin",
            "\(home)/.bun/bin",
            "\(home)/.volta/bin",
            "/usr/bin",
        ]
    }

    /// `PATH` for child processes, so tools implemented as scripts find `node` and friends.
    static var environment: [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let path = (searchPaths + [environment["PATH"] ?? ""]).joined(separator: ":")
        environment["PATH"] = path
        return environment
    }

    /// Locates `name` in the usual install locations, falling back to a login shell.
    static func locate(_ name: String) async -> URL? {
        let fileManager = FileManager.default
        for directory in searchPaths {
            let path = "\(directory)/\(name)"
            if fileManager.isExecutableFile(atPath: path) { return URL(fileURLWithPath: path) }
        }

        let shell = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh")
        guard let result = try? await run(shell, arguments: ["-lc", "command -v \(name)"], timeout: 10),
              let path = String(data: result.output, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              path.hasPrefix("/"), fileManager.isExecutableFile(atPath: path)
        else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Runs `executable` to completion. Cancelling the task terminates it.
    static func run(_ executable: URL, arguments: [String], timeout: TimeInterval) async throws -> CommandResult {
        let box = ProcessBox(makeProcess(executable, arguments: arguments))
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    do {
                        let process = box.process
                        let output = Pipe()
                        let errorOutput = Pipe()
                        process.standardOutput = output
                        process.standardError = errorOutput
                        process.standardInput = FileHandle.nullDevice
                        try box.start()

                        let timer = terminate(process, after: timeout)
                        // Read the error output alongside, so neither pipe fills up and blocks the process.
                        let errorData = DataBox()
                        let errorRead = DispatchGroup()
                        errorRead.enter()
                        DispatchQueue.global(qos: .utility).async {
                            errorData.data = errorOutput.fileHandleForReading.readDataToEndOfFile()
                            errorRead.leave()
                        }
                        let data = output.fileHandleForReading.readDataToEndOfFile()
                        errorRead.wait()
                        process.waitUntilExit()
                        timer.cancel()

                        if process.terminationReason == .uncaughtSignal { throw CommandError.timedOut(executable.lastPathComponent) }
                        continuation.resume(returning: CommandResult(status: process.terminationStatus, output: data, errorOutput: errorData.data))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            box.cancel()
        }
    }

    /// Starts a long-running process speaking newline-delimited JSON on its
    /// standard input and output, and hands each line to `handle` until it
    /// returns a result. Cancelling the task terminates the process.
    static func converse<Result: Sendable>(
        _ executable: URL,
        arguments: [String],
        timeout: TimeInterval,
        start: @escaping @Sendable (_ send: (Data) -> Void) -> Void,
        handle: @escaping @Sendable (_ line: Data, _ send: (Data) -> Void) throws -> Result?
    ) async throws -> Result {
        let box = ProcessBox(makeProcess(executable, arguments: arguments))
        return try await withTaskCancellationHandler {
            try await converse(box, timeout: timeout, start: start, handle: handle)
        } onCancel: {
            box.cancel()
        }
    }

    private static func converse<Result: Sendable>(
        _ box: ProcessBox,
        timeout: TimeInterval,
        start: @escaping @Sendable (_ send: (Data) -> Void) -> Void,
        handle: @escaping @Sendable (_ line: Data, _ send: (Data) -> Void) throws -> Result?
    ) async throws -> Result {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                do {
                    let process = box.process
                    let name = process.executableURL?.lastPathComponent ?? "Command"
                    let input = Pipe()
                    let output = Pipe()
                    process.standardInput = input
                    process.standardOutput = output
                    try box.start()

                    let timer = terminate(process, after: timeout)
                    defer {
                        timer.cancel()
                        if process.isRunning { process.terminate() }
                    }

                    // `write(contentsOf:)` throws instead of raising an exception
                    // when the process has already exited; reading then reports it.
                    let send: (Data) -> Void = { message in
                        try? input.fileHandleForWriting.write(contentsOf: message + Data("\n".utf8))
                    }
                    start(send)

                    var buffer = Data()
                    while true {
                        let chunk = output.fileHandleForReading.availableData
                        guard !chunk.isEmpty else {
                            process.waitUntilExit()
                            if process.terminationReason == .uncaughtSignal { throw CommandError.timedOut(name) }
                            throw CommandError.failed("\(name) exited unexpectedly")
                        }
                        buffer.append(chunk)
                        while let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                            let line = buffer[buffer.startIndex..<newline]
                            buffer = Data(buffer[buffer.index(after: newline)...])
                            if !line.isEmpty, let result = try handle(Data(line), send) {
                                continuation.resume(returning: result)
                                return
                            }
                        }
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func makeProcess(_ executable: URL, arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardError = FileHandle.nullDevice
        return process
    }

    private static func terminate(_ process: Process, after timeout: TimeInterval) -> DispatchWorkItem {
        let box = ProcessBox(process)
        let timer = DispatchWorkItem {
            if box.process.isRunning { box.process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timer)
        return timer
    }
}

/// Data read on another thread; the `DispatchGroup` wait orders the access.
private final class DataBox: @unchecked Sendable {
    var data = Data()
}

/// A process shared with a cancellation handler, which may run before the
/// process has started.
private final class ProcessBox: @unchecked Sendable {
    let process: Process
    private let lock = NSLock()
    private var isCancelled = false

    init(_ process: Process) { self.process = process }

    /// Starts the process, unless the task was cancelled before.
    func start() throws {
        try lock.withLock {
            if isCancelled { throw CancellationError() }
            try process.run()
        }
    }

    func cancel() {
        lock.withLock {
            isCancelled = true
            if process.isRunning { process.terminate() }
        }
    }
}
