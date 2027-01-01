#!/usr/bin/env bash
#
# ./scripts/test.sh       Unit + integration tests
# ./scripts/test.sh --ui  Adds the UI test target (needs an interactive macOS session)

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

RUN_UI=0
for argument in "$@"; do
    case "$argument" in
        --ui) RUN_UI=1 ;;
        -h|--help)
            sed -n '2,4p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) fail "unknown option: $argument (expected none or --ui)" ;;
    esac
done

require_toolchain
generate_project

ONLY_TESTING=(
    -only-testing:AutoSortTests
    -only-testing:AutoSortIntegrationTests
)
if [[ "$RUN_UI" == "1" ]]; then
    ONLY_TESTING+=(-only-testing:AutoSortUITests)
    if [[ -z "${TERM_PROGRAM:-}" ]] && [[ ! -t 0 ]]; then
        note "UI tests need an interactive macOS session; if this run cannot reach the window server it will fail."
    fi
fi

log "Running tests (UI: $([[ "$RUN_UI" == "1" ]] && echo included || echo skipped))"
xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Debug \
    -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED_TEST" \
    test \
    "${ONLY_TESTING[@]}"

log "Tests finished"
