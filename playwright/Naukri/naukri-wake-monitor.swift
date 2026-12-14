import AppKit
import Darwin
import Foundation

umask(0o077)

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: naukri-wake-monitor <runner-path> <log-directory>\n", stderr)
    exit(EXIT_FAILURE)
}

let runnerPath = CommandLine.arguments[1]
let logDirectory = CommandLine.arguments[2]
let fileManager = FileManager.default
let timestampFormatter = ISO8601DateFormatter()
let logDateFormatter = DateFormatter()
logDateFormatter.locale = Locale(identifier: "en_US_POSIX")
logDateFormatter.timeZone = TimeZone.current
logDateFormatter.dateFormat = "yyyyMMdd"

// Keep wake logs separate by local date so the runner can prune diagnostics after seven days.
func appendLog(_ message: String) {
    let now = Date()
    let line = "\(timestampFormatter.string(from: now)) | \(message)\n"
    let logURL = URL(fileURLWithPath: logDirectory)
        .appendingPathComponent("wake-monitor-\(logDateFormatter.string(from: now)).log")

    if !fileManager.fileExists(atPath: logURL.path) {
        fileManager.createFile(
            atPath: logURL.path,
            contents: nil,
            attributes: [.posixPermissions: 0o600]
        )
    }

    do {
        let handle = try FileHandle(forWritingTo: logURL)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(line.utf8))
        try handle.close()
    } catch {
        fputs("Could not write wake-monitor log: \(error.localizedDescription)\n", stderr)
    }
}

let notificationCenter = NSWorkspace.shared.notificationCenter
notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification,
    object: nil,
    queue: OperationQueue.main
) { _ in
    // Let the runner apply the same lock, cooldown, credential checks, and result logging as scheduled runs.
    appendLog("System wake detected; starting the Naukri smoke test.")

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/bash")
    process.arguments = [runnerPath, "--wake"]
    process.environment = ProcessInfo.processInfo.environment

    do {
        try process.run()
        appendLog("Started runner process \(process.processIdentifier).")
    } catch {
        appendLog("Could not start runner: \(error.localizedDescription)")
    }
}

appendLog("Wake listener started.")
RunLoop.main.run()
