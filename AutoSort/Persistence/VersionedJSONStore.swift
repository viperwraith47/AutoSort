import Foundation

/// Reads and writes one versioned JSON document with atomic replacement.
///
/// Reads never destroy data: an unreadable or future-versioned file is reported
/// and left in place, with a timestamped copy made for the owner to inspect.
public struct VersionedJSONStore<Document: VersionedDocument>: @unchecked Sendable {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public var fileName: String { fileURL.lastPathComponent }

    /// Returns `nil` when nothing has been saved yet.
    public func load() throws -> Document? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw PersistenceError.readFailed(fileName: fileName, detail: error.localizedDescription)
        }

        let probe: SchemaProbe
        do {
            probe = try decoder.decode(SchemaProbe.self, from: data)
        } catch {
            let backup = try? makeCorruptCopy()
            throw PersistenceError.corruptDocument(
                fileName: fileName,
                backupFileName: backup?.lastPathComponent,
                detail: "missing or malformed schema version"
            )
        }

        guard probe.schemaVersion == Document.currentSchemaVersion else {
            throw PersistenceError.unsupportedSchemaVersion(
                found: probe.schemaVersion,
                supported: Document.currentSchemaVersion
            )
        }

        do {
            return try decoder.decode(Document.self, from: data)
        } catch {
            let backup = try? makeCorruptCopy()
            throw PersistenceError.corruptDocument(
                fileName: fileName,
                backupFileName: backup?.lastPathComponent,
                detail: error.localizedDescription
            )
        }
    }

    /// Writes through a temporary file in the same directory and replaces the
    /// destination in one step, so a crash mid-write cannot truncate the file.
    public func save(_ document: Document) throws {
        let directory = fileURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw PersistenceError.writeFailed(fileName: fileName, detail: error.localizedDescription)
        }

        let data: Data
        do {
            data = try encoder.encode(document)
        } catch {
            throw PersistenceError.writeFailed(fileName: fileName, detail: error.localizedDescription)
        }

        do {
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            throw PersistenceError.writeFailed(fileName: fileName, detail: error.localizedDescription)
        }
    }

    private struct SchemaProbe: Decodable {
        let schemaVersion: Int
    }

    private func makeCorruptCopy() throws -> URL {
        // Built per call: `ISO8601DateFormatter` is not `Sendable`, and a shared
        // static would need locking for no real gain.
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime]
        formatter.timeZone = TimeZone(identifier: "UTC")
        let stamp = formatter.string(from: Date())
        let base = fileURL.deletingPathExtension().lastPathComponent
        let ext = fileURL.pathExtension.isEmpty ? "json" : fileURL.pathExtension
        let copy = fileURL
            .deletingLastPathComponent()
            .appendingPathComponent("\(base).corrupt-\(stamp).\(ext)")
        try FileManager.default.copyItem(at: fileURL, to: copy)
        return copy
    }
}
