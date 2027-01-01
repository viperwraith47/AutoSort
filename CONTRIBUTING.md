# Contributing

AutoSort is a small Swift 6 macOS app with no third-party runtime dependencies.
`PLAN.md` is the implementation contract; changes that alter scope, entitlements,
signing, or release behaviour need owner approval first.

## Getting set up

Requirements: macOS 15 or later, Xcode with Swift 6, and XcodeGen
(`brew install xcodegen`).

```sh
xcodegen generate
./scripts/build.sh
./scripts/test.sh
./scripts/test.sh --ui
```

`AutoSort.xcodeproj` is generated and not tracked. Regenerate it after adding
files.

## Layout

- `AutoSort/Core` — pure rules, matching, priority, globs, models, the routing
  coordinator.
- `AutoSort/Services` — watcher, quarantine reader, file inspector, mover,
  bookmark access, volume checks.
- `AutoSort/Persistence` — versioned JSON documents and preferences.
- `AutoSort/App`, `AutoSort/UI` — lifecycle, wiring, and SwiftUI.
- `AutoSortTests`, `AutoSortIntegrationTests`, `AutoSortUITests` — XCTest suites.

Core logic belongs in the library and must stay testable without a UI.

## Style

Four-space indentation. `UpperCamelCase` for types, `lowerCamelCase` for members,
one primary type per file. Keep UI-observable state on `@MainActor`, serialise
moves through the routing coordinator actor, and keep blocking filesystem work
off the main actor. No formatter or linter is configured; match Xcode.

## Tests

Name tests for the behaviour they pin down, for example
`testSourceSpecificRuleOutranksGenericRule()`.

Use disposable folders and generated samples only. Never point a test at a real
Downloads folder, and never test by moving a real file. Timing-sensitive tests
inject `ManualRoutingClock`; nothing should sleep on the wall clock.

Separate what a test actually proves: simulated services, automated filesystem
tests, and operating-system checks belong in different rows of
`docs/VERIFICATION.md`.

## Verifying a change

Run `./scripts/test.sh` before sending a change. If you change packaging,
entitlements, or release settings, also run:

```sh
./scripts/build.sh --release
./scripts/verify-release.sh
```

Record new evidence in `docs/VERIFICATION.md` rather than claiming a pass in
prose.

## What not to commit

Build output, `AutoSort.xcodeproj`, user state (`rules.json`, `bookmarks.json`,
`activity.json`), security-scoped bookmarks, signing material, or secrets.

## Signing and permissions

Do not weaken a gate to make a build succeed. The M0 feasibility gate in
`PLAN.md` is blocking, and the sandbox entitlements are part of the product
definition.
