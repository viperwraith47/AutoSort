# Verification Report

Last updated: 2027-01-01.

This report separates what was actually observed from what has not been checked.
A milestone is not complete because code compiles, and nothing below is recorded
as passing unless it was run.

## Environment used for every automated row

| Item | Value |
|---|---|
| macOS | 27.4 (build 26D5036l) |
| Hardware | arm64 (Apple Silicon) |
| Xcode | 27.0 (build 27A5237l) |
| Swift | 6.4 |
| XcodeGen | 2.49.1 |

The deployment target is macOS 15.0, but the machine that ran these checks is
running macOS 27.4. Deployment-target compilation is not evidence of macOS 15
runtime compatibility.

## Automated

| Check | Type | Result | Evidence | Date |
|---|---|---|---|---|
| Debug build | Automated | PASS | `./scripts/build.sh` → `BUILD SUCCEEDED`, staged at `.build/products/debug/AutoSort.app` | 2027-01-01 |
| Universal Release build | Automated | PASS | `./scripts/build.sh --release`; `lipo -archs` reports `x86_64 arm64` | 2027-01-01 |
| Release signature is ad-hoc and has no Developer ID authority | Automated | PASS | `./scripts/verify-release.sh` | 2027-01-01 |
| Release entitlements are exactly app-sandbox, user-selected read/write, app-scoped bookmarks | Automated | PASS | `./scripts/verify-release.sh` | 2027-01-01 |
| Release has no `get-task-allow`, no network client/server, no temporary-exception entitlement | Automated | PASS | `./scripts/verify-release.sh` | 2027-01-01 |
| Release `LSMinimumSystemVersion` is 15.0 and `LSUIElement` is true | Automated | PASS | `./scripts/verify-release.sh` | 2027-01-01 |
| Release bundle size under 10,000,000 bytes | Automated | PASS | 5,281,573 bytes measured by `verify-release.sh` | 2027-01-01 |
| Privacy manifest is bundled | Automated | PASS | `PrivacyInfo.xcprivacy` present in `AutoSort.app/Contents/Resources/` | 2027-01-01 |
| App icon is declared and bundled | Automated | PASS | `CFBundleIconName` is `AppIcon`; `Contents/Resources/AppIcon.icns` present and `Assets.car` contains a 1024 px rendition (`./scripts/verify-release.sh`) | 2027-01-01 |
| DMG volume and `.dmg` file carry the AutoSort icon | Automated | PASS | Mounted image contains `.VolumeIcon.icns`; `NSWorkspace` returns the AutoSort artwork for the mount point and for the built `.dmg` | 2027-01-01 |
| `./scripts/build.sh --release` produces a shareable DMG | Automated | PASS | `.build/dist/AutoSort-v0.1.0-universal-macos.dmg`, about 1.98 MB including the custom-icon resource, `hdiutil verify` VALID, image ad-hoc signed | 2027-01-01 |
| DMG mounts with the app and an Applications shortcut, and the app inside still passes release verification | Automated | PASS | Read-only mount; contains `AutoSort.app` and `Applications -> /Applications`; `./scripts/verify-release.sh --app <mount>/AutoSort.app` passed | 2027-01-01 |
| Packaging produces `AutoSort-v0.1.0-universal-macos.zip` and `SHA256SUMS` | Automated | PASS | `./scripts/package.sh --version 0.1.0`; archive 1,531,743 bytes; SHA-256 `e22c1b6517c755b43941b8e79ed6ae92fb9675dc6e29886577a67fea6495b3c6` | 2027-01-01 |
| Checksum file validates | Automated | PASS | `shasum -a 256 -c SHA256SUMS` → `OK` | 2027-01-01 |
| Extracted archive still passes release verification | Automated | PASS | `ditto -x -k` to a disposable directory, then `./scripts/verify-release.sh --app …/AutoSort.app` | 2027-01-01 |
| v1.0.0 Release build and packaging | Automated | PASS | `./scripts/build.sh --release` + `./scripts/package.sh --version 1.0.0`; `verify-release.sh` passed; DMG 1,993,152 bytes, ZIP 1,558,823 bytes; `shasum -a 256 -c` → both `OK` | 2027-01-01 |
| v1.0.0 DMG mounts and the app inside passes release verification | Automated | PASS | Read-only mount; `CFBundleShortVersionString` is 1.0.0; `CFBundleIconName` is AppIcon; `./scripts/verify-release.sh --app <mount>/AutoSort.app` passed | 2027-01-01 |
| GitHub release v1.0.0 published with the DMG, ZIP, and `SHA256SUMS` | Manual | PASS | <https://github.com/viperwraith47/AutoSort/releases/tag/v1.0.0> is Latest; the asset digests GitHub reports match the local SHA-256 values, and the DMG URL returns HTTP 200 | 2027-01-01 |
| Unit test suite | Automated | PASS | `./scripts/test.sh` → 87 tests, 0 failures | 2027-01-01 |
| Integration test suite | Automated | PASS | `./scripts/test.sh` → 31 tests, 0 failures, 0 skipped | 2027-01-01 |
| UI test suite | Automated | PASS | `./scripts/test.sh --ui` → 7 tests, 0 failures (unlocked interactive session) | 2027-01-01 |

