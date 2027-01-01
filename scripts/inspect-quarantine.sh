#!/usr/bin/env bash
#
# M0 evidence collector: prints the quarantine metadata AutoSort would read for
# the files in a folder. Run this from Terminal, outside the app sandbox.
#
#   ./scripts/inspect-quarantine.sh ~/Downloads
#
# Read-only. Never strips or modifies quarantine, never reads private databases.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$SCRIPT_DIR/support/quarantine-inspector.swift"

if [[ ! -f "$SOURCE" ]]; then
    echo "error: missing $SOURCE" >&2
    exit 1
fi

if ! command -v swiftc >/dev/null 2>&1; then
    echo "error: swiftc not found. Install the Xcode command line tools." >&2
    exit 1
fi

if [[ $# -lt 1 ]]; then
    echo "usage: $(basename "$0") <folder>" >&2
    exit 64
fi

TARGET="$1"
if [[ ! -d "$TARGET" ]]; then
    echo "error: not a directory: $TARGET" >&2
    exit 66
fi

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/autosort-inspect.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

swiftc -O -o "$BUILD_DIR/quarantine-inspector" "$SOURCE" >/dev/null
"$BUILD_DIR/quarantine-inspector" "$TARGET"
