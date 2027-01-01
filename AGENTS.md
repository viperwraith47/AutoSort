# Repository Guidelines

AutoSort is a sandboxed macOS menu-bar app that moves new downloads into authorized folders using user-defined rules. `PLAN.md` is the implementation contract; follow its milestones in order. The scaffold is not implemented yet, so the layout and commands below are the intended contract.

## Project Structure & Module Organization

- `project.yml` — XcodeGen spec; regenerate the project after edits.
- `AutoSort/App|Core|Services|Persistence|UI/` — lifecycle, rules, platform services, storage, and SwiftUI.
- `AutoSortTests/`, `AutoSortIntegrationTests/`, `AutoSortUITests/` — XCTest suites.
- `scripts/`, `docs/` — automation and verification evidence.

Keep the app target small and core logic independently testable.

## Build, Test, and Development Commands

```sh
xcodegen generate
./scripts/build.sh
./scripts/build.sh --release
./scripts/test.sh
./scripts/test.sh --ui
./scripts/verify-release.sh
./scripts/package.sh --version 0.1.0
```

`build.sh` creates Debug or a universal ad-hoc-signed Release; `test.sh` runs unit/integration tests (`--ui` for UI); `verify-release.sh` checks bundle, architectures, entitlements, and size; `package.sh` emits the ZIP and checksum. Open `AutoSort.xcodeproj` for local work. Scripts fail clearly and never publish.

## Coding Style & Naming Conventions

Use Swift 6, strict concurrency, and Apple frameworks only. Indent four spaces. Use `UpperCamelCase` for types, `lowerCamelCase` for members, and filenames matching the primary type. Keep UI state on `@MainActor`; serialize moves in an actor and keep blocking filesystem work off-main. No formatter/linter is configured; match Xcode.

## Testing Guidelines

Use XCTest and an injectable clock. Tests use disposable folders and samples—never personal Downloads. Name tests for behavior and outcome, e.g. `testSourceSpecificRuleOutranksGenericRule()`. No coverage threshold is defined. Cover predicates, priority, globs, metadata, collisions, persistence, and import/export. Integration tests exercise sandbox access, safe moves, watcher recovery, and pause/relaunch. Record evidence in `docs/VERIFICATION.md`, separating automated, manual, simulated, and OS checks.

## Commit & Pull Request Guidelines

No Git history exists yet. Use imperative, scoped subjects such as `core: reject cross-volume destination`. Keep commits focused; exclude build output, user state, bookmarks, and secrets. PRs should explain the change, link issues, list test results, and screenshot UI changes. The M0 feasibility gate is blocking; owner approval is required for scope, dependency, entitlement, signing, or publication changes.

## Security & Agent Instructions

Use user-selected access and app-scoped bookmarks; preserve entitlements and quarantine metadata. Never bypass permissions, log private paths or contents, use personal downloads, or publish without authorization. Ask the owner before changing scope, permissions, signing, or release behavior.
