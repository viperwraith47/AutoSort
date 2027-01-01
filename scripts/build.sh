#!/usr/bin/env bash
#
# ./scripts/build.sh            Debug build
# ./scripts/build.sh --release  Universal ad-hoc-signed Release build + shareable DMG
# ./scripts/build.sh --dmg      Same as --release: compiles the app into a DMG

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

CONFIGURATION="Debug"
for argument in "$@"; do
    case "$argument" in
        --release|--dmg) CONFIGURATION="Release" ;;
        -h|--help)
            sed -n '2,6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) fail "unknown option: $argument (expected none, --release, or --dmg)" ;;
    esac
done

require_toolchain
generate_project

if [[ "$CONFIGURATION" == "Release" ]]; then
    DERIVED="$DERIVED_RELEASE"
    PRODUCTS="$RELEASE_PRODUCTS"
else
    DERIVED="$DERIVED_DEBUG"
    PRODUCTS="$DEBUG_PRODUCTS"
fi

log "Building $CONFIGURATION"
note "derived data: $DERIVED"

# A generic destination is required for Release: a concrete macOS destination
# narrows the build to the host architecture and silently drops the other slice.
DESTINATION="platform=macOS"
if [[ "$CONFIGURATION" == "Release" ]]; then
    DESTINATION="generic/platform=macOS"
fi

xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -destination "$DESTINATION" \
    -derivedDataPath "$DERIVED" \
    build

BUILT="$DERIVED/Build/Products/$CONFIGURATION/$APP_NAME"
STAGED="$(stage_product "$BUILT" "$PRODUCTS")"

if [[ "$CONFIGURATION" != "Release" ]]; then
    log "Built $STAGED"
    note "next: ./scripts/build.sh --release   (universal app + shareable DMG)"
    exit 0
fi

log "Verifying the Release build"
"$ROOT_DIR/scripts/verify-release.sh" --app "$STAGED"

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$STAGED/Contents/Info.plist" 2>/dev/null || true)"
[[ -n "$VERSION" ]] || fail "could not read CFBundleShortVersionString from the built app"

DMG_NAME="AutoSort-v${VERSION}-universal-macos.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"

log "Creating $DMG_NAME"
create_dmg "$STAGED" "$VERSION" "$DMG_PATH"
write_checksums "$DIST_DIR"

log "Built $STAGED"
note "universal:  $(lipo -archs "$STAGED/Contents/MacOS/AutoSort")"
note "disk image: $DMG_PATH"
note "checksum:   $DIST_DIR/SHA256SUMS ($(shasum -a 256 "$DMG_PATH" | cut -d' ' -f1))"
note "mount with: open \"$DMG_PATH\""
