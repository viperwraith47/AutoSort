import Foundation
@testable import AutoSortCore

enum Fixture {
    static func destination(_ label: String = "Documents/Reading") -> FolderReference {
        FolderReference(displayLabel: label)
    }

    static func snapshot(
        _ name: String,
        source: SourceIdentity = .unknown,
        size: Int64 = 128,
        modifiedAt: Date = Date(timeIntervalSince1970: 1_700_000_000),
        kind: EntryKind = .regularFile,
        isHidden: Bool = false,
        isTemporary: Bool = false
    ) -> FileSnapshot {
        FileSnapshot(
            url: URL(fileURLWithPath: "/tmp/\(name)"),
            identity: FileIdentity(
                device: 1,
                inode: UInt64(bitPattern: Int64(name.hashValue)) & 0x7fff_ffff_ffff_ffff
            ),
            fileName: name,
            fileExtension: FileTypeMatcher.fileExtension(of: name),
            size: size,
            modifiedAt: modifiedAt,
            kind: kind,
            isHidden: isHidden,
            isTemporaryDownload: isTemporary,
            source: source
        )
    }

    static func rule(
        id: UUID = UUID(),
        enabled: Bool = true,
        source: SourcePredicate = .anyApp,
        fileType: FileTypePredicate = .any,
        glob: String? = nil,
        destination: FolderReference = Fixture.destination()
    ) -> Rule {
        Rule(
            id: id,
            isEnabled: enabled,
            source: source,
            fileType: fileType,
            filenameGlob: glob,
            destination: destination
        )
    }
}

func uniqueTemporaryDirectory(_ label: String = "autosort") -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("\(label)-\(UUID().uuidString)", isDirectory: true)
}
