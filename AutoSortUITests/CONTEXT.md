# UI tests

XCUITest coverage for onboarding, menu-bar status, settings, rule controls, credits, and
privacy/limitations text.

## Open for

| Job | Read first |
|---|---|
| Shared UI setup | `IntegrationSupport.swift` and test support files in this folder |
| Onboarding | `OnboardingUITests.swift` |
| Settings and tabs | files named for settings or credits |
| Menu-bar popover | files named for popover or menu bar |

## Skip

Skip filesystem integration tests when investigating a view assertion. The system folder
chooser is a separate process and may require a manual check; consult `docs/VERIFICATION.md`.