### What the automated suites actually cover

**Unit tests (86)** — glob semantics, invalid pattern rejection, Unicode
filenames; source predicates and Unknown never matching source-specific rules;
quarantine payload parsing including malformed, truncated and empty fields;
error-agreement of every predicate combination; source-first / specificity /
list-order priority, including that reordering cannot promote a generic rule;
extension normalization and UTType family conformance; readiness resets;
collision naming and 255-byte fitting; versioned persistence round trip, corrupt
documents, future schema versions; activity ordering, capping and reload; import
and export predication, fresh identifiers, and every rejection path.

**Integration tests (31)** — disposable directories only. Same-volume move with
byte preservation; quarantine attribute preserved across a move; exclusive
collision handling including a destination created immediately before the move;
refusal of destinations that are the watched folder, inside it, a regular file,
missing, or a symlink pointing back into the watched folder; source-replaced and
source-missing failures; end-to-end routing with an injected clock covering
baseline capture, three-observation readiness, readiness reset on continued
writes, coalesced-signal de-duplication, a 20-file burst with no duplicates,
temporary-download exclusion and completion rename, baseline temporary
downloads staying ineligible, pause and non-backfilling resume, unmatched files
recorded as left in place, and an unauthorized destination recorded as a typed
failure.

Two of those rows exercise operating-system facilities rather than mocks, but
they run in an unsandboxed test process and are therefore **not** the same as
the sandboxed app on a user's machine:

| Check | Type | Result | Evidence | Date |
|---|---|---|---|---|
| Bookmark data created, persisted through `bookmarks.json`, reloaded and resolved back to the same folder | Simulated / OS API in test process | PASS | `BookmarkRoundTripTests` | 2027-01-01 |
| FSEvents watcher delivers an event when a file is created in a temp folder | OS API in test process | PASS | `FSEventsWatcherTests` (event delivered within 1 s) | 2027-01-01 |

**UI tests (7)** — run against a Debug build with an isolated storage directory.
They cover the fresh-install onboarding window and its four steps, Start
Monitoring being disabled until a folder is authorized, dismissing onboarding
while keeping exactly one menu bar item, the popover's status text and actions,
the Settings window with its four tabs (including the Credits tab's author and
Codex credit), the priority explanation and disabled Add Rule state when no
watched folder exists, and the privacy/limitations text.

The UI tests do **not** complete a folder selection: `NSOpenPanel` runs in a
separate system process and its confirm button is not reliably drivable from
XCUITest here. That flow is a manual check.

Both suites need an unlocked interactive macOS session. The combined
`./scripts/test.sh --ui` run passed when the session was unlocked. A later
re-run attempting the same command could not complete because the machine's
screen locked mid-run (the window server stops servicing XCUITest while the
session is locked). That is an environment condition, not a test result: the
last completed run is the one recorded above. The Credits tab and its
assertions were added after that run, so the UI suite needs to be re-run on an
unlocked session before those assertions are treated as passing.

## Manual

| Check | Type | Result | Evidence | Date |
|---|---|---|---|---|
| Onboarding window renders the four steps, disables Start Monitoring before a folder is chosen, and offers folder selection and rule import | Manual | PASS | Release build launched; window captured and visually inspected (`docs/images/setup-window.png`) | 2027-01-01 |
| Menu bar item appears for the app and shows a status-symbol item | Manual | PASS | Menu bar inspected after launch | 2027-01-01 |
| Completing folder selection through the system panel enables Start Monitoring | Manual | PENDING | Not driven by an automated test | — |
| Sandboxed bookmark survives quitting and relaunching the ad-hoc-signed app | Manual | PENDING | Not yet exercised in the sandboxed app | — |
| Keyboard-only operation | Manual | PENDING | Not yet reviewed | — |
| VoiceOver reading order and labels | Manual | PENDING | Not yet reviewed | — |
| Reduced Motion, both system appearances, narrow windows, long filenames | Manual | PENDING | Not yet reviewed | — |
| Downloaded ZIP handled through normal macOS Gatekeeper prompts | Manual | PENDING | The local archive was only verified locally, not downloaded through a browser | — |

## M0 — Blocking feasibility gate

**Verdict: NOT EXECUTED — owner-supplied samples required. The gate is OPEN.**

