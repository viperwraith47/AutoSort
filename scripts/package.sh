#!/usr/bin/env bash
#
# ./scripts/package.sh --version 0.1.0
#
# Produces AutoSort-v<version>-universal-macos.zip and SHA256SUMS in .build/dist.
# Refuses to package anything that does not pass verify-release.sh. Never
# publishes, pushes, or uploads.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

VERSION=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --version)
            [[ $# -ge 2 ]] || fail "--version needs a value, for example: --version 0.1.0"
            VERSION="$2"
            shift 2
            ;;
        -h|--help)
            sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) fail "unknown option: $1" ;;
    esac
done

[[ -n "$VERSION" ]] || fail "--version is required, for example: ./scripts/package.sh --version 0.1.0"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][A-Za-z0-9.]+)?$ ]] \
    || fail "version '$VERSION' is not a semantic version such as 0.1.0"

require_command ditto "ditto ships with macOS."
require_command shasum "shasum ships with macOS."

APP="$RELEASE_PRODUCTS/$APP_NAME"

if [[ ! -d "$APP" ]]; then
    fail "no Release build at $APP. Run ./scripts/build.sh --release first."
fi

log "Verifying the Release build before packaging"
if ! "$ROOT_DIR/scripts/verify-release.sh" --app "$APP"; then
    fail "refusing to package: release verification failed"
fi

mkdir -p "$DIST_DIR"
ZIP_NAME="AutoSort-v${VERSION}-universal-macos.zip"
ZIP_PATH="$DIST_DIR/$ZIP_NAME"
CHECKSUM_PATH="$DIST_DIR/SHA256SUMS"

log "Packaging $ZIP_NAME"
if [[ -f "$ZIP_PATH" ]]; then
    /bin/rm -f "$ZIP_PATH"
fi

# ditto is Apple's archive tool; it preserves the bundle structure, extended
# attributes, and code signature.
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP_PATH"

[[ -s "$ZIP_PATH" ]] || fail "archive was not created at $ZIP_PATH"

write_checksums "$DIST_DIR"
ZIP_SHA="$(shasum -a 256 "$ZIP_PATH" | cut -d' ' -f1)"

log "Packaged"
note "archive:  $ZIP_PATH"
note "checksum: $CHECKSUM_PATH ($ZIP_SHA)"
note "version:  $VERSION"
note "nothing has been published, uploaded, or committed."
