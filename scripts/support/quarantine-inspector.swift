// Standalone M0 evidence collector.
//
// Deliberately duplicates the app's `QuarantineParser` logic rather than
// importing it, so it can be built with a single `swiftc` invocation and run
// from Terminal (outside the sandbox) against folders the owner selects.
//
// It reports only what the `com.apple.quarantine` attribute actually contains.
// It never reads private quarantine databases, never guesses a source from
// filenames or timing, and never modifies any attribute.
import Foundation

struct Row {
    var name: String
    var type: String
    var quarantined: String
    var flags: String
    var timestamp: String
    var agent: String
    var eventIdentifier: String
}

func readQuarantine(at path: String) -> String? {
    let name = "com.apple.quarantine"
    let size = getxattr(path, name, nil, 0, 0, 0)
    guard size > 0 else { return nil }
    var buffer = [UInt8](repeating: 0, count: size)
    let read = getxattr(path, name, &buffer, size, 0, 0)
    guard read > 0 else { return nil }
    return String(decoding: buffer.prefix(read), as: UTF8.self)
}

func split(_ raw: String) -> [String] {
    raw.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
}

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    FileHandle.standardError.write(Data("usage: quarantine-inspector <folder>\n".utf8))
    exit(64)
}

let folder = URL(fileURLWithPath: arguments[1], isDirectory: true)
let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]

let contents: [URL]
do {
    contents = try FileManager.default.contentsOfDirectory(
        at: folder,
        includingPropertiesForKeys: keys,
        options: [.skipsHiddenFiles]
    )
} catch {
    FileHandle.standardError.write(Data("cannot read folder: \(error.localizedDescription)\n".utf8))
    exit(66)
}

var rows: [Row] = []
for url in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
    let values = try? url.resourceValues(forKeys: Set(keys))
    let kind: String
    if values?.isSymbolicLink == true {
        kind = "symlink"
    } else if values?.isDirectory == true {
        kind = "directory"
    } else if values?.isRegularFile == true {
        kind = "file"
    } else {
        kind = "other"
    }
    guard kind == "file" else { continue }

    let raw = readQuarantine(at: url.path)
    guard let raw else {
        rows.append(Row(name: url.lastPathComponent, type: kind, quarantined: "no",
                        flags: "-", timestamp: "-", agent: "-", eventIdentifier: "-"))
        continue
    }

    let fields = split(raw)
    let flags = fields.count > 0 ? fields[0] : "-"
    let stampField = fields.count > 1 ? fields[1] : ""
    let agent = fields.count > 2 ? fields[2] : ""
    let identifier = fields.count > 3 ? fields[3] : ""

    var stampText = "-"
    if let hex = UInt64(stampField, radix: 16) {
        let date = Date(timeIntervalSinceReferenceDate: TimeInterval(hex))
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        stampText = formatter.string(from: date)
    }

    rows.append(Row(
        name: url.lastPathComponent,
        type: kind,
        quarantined: "yes",
        flags: flags,
        timestamp: stampText,
        agent: agent.isEmpty ? "(empty)" : agent,
        eventIdentifier: identifier.isEmpty ? "(empty)" : identifier
    ))
}

let header = ["FILE", "TYPE", "QUARANTINED", "FLAGS", "TIMESTAMP(UTC)", "AGENT", "EVENT-ID"]
print(header.joined(separator: "\t"))
for row in rows {
    print([
        row.name, row.type, row.quarantined, row.flags, row.timestamp, row.agent, row.eventIdentifier
    ].joined(separator: "\t"))
}

FileHandle.standardError.write(Data("""

Notes for the M0 record:
  * The quarantine payload is `flags;hexTimestamp;agentName;eventIdentifier`.
  * `com.apple.quarantine` has no bundle-identifier field. If you need to record
    one, record it as "not present in quarantine metadata".
  * The AGENT column is the free-text name the quarantining process wrote. It is
    evidence of who quarantined the file, which is not necessarily the app that
    downloaded it. Decide distinguishability from these observations only.

""".utf8))
