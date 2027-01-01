#!/usr/bin/env swift
//
// scripts/set-file-icon.swift <icon.icns> <file-or-folder>
//
// Applies a custom Finder icon. NSWorkspace writes the FinderInfo and icon
// resource that Finder and Quick Look actually read, which the legacy
// Rez/SetFile recipe no longer does reliably on APFS.

import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(
        "usage: set-file-icon.swift <icon.icns> <file-or-folder>\n".data(using: .utf8)!
    )
    exit(2)
}

let iconPath = arguments[1]
let targetPath = arguments[2]

guard let icon = NSImage(contentsOfFile: iconPath) else {
    FileHandle.standardError.write(
        "error: could not read icon at \(iconPath)\n".data(using: .utf8)!
    )
    exit(1)
}

guard FileManager.default.fileExists(atPath: targetPath) else {
    FileHandle.standardError.write(
        "error: no file or folder at \(targetPath)\n".data(using: .utf8)!
    )
    exit(1)
}

guard NSWorkspace.shared.setIcon(icon, forFile: targetPath, options: []) else {
    FileHandle.standardError.write(
        "error: could not set the icon on \(targetPath)\n".data(using: .utf8)!
    )
    exit(1)
}

exit(0)
