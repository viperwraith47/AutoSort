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

    # A read-write image is built first because the volume icon lives on the
    # volume root as `.VolumeIcon.icns` plus a Finder custom-icon flag, and a
    # read-only compressed image cannot be modified after creation.
    local readwrite="$staging/AutoSort-rw.dmg"
    /usr/bin/hdiutil create \
        -volname "AutoSort $version" \
        -srcfolder "$volume" \
        -format UDRW \
        -ov \
        -quiet \
        "$readwrite"

    set_volume_icon "$app" "$readwrite" "$staging"

    /usr/bin/hdiutil convert \
        "$readwrite" \
        -format UDZO \
        -imagekey zlib-level=9 \
        -ov \
        -quiet \
        -o "$destination"

    /bin/rm -rf "$staging"

    [[ -s "$destination" ]] || fail "disk image was not created at $destination"

    if ! /usr/bin/hdiutil verify "$destination" >/dev/null; then
        fail "disk image failed verification: $destination"
    fi

    # Match the app inside: ad-hoc, no timestamp authority.
    if ! codesign --force --sign - "$destination" >/dev/null 2>&1; then
        printf 'warning: could not ad-hoc sign the disk image; the app inside is still signed\n' >&2
    fi

    # Applied last: a resource fork added after signing is not covered by the
    # image signature and does not disturb it.
    set_image_file_icon "$destination" "$app"
}

# actool rewrites AppIcon.icns inside the bundle with only the small legacy
# sizes and keeps the large renditions in Assets.car. Finder's custom-icon
# machinery needs the full-size .icns, so prefer the checked-in source.
app_icon() {
    local app="$1"
    local source="$ROOT_DIR/AutoSort/Resources/AppIcon.icns"
    local bundled="$app/Contents/Resources/AppIcon.icns"
    if [[ -f "$source" ]]; then
        printf '%s\n' "$source"
    elif [[ -f "$bundled" ]]; then
        printf '%s\n' "$bundled"
    fi
}

# `hdiutil create -volicon` was removed from recent macOS releases, so the icon
# is installed on a mounted read-write image instead.
set_volume_icon() {
    local app="$1"
    local image="$2"
    local staging="$3"
    local icon
    icon="$(app_icon "$app")"

    if [[ -z "$icon" ]]; then
        printf 'warning: no app icon found; the disk image will use the default volume icon\n' >&2
        return 0
    fi

    local mountpoint="$staging/mount"
    mkdir -p "$mountpoint"

    if ! /usr/bin/hdiutil attach \
        "$image" \
        -readwrite \
        -nobrowse \
        -noautoopen \
        -mountpoint "$mountpoint" \
        -quiet; then
        printf 'warning: could not mount the writable image to set its icon\n' >&2
        return 0
    fi

    /bin/cp "$icon" "$mountpoint/.VolumeIcon.icns"
    if command -v SetFile >/dev/null 2>&1; then
        # Finder uses this flag, together with .VolumeIcon.icns, to draw the
        # custom volume icon.
        SetFile -a C "$mountpoint" >/dev/null 2>&1 || true
    fi
    # Also go through NSWorkspace, which sets the flag correctly on APFS
    # volumes where the legacy SetFile path can silently do nothing.
    if command -v swift >/dev/null 2>&1; then
        swift "$ROOT_DIR/scripts/set-file-icon.swift" "$icon" "$mountpoint" >/dev/null 2>&1 || true
    fi

    if ! /usr/bin/hdiutil detach "$mountpoint" -quiet; then
        /usr/bin/hdiutil detach "$mountpoint" -force -quiet || true
    fi
}

# Gives the .dmg file itself the app icon in Finder, which VolumeIcon alone
# does not do.
set_image_file_icon() {
    local image="$1"
    local app="$2"
    local icon
    icon="$(app_icon "$app")"

    [[ -n "$icon" ]] || return 0

    if command -v swift >/dev/null 2>&1 \
        && swift "$ROOT_DIR/scripts/set-file-icon.swift" "$icon" "$image" >/dev/null 2>&1 \
        && xattr "$image" 2>/dev/null | grep -qx "com.apple.ResourceFork"; then
        return 0
    fi

    # Legacy fallback for machines without a Swift toolchain.
    command -v Rez >/dev/null 2>&1 || return 0
    command -v DeRez >/dev/null 2>&1 || return 0
    command -v SetFile >/dev/null 2>&1 || return 0

    local staging
    staging="$(mktemp -d "${TMPDIR:-/tmp}/autosort-icon.XXXXXX")"
    if /usr/bin/DeRez -only icns "$icon" > "$staging/icon.rsrc" 2>/dev/null; then
        /usr/bin/Rez -append "$staging/icon.rsrc" -o "$image" >/dev/null 2>&1 || true
        SetFile -a C "$image" >/dev/null 2>&1 || true
    fi
    /bin/rm -rf "$staging"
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
