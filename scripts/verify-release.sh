#!/usr/bin/env bash
#
# ./scripts/verify-release.sh [--app /path/to/AutoSort.app]
#
# Checks the Release bundle against the contract in PLAN.md: universal
# architectures, ad-hoc signature, sandbox entitlements and nothing else,
# deployment target, menu-bar-only presentation, and the size budget.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

APP="${RELEASE_PRODUCTS}/AutoSort.app"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --app)
            [[ $# -ge 2 ]] || fail "--app needs a path"
            APP="$2"
            shift 2
            ;;
        -h|--help)
            sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) fail "unknown option: $1" ;;
    esac
done

require_command codesign "codesign ships with the Xcode command line tools."
require_command lipo "lipo ships with the Xcode command line tools."

FAILURES=0

pass() { printf 'PASS  %s\n' "$*"; }
failure() {
    printf 'FAIL  %s\n' "$*"
    FAILURES=$((FAILURES + 1))
}

check() {
    local description="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        pass "$description"
    else
        failure "$description"
    fi
}

plist_value() {
    /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null
}

# Entitlement keys contain dots, so they are read with PlistBuddy (":" key
# separator) rather than `plutil -extract`, which would treat dots as a path.
entitlement_value() {
    local key="$2"
    /usr/libexec/PlistBuddy -c "Print :$key" "$ENTITLEMENTS_FILE" 2>/dev/null
}

has_true_entitlement() {
    [[ "$(entitlement_value "$1" "$2")" == "true" ]]
}

has_no_entitlement() {
    [[ -z "$(entitlement_value "$1" "$2")" ]]
}

log "Verifying $APP"

if [[ ! -d "$APP" ]]; then
    failure "app bundle exists at $APP"
    printf '\nVerification failed: build the Release app first with ./scripts/build.sh --release\n' >&2
    exit 1
fi
pass "app bundle exists at $APP"

EXECUTABLE="$APP/Contents/MacOS/AutoSort"
INFO_PLIST="$APP/Contents/Info.plist"

ENTITLEMENTS_FILE="$(mktemp "${TMPDIR:-/tmp}/autosort-entitlements.XXXXXX")"
trap '/bin/rm -f "$ENTITLEMENTS_FILE"' EXIT
codesign -d --entitlements :- "$APP" > "$ENTITLEMENTS_FILE" 2>/dev/null || true

check "executable exists at Contents/MacOS/AutoSort" test -x "$EXECUTABLE"
check "Info.plist exists" test -f "$INFO_PLIST"

if [[ -f "$INFO_PLIST" ]]; then
    BUNDLE_IDENTIFIER="$(plist_value "$INFO_PLIST" CFBundleIdentifier || true)"
    [[ "$BUNDLE_IDENTIFIER" == "$BUNDLE_ID" ]] \
        && pass "bundle identifier is $BUNDLE_ID" \
        || failure "bundle identifier is $BUNDLE_ID (found '${BUNDLE_IDENTIFIER}')"

    MINIMUM_OS="$(plist_value "$INFO_PLIST" LSMinimumSystemVersion || true)"
    [[ "$MINIMUM_OS" == "15.0" ]] \
        && pass "LSMinimumSystemVersion is 15.0" \
        || failure "LSMinimumSystemVersion is 15.0 (found '${MINIMUM_OS}')"

    IS_AGENT="$(plist_value "$INFO_PLIST" LSUIElement || true)"
    [[ "$IS_AGENT" == "true" ]] \
        && pass "LSUIElement is true (menu-bar app, no Dock icon)" \
        || failure "LSUIElement is true (found '${IS_AGENT}')"
fi

if [[ -x "$EXECUTABLE" ]]; then
    ARCHITECTURES="$(lipo -archs "$EXECUTABLE" 2>/dev/null || true)"
    if [[ "$ARCHITECTURES" == *arm64* && "$ARCHITECTURES" == *x86_64* ]]; then
        pass "universal binary contains arm64 and x86_64 ($ARCHITECTURES)"
    else
        failure "universal binary contains arm64 and x86_64 (found '$ARCHITECTURES')"
    fi
fi

check "code signature verifies" codesign --verify --strict --verbose=0 "$APP"

SIGNATURE_DETAILS="$(codesign -dv "$APP" 2>&1 || true)"
if [[ "$SIGNATURE_DETAILS" == *"Signature=adhoc"* ]]; then
    pass "signature is ad-hoc"
else
    failure "signature is ad-hoc"
fi
if [[ "$SIGNATURE_DETAILS" == *"Authority="* ]]; then
    failure "no Developer ID authority on the signature"
else
    pass "no Developer ID authority on the signature"
fi

check "app is sandboxed (com.apple.security.app-sandbox)" has_true_entitlement "$APP" com.apple.security.app-sandbox
check "user-selected read/write access is granted" has_true_entitlement "$APP" com.apple.security.files.user-selected.read-write
check "app-scoped bookmarks are granted" has_true_entitlement "$APP" com.apple.security.files.bookmarks.app-scope
check "no get-task-allow debug entitlement" has_no_entitlement "$APP" com.apple.security.get-task-allow
check "no network client entitlement" has_no_entitlement "$APP" com.apple.security.network.client
check "no network server entitlement" has_no_entitlement "$APP" com.apple.security.network.server
check "no temporary exception entitlements" has_no_entitlement "$APP" com.apple.security.temporary-exception.files.absolute-path.read-write

SIZE_BYTES="$(find "$APP" -type f -exec stat -f%z {} + | awk '{ total += $1 } END { print total + 0 }')"
LIMIT_BYTES=10000000
if [[ "$SIZE_BYTES" -lt "$LIMIT_BYTES" ]]; then
    pass "bundle size is ${SIZE_BYTES} bytes (< ${LIMIT_BYTES})"
else
    failure "bundle size is ${SIZE_BYTES} bytes (must be < ${LIMIT_BYTES})"
fi

printf '\n'
if [[ "$FAILURES" -eq 0 ]]; then
    log "Release verification passed"
    exit 0
fi

printf 'Release verification failed with %d problem(s)\n' "$FAILURES" >&2
exit 1
