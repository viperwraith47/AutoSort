# AutoSortUITests/ — UI tests

Drives the built app through XCUITest. Needs an interactive macOS session (not a locked
screen or headless runner). Run with `./scripts/test.sh --ui`.

| File | Covers |
|---|---|
| `OnboardingUITests.swift` | First-run flow |
| `UITestSupport.swift` | Launch and query helpers |

A UI run counts only when it is recorded in `docs/VERIFICATION.md`. The Credits-tab UI run
is listed there as pending.