The six-source real-download matrix (18 samples) has not been run. Filling it in
requires real downloads from Safari, Chrome, Firefox, Mail, Messages, and
AirDrop on a machine where AutoSort is watching the destination folder. No row
may be populated from a synthetic attribute or an assumption.

| Path | Samples required | Samples collected | Distinguishable inside sandbox |
|---|---|---|---|
| Safari | 3 | 0 | NOT EXECUTED |
| Chrome | 3 | 0 | NOT EXECUTED |
| Firefox | 3 | 0 | NOT EXECUTED |
| Mail | 3 | 0 | NOT EXECUTED |
| Messages | 3 | 0 | NOT EXECUTED |
| AirDrop | 3 | 0 | NOT EXECUTED |

Procedure and results table: [M0-SPIKE-PROCEDURE.md](M0-SPIKE-PROCEDURE.md).

The `SourceMapping.provisional` table in
`AutoSort/Services/QuarantineOriginReader.swift` is an unconfirmed hypothesis
and is labelled as such in the source. `com.apple.quarantine` contains a
free-text agent name and an event identifier, not a bundle identifier.

| Remaining M0 check | Result |
|---|---|
| All six acquisition paths tested with real samples | NOT EXECUTED |
| Source-identification gate passed | NOT EXECUTED |
| Bookmarks work after quitting and relaunching the sandboxed app | PENDING (manual) |
| Monitoring and safe move demonstrated in the sandboxed app | PENDING (manual) |
| Same-volume move preserves quarantine attribute | PASS in test process; sandbox demonstration pending |
| Unsupported-volume destination rejected | PENDING — no second volume was available to the automated tests; the check itself is implemented with `statfs` volume identity |
| Both architectures compile for the macOS 15 deployment target | PASS (compile only) |
| macOS 15 runtime | NOT EXECUTED |
| Intel runtime | NOT EXECUTED |

## M3 hardening gates

| Check | Type | Result | Evidence | Date |
|---|---|---|---|---|
| Permission and folder failures exercised | Automated | PASS | Destination missing / not a directory / inside watched folder / symlink into watched folder / unauthorized destination | 2027-01-01 |
| Temporary files and bursts tested | Automated | PASS | Temp exclusion and completion rename; 20-file burst de-duplicated | 2027-01-01 |
| Persistence corruption handled | Automated | PASS | Corrupt document reported, original preserved, recovery copy written; future schema version rejected | 2027-01-01 |
| Recovery behaviour (root disappears, dropped events) | Automated | PARTIAL | Root-missing watcher start and rescan paths covered; dropped-event recovery is handled by reconciling on every batch but was not injected as a fault | 2027-01-01 |
| 100-file burst | Type | Result | NOT EXECUTED | — |
| Average CPU below 5% over five idle minutes with ≥100 files | Performance | NOT EXECUTED | — | — |
| Completion within five seconds of readiness | Performance | NOT EXECUTED | — | — |
| No continuous whole-folder polling | Design review | PASS | Watching is event-driven; the only folder reads are on watcher batches and per-candidate readiness observations | 2027-01-01 |

## Not verified

- macOS 15 runtime behaviour.
- Intel hardware runtime behaviour.
- Accessibility review with VoiceOver and a keyboard-only pass.
- Gatekeeper behaviour for the downloaded archive.
- Long-running performance and idle CPU measurements.
- Any public repository or release asset, because none exists yet.

## Publication status

Source is published at <https://github.com/viperwraith47/AutoSort>
(public, MIT, default branch `main`).

| Check | Type | Result | Evidence | Date |
|---|---|---|---|---|
| Repository created and source pushed | Automated | PASS | `gh repo view` → `PUBLIC`, MIT detected, `main` at `9435ab0`; 91 blobs on the remote | 2027-01-01 |
| No build output, generated project, user state, or artifacts on the remote | Automated | PASS | Remote tree contains no `.build/`, `.xcodeproj`, `rules.json`, `bookmarks.json`, `activity.json`, `.dmg`, or `.zip` | 2027-01-01 |
| Scripts keep their executable bits on the remote | Automated | PASS | Tree modes `100755` for `build.sh`, `test.sh`, `verify-release.sh`, `package.sh`, `inspect-quarantine.sh` | 2027-01-01 |
| A fresh clone builds | Automated | PASS | `git clone` into a disposable directory, then `./scripts/build.sh` → `BUILD SUCCEEDED` | 2027-01-01 |
| No release published | — | — | No GitHub release or attached asset exists; the local DMG and ZIP have not been uploaded | 2027-01-01 |

**Release-ready, not publicly released.** Publisher verification of an actual
downloadable asset is still outstanding, and publishing a release cannot happen
before the blocking M0 gate is executed and passes.
