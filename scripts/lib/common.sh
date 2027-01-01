#!/usr/bin/env bash
#
# Shared helpers for the AutoSort scripts. Source this file; do not execute it.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCHEME="AutoSort"
PROJECT="$ROOT_DIR/AutoSort.xcodeproj"
BUILD_ROOT="$ROOT_DIR/.build"
DERIVED_DEBUG="$BUILD_ROOT/DerivedData-Debug"
DERIVED_RELEASE="$BUILD_ROOT/DerivedData-Release"
DERIVED_TEST="$BUILD_ROOT/DerivedData-Test"
DEBUG_PRODUCTS="$BUILD_ROOT/products/debug"
RELEASE_PRODUCTS="$BUILD_ROOT/products/release"
DIST_DIR="$BUILD_ROOT/dist"
APP_NAME="AutoSort.app"
BUNDLE_ID="io.github.viperwraith47.AutoSort"

log() { printf '==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
fail() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

require_command() {
    local command_name="$1"
    local hint="$2"
    if ! command -v "$command_name" >/dev/null 2>&1; then
        fail "$command_name was not found. $hint"
    fi
}

require_toolchain() {
    require_command xcodebuild "Install Xcode and run 'xcode-select -p' to confirm the developer directory."
    require_command xcodegen "Install XcodeGen with 'brew install xcodegen'."
    if ! xcodebuild -version >/dev/null 2>&1; then
        fail "xcodebuild is present but not usable. Open Xcode once and accept its licence, then retry."
    fi
}

generate_project() {
    log "Generating AutoSort.xcodeproj from project.yml"
    (cd "$ROOT_DIR" && xcodegen generate --quiet)
}

# Copies a product out of DerivedData so later builds cannot invalidate paths
# recorded in verification output or packaging results.
stage_product() {
    local product="$1"
    local destination="$2"
    [[ -d "$product" ]] || fail "built product not found at $product"
    mkdir -p "$destination"
    local target="$destination/$APP_NAME"
    if [[ -d "$target" ]]; then
        /bin/rm -rf "$target"
    fi
    /usr/bin/ditto "$product" "$target"
    printf '%s\n' "$target"
}

# Builds a compressed, shareable disk image containing the app plus an
# /Applications shortcut so it can be dragged to install.
create_dmg() {
    local app="$1"
    local version="$2"
    local destination="$3"

    require_command hdiutil "hdiutil ships with macOS."
    require_command codesign "codesign ships with the Xcode command line tools."

    local staging
    staging="$(mktemp -d "${TMPDIR:-/tmp}/autosort-dmg.XXXXXX")"
    local volume="$staging/volume"
    mkdir -p "$volume"

    /usr/bin/ditto "$app" "$volume/$APP_NAME"
    ln -s /Applications "$volume/Applications"

    mkdir -p "$(dirname "$destination")"
    if [[ -f "$destination" ]]; then
        /bin/rm -f "$destination"
    fi

    /usr/bin/hdiutil create \
        -volname "AutoSort $version" \
        -srcfolder "$volume" \
        -format UDZO \
        -ov \
        -quiet \
        "$destination"

    /bin/rm -rf "$staging"

    [[ -s "$destination" ]] || fail "disk image was not created at $destination"

    if ! /usr/bin/hdiutil verify "$destination" >/dev/null; then
        fail "disk image failed verification: $destination"
    fi

    # Match the app inside: ad-hoc, no timestamp authority.
    if ! codesign --force --sign - "$destination" >/dev/null 2>&1; then
        printf 'warning: could not ad-hoc sign the disk image; the app inside is still signed\n' >&2
    fi
}

# Writes SHA256SUMS covering every release artifact in a directory.
write_checksums() {
    local directory="$1"
    local sums="$directory/SHA256SUMS"

    (
        cd "$directory" || exit 1
        : > "$sums"
        local found=0
        for artifact in AutoSort-v*-universal-macos.*; do
            [[ -f "$artifact" ]] || continue
            shasum -a 256 "$artifact" >> "$sums"
            found=1
        done
        if [[ "$found" -ne 1 ]]; then
            printf 'error: no release artifacts to checksum in %s\n' "$directory" >&2
            exit 1
        fi
    )
}
