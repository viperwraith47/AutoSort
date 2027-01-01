# AutoSort — Complete Codex Build Guide

**Intended location:** `/Users/Tanushk_47/Documents/Projects_beta/AutoSort/PLAN.md`  
**Document status:** Prepared in chat; not saved while Plan Mode is active.  
**Goal:** Give Codex a self-contained guide to build, verify, document, and prepare AutoSort for public release.

## 1. Product and Confirmed Decisions

AutoSort is a native macOS menu-bar app that watches Downloads and moves newly arriving files into user-selected folders according to rules.

Examples:

- PDFs from Safari → Documents/Reading.
- Images from Messages → Pictures/Received.
- Files named `invoice-*.pdf` → Documents/Bills.
- Unmatched files → remain in Downloads.

| Area | Confirmed decision |
|---|---|
| Platform | macOS 15 Sequoia or later |
| Architectures | Apple Silicon and Intel |
| Implementation | Swift 6, SwiftUI, native Apple frameworks |
| Interface | Menu-bar app and settings window |
| Watching | New, top-level files in one user-selected Downloads folder |
| Existing files | Leave untouched; no cleanup or backfill |
| Source detection | Validate first; stop if unreliable |
| Missing metadata after validation | Show Unknown and allow generic rules |
| Rule priority | Source-specific first, then more predicates, then list order |
| Moves | Same local filesystem volume only |
| Permissions | Sandboxed, user-selected folders, security-scoped bookmarks |
| Privacy | Local only; no accounts, telemetry, cloud, or network access |
| License | MIT |
| Release | Public source and downloadable universal app ZIP |
| Signing | Ad-hoc only; no Developer ID or notarization |
| Size | Release app bundle below 10,000,000 bytes |

### Not included in v1

- Recursive watching or automatic sorting of existing files.
- Cross-volume, external-volume, or network-share destinations.
- Accessibility permissions, Full Disk Access, or permission bypasses.
- File-content inspection, scripts, regex rules, or automatic folder creation.
- Cloud sync, accounts, subscriptions, analytics, or automatic updates.
- Login helpers, a website, or companion apps.
- Developer ID signing, notarization, or App Store distribution.

---

## 2. Operating Instructions for Codex

1. Read applicable `AGENTS.md` instructions before changing files.
2. Inspect the project folder again. It was empty during planning; preserve anything subsequently added.
3. Complete milestones in order. **M0 is a blocking feasibility gate.**
4. Use documented APIs and verify uncertain signatures against the installed SDK or official documentation.
5. Ask the owner before changing scope, weakening a gate, adding a runtime dependency, or changing permissions.
6. Implement the scaffolding described here without unrelated refactoring.
7. Never test by moving personal downloads. Use dedicated folders and disposable sample files.
8. Never log credentials, file contents, or private download URLs.
9. Do not commit, push, create a public repository, or publish a release without the necessary owner authorization.
10. Keep verification evidence current. Distinguish automated passes, manual passes, failures, and blocked checks.

Do not mark a milestone complete because code merely compiles.

### Planning environment

Inspection on 2027-01-01 found:

- An empty AutoSort project folder.
- macOS 27.4.
- Xcode 27 beta with Swift 6.4.
- XcodeGen installed.
- No repository resolved at `viperwraith47/AutoSort`.
- The principal proposed APIs typechecked with a macOS 15 deployment target.

These observations are starting context, not guarantees about the implementation environment. Deployment-target compilation does **not** establish macOS 15 runtime compatibility.

---

## 3. M0 — Validate Source Detection and Sandbox Feasibility

### Correct interpretation of quarantine metadata

Quarantine metadata can identify the **quarantining agent**, when available. It does not universally establish which application originally created or most recently saved a file.

Treat the earlier specification’s reliability claim as an unverified hypothesis.

### Minimal spike

Build only the smallest sandboxed test application necessary to:

- Select disposable source and destination folders.
- Create and restore security-scoped bookmarks.
- Receive FSEvents notifications.
- Inspect quarantine metadata.
- Perform one safe, same-volume move.
- Run with the intended ad-hoc signing configuration.

Use the final bundle identifier from the outset to reduce avoidable bookmark-identity changes.

Record the procedure and sanitized results in `docs/VERIFICATION.md`.

### Real-source test matrix

Test all six acquisition paths:

1. Safari download.
2. Chrome download.
3. Firefox download.
4. Mail attachment saved to the watched folder.
5. Messages attachment saved to the watched folder.
6. AirDrop file received into the watched folder.

Use at least three distinct samples per path: **18 real samples total**.

Record:

- macOS and application versions.
- Acquisition method.
- Presence or absence of quarantine metadata.
- Reported agent name and bundle identifier, if available.
- Relevant quarantine type.
- Whether the expected acquisition path can be distinguished without guessing.

Inspect documented quarantine resource properties. Read `com.apple.quarantine` with `getxattr()` where appropriate.

AirDrop is an acquisition path, not an ordinary application identity. Any mapping must be supported by actual observations.

Do not:

- Read private quarantine databases.
- Guess from the foreground app, filenames, URLs, or timing.
- Fabricate metadata and count it as real-world evidence.
- Strip or modify quarantine attributes.

### Blocking verdict

| Verdict | Meaning and required action |
|---|---|
| PASS | Every sample across all six paths is correctly identified inside the sandboxed app. Continue. |
| FAIL | Any path cannot be reliably distinguished. Stop and report evidence. |
| BLOCKED | A required app, transfer, permission, or device is unavailable. Ask for the missing test step. |

Do not silently remove a failing source or continue with a smaller product. The owner explicitly retained the stop criterion.

### Additional M0 checks

- Bookmarks work after quitting and relaunching the ad-hoc-signed app.
- FSEvents works for the selected folder.
- Same-volume moves preserve file contents and quarantine attributes.
- No permission beyond selected-folder access is required.
- Volume validation rejects unsupported destinations.
- Both architectures compile for the macOS 15 deployment target.

A minimum-OS runtime test is required before public release even if M0 passes on newer macOS.

---

## 4. Project Architecture and Build Contract

### Project organization

Use XcodeGen with a checked-in specification and generated Xcode project. The specification is authoritative; regenerate the project whenever it changes.

Organize responsibilities as follows:

| Area | Responsibility |
|---|---|
| App | Entry point, dependency wiring, lifecycle |
| Core | Rules, matching, precedence, routing decisions |
| Services | Watching, metadata, bookmarks, safe moves |
| Persistence | Versioned documents, preferences, activity |
| UI | Onboarding, menu bar, settings, errors |
| Tests | Unit, integration, UI |
| Scripts | Build, test, verification, packaging |
| Docs | Architecture, verification, manual test procedures |

Use an application target, an independently testable core target, and test targets. Do not introduce a package manager or third-party runtime framework.

### Build settings

- Swift 6 language mode and concurrency checking.
- macOS deployment target: 15.0.
- Release architectures: `arm64` and `x86_64`.
- Bundle identifier: `io.github.viperwraith47.AutoSort`.
- Menu-bar-first application with no persistent Dock icon.
- App Sandbox enabled.
- User-selected read/write access and app-scoped bookmarks.
- No network entitlements.
- No Developer ID or signing-team requirement.
- Ad-hoc signing for local and downloadable builds.
- Release builds must exclude debugging entitlements.

Use normal Xcode signing support. Do not invent signing-requirement workarounds to conceal sandbox failures.

### Concurrency

- Keep UI-observable state on the main actor.
- Use a routing coordinator actor to serialize routing and move decisions.
- Keep blocking filesystem operations off the main actor.
- Make clocks and platform services replaceable in tests.
- Avoid abstraction layers that do not improve testing or isolate a platform boundary.

### Core interfaces and types

| Type or boundary | Required purpose |
|---|---|
| `Rule` | Stable ID, enabled state, predicates, destination reference, order |
| `SourceIdentity` | Validated supported source or Unknown |
| `FileSnapshot` | File identity, URL, size, modification time, type, source |
| `RoutingDecision` | Selected rule and destination, or leave-in-place reason |
| `ActivityEntry` | Timestamp, filename, source, rule, destination, outcome |
| Folder-access service | Bookmarks, access lifetime, reauthorization |
| Watcher | File events and recovery signals |
| Origin reader | Metadata-to-source mapping |
| Safe mover | Exclusive same-volume moves and typed failures |
| Persistence repository | Atomic writes and version validation |
| Clock | Deterministic readiness timing |

There is no public web API or network protocol.

---

## 5. Watching, Readiness, and Lifecycle

### Start and baseline

- Watch direct children of one selected folder.
- Capture an initial baseline of file identities.
- Show Running only after baseline capture and watcher startup.
- Anything present before monitoring becomes active remains untouched.
- Never treat an ordinary modification of a baseline file as a new download.
- Repeated and coalesced events must not produce duplicate moves.

Files arriving while paused or while AutoSort is not running are not backfilled. Resume and relaunch establish a new baseline.

### Eligible entries

Only route newly arriving regular files.

Ignore:

- Subfolders and packages.
- Symbolic links and special filesystem entries.
- Hidden files.
- Known browser temporary files.

Track temporary files created during the active session sufficiently to recognize a subsequent completion rename. Do not accidentally make an old baseline temporary download eligible.

### Readiness

Recognize at least `.part`, `.download`, and `.crdownload` temporary forms.

For an otherwise eligible file:

1. Observe unchanged size and modification time three times, one second apart.
2. Reset readiness when changes occur.
3. Re-read source metadata before matching.
4. Revalidate file identity, type, parent, and destination immediately before moving.

Use bounded, candidate-specific timers rather than continuously polling Downloads.

Stable size is a heuristic, not proof that every producer has closed a file. Document this limitation.

### FSEvents recovery

Use file events and root-change monitoring.

Handle:

- Dropped or coalesced events.
- Required rescans.
- Stream creation/start failure.
- Watched-root changes.
- Sleep and wake.
- Volume unavailability.

Recovery scans remain top-level only.

During an uninterrupted monitoring session, reconcile new identities against the session’s baseline. If identity or access cannot be established safely, leave the file in place.

When the watched folder disappears or loses access, stop monitoring and show a repair action.

### Pause, rule changes, and quit

- Pause prevents new moves and cancels pending readiness work.
- An atomic move already executing may finish and must be logged.
- Persist paused state.
- Evaluate pending candidates against current rules before moving.
- Do not rescan previously skipped files when rules change.
- Shut down watcher callbacks and background tasks cleanly.

---

## 6. Rules and Source Identity

### Source behavior

Offer Any App and the six sources validated in M0.

- Persist canonical identities, not localized labels.
- Use only mappings justified by M0.
- Missing, malformed, or unrecognized metadata becomes Unknown.
- Unknown never matches a source-specific rule.
- Unknown can match generic file-type and filename rules.
- Never guess a source.
- Preserve quarantine metadata during moves.

Explain in documentation that the displayed source is derived from available quarantine metadata.

### Predicates

A rule supports:

- Source: Any App or a validated source.
- File type: Any, one extension, or one UTType.
- Filename: Optional glob.
- Destination: One authorized folder.

Combine specified predicates with **AND**.

Normalize extension matching and use UTType conformance for families such as images.

### Glob contract

- Match the complete filename, including extension.
- Case-insensitive.
- `*` matches any sequence.
- `?` matches one character.
- Other characters are literal.
- Reject path separators and NUL.
- No regex or shell execution.

### Priority

Among enabled matching rules:

1. Source-specific rules outrank Any App rules.
2. More specified predicates outrank fewer.
3. Visible list order breaks ties.

Count source, file type, and filename as the three possible specified predicates.

Display this policy in the editor. Reordering must not imply that a generic rule can override source specificity.

Apply at most one rule per file.

Unmatched files remain in Downloads. Represent this as a fixed final fallback, not an editable move-to-Downloads rule.

If the selected rule’s destination is inaccessible, report that failure. Do not silently fall through to another rule.

---

## 7. Safe File Moves

### Destination validation

Require a user-selected, authorized destination that:

- Exists and is a directory.
- Is on the same local filesystem volume as the watched folder.
- Is not the watched folder or inside it.
- Is not a network destination.

Use volume identity, not path prefixes, to establish same-volume eligibility.

### Move semantics

Use an exclusive atomic rename primitive, such as the verified Darwin exclusive-rename API.

Requirements:

- Never overwrite.
- Never rely on a separate existence check for collision safety.
- Never fall back to cross-volume copy-and-delete.
- Preserve file contents and metadata.
- Revalidate identity and access before moving.
- Serialize operations and deduplicate file identities.
- Do not follow symbolic links into unintended destinations.

### Conflicts

When a filename exists:

1. Insert `-YYYYMMDD-HHmmss` before the extension.
2. Add a numeric suffix if necessary.
3. Retry using exclusive move semantics.
4. Handle filename-length limits without needlessly losing the extension.

A failed move leaves the source intact unless another application independently changed it.

Provide typed failures for:

- Source missing or changed.
- Destination unavailable.
- Permission denied.
- Unsupported volume.
- Collision retries exhausted.
- Other filesystem errors.

Do not report success before the filesystem operation succeeds.

---

## 8. Persistence, Permissions, and Portable Rules

### Storage

Use versioned JSON in the sandbox’s Application Support directory for:

- Rules and folder references.
- Bookmarks.
- Recent activity.

Use preferences storage for simple UI settings and paused state.

- Write atomically.
- Reject unsupported future versions.
- Preserve corrupt documents for recovery.
- Never silently replace unreadable user configuration with empty defaults.
- Do not commit real user state or bookmarks.

### Security-scoped access

- Create bookmarks only through actual user-selected folders.
- Keep access active for the watcher and operations that require it.
- Balance successful access starts and stops.
- Refresh stale bookmarks when permitted.
- Otherwise require reselection.
- Never treat a stored display path as authorization.

### Export format

Export a versioned JSON document containing:

- Predicates.
- Enabled state.
- Relative list order.
- Destination display labels.

Exclude:

- Bookmarks and permission tokens.
- Activity history.
- Absolute private paths.

### Import

1. Validate the entire document before mutating saved rules.
2. Reject malformed and unsupported versions without partial changes.
3. Show a preview.
4. Append accepted rules with fresh IDs.
5. Require destination selection.
6. Keep imported rules disabled until authorized.

After authorization, preserve the imported enabled/disabled intent.

Provide a synthetic example file and round-trip tests.

---

## 9. User Experience and Accessibility

### Onboarding

1. Explain automatic moving and local storage.
2. Explain why folder access is required.
3. Select Downloads through a native picker.
4. Offer rule creation or import.
5. Explain that unmatched and existing files stay untouched.
6. Require an explicit Start Monitoring action.

No moves during onboarding.

### Menu bar

Provide:

- Running, Paused, Needs Permission, or Error status.
- Pause/Resume.
- Recent activity.
- Open Settings.
- Quit.

Status must not depend on color alone.

### Settings

**Rules**

- Create, edit, enable, disable, delete, and reorder.
- Native destination picker.
- Clear validation.
- Human-readable rule summary.
- Visible explanation of priority.

**Activity**

- Latest 50 routing attempts.
- Timestamp, source, filename, rule, destination, outcome.
- Actionable errors.
- Reveal in Finder when access permits.
- Clear-history control.

**General**

- Watched folder.
- Monitoring state.
- Import/export.
- Privacy and limitations.
- Permission-repair actions.

### Visual requirements

Follow inherited design instructions:

- Native SwiftUI controls and SF Symbols.
- Compact, dark neutral surfaces.
- One functional accent.
- Four-point spacing rhythm.
- No gradients, decorative glow, custom web UI, or bundled fonts.

Support:

- Keyboard-only operation.
- Visible focus.
- VoiceOver labels.
- Reduced motion.
- Useful empty, loading, permission, success, and error states.

Verify rendering under both system appearance settings. The prescribed app design is dark-first; do not claim an implemented light theme unless one exists and is permitted.

---

## 10. Testing and Evidence

Use XCTest for unit, integration, and UI tests. Keep timing deterministic with an injectable clock.

### Unit tests

Cover:

- All predicate combinations.
- Source-first priority, specificity, and tie order.
- Disabled rules and no match.
- Unknown source behavior.
- UTType conformance and extension normalization.
- Globs, Unicode, and invalid patterns.
- Valid, absent, truncated, malformed, and unknown source metadata.
- Collision naming and repeated conflicts.
- Readiness resets.
- Atomic storage, corrupt documents, and unsupported versions.
- Import/export and fresh rule IDs.

### Integration tests

Use disposable folders to verify:

- Actual sandbox access, not only mocked permissions.
- Same-volume success.
- Cross-volume rejection.
- Exclusive collision handling, including a race-created destination.
- File-byte and quarantine preservation.
- Temporary-to-final renames.
- Continued writes resetting readiness.
- Burst arrivals without duplicate or missed eligible moves.
- Existing files and ignored entry types remain untouched.
- Pause/resume boundaries.
- No offline backlog.
- Bookmark restoration after relaunch.
- Missing folders and revoked access.
- Sleep/wake and watcher recovery.

Separate simulated service tests from actual operating-system verification in the report.

### UI tests

Cover:

- Fresh-install onboarding.
- Permission denial and recovery.
- Rule creation, editing, deletion, enablement, and reordering.
- Validation and priority explanation.
- Import preview and destination reauthorization.
- Pause/resume persistence.
- Activity and error presentation.

Use isolated test state. Production builds must not contain a launch-argument shortcut that bypasses folder authorization.

### Manual release checks

- Complete the six-source real-download matrix.
- Run on macOS 15 and a current supported macOS.
- Run the app natively on Apple Silicon.
- Run on Intel before claiming Intel runtime verification.
- Test keyboard access and VoiceOver.
- Inspect narrow settings windows, long filenames, and error text.
- Test downloaded ZIP behavior through normal macOS security prompts.

### Performance gates

- Average process CPU below 5% during a five-minute idle measurement with at least 100 files present.
- No continuous whole-folder polling.
- For a single supported completed download, routing normally completes within five seconds after it satisfies readiness checks.
- A 100-file disposable burst produces no duplicate moves or data loss.
- Universal Release `.app` is below 10,000,000 bytes.

Record hardware, OS, build configuration, sample sizes, and measurements. Do not publish invented performance numbers.

---

## 11. Build and Packaging Scripts

Provide these stable entry points:

| Command | Contract |
|---|---|
| `./scripts/build.sh` | Generate the project and build a Debug app |
| `./scripts/build.sh --release` | Build the universal ad-hoc-signed Release app |
| `./scripts/test.sh` | Run automated unit and integration tests |
| `./scripts/test.sh --ui` | Run UI tests in an interactive macOS session |
| `./scripts/verify-release.sh` | Check bundle, architectures, entitlements, signature, deployment target, size |
| `./scripts/package.sh --version 0.1.0` | Produce the verified release ZIP and checksum |

Scripts must:

- Fail with clear nonzero exit codes.
- Quote paths correctly.
- Avoid credentials and personal hardcoded paths.
- Preserve sandbox entitlements.
- Keep build outputs outside tracked source.
- Report missing Xcode or XcodeGen requirements.
- Never publish or push as a side effect.
- Never disable Gatekeeper or remove quarantine.

Package with Apple’s archive tooling so the app bundle is preserved.

Expected assets:

- `AutoSort-v0.1.0-universal-macos.zip`
- `SHA256SUMS`

The package script must call release verification and refuse to package a failed build.

---

## 12. Documentation and Public Release

### Required repository material

- README: purpose, screenshots, installation, building, permissions, usage, limitations, troubleshooting.
- MIT license.
- Contribution instructions.
- Privacy documentation.
- Architecture overview.
- Verification report.
- Manual test checklist.
- Release notes.
- Appropriate ignores for generated outputs and local state.

Add a privacy manifest if required by actual API usage. Declare only applicable, valid reasons; do not invent privacy declarations.

Do not add a donation link unless the owner provides a real destination.

### Signing and Gatekeeper disclosure

Describe the downloadable app accurately:

> AutoSort is ad-hoc signed, not Developer ID signed or notarized. macOS may block it or require an explicit user override. Building from source is available.

- Never call it notarized, Apple-approved, or identified-developer signed.
- Do not promise that every managed Mac permits installation.
- Document only normal, user-controlled security approval supported by the tested OS.
- Do not recommend disabling Gatekeeper or stripping quarantine.
- Source builds remain available if the downloaded app cannot be approved.

### Publication procedure

After all release gates pass:

1. Obtain authorization for repository creation, commits, push, and release.
2. Confirm ownership and repository availability.
3. Create or use the public `AutoSort` repository.
4. Review tracked files for personal data, bookmarks, credentials, and build artifacts.
5. Push the complete source with MIT licensing.
6. Create the `v0.1.0` release.
7. Attach the ZIP and checksum.
8. Include supported platforms, verification results, known limitations, and signing disclosure.
9. Verify repository visibility and actual downloadable assets.

Until publication is authorized and verified, report **release-ready**, not **publicly released**.

---

## 13. Milestones and Completion Gates

### M0 — Feasibility

- [ ] All six acquisition paths tested with real samples.
- [ ] Source-identification gate passed.
- [ ] Sandbox bookmarks work across relaunch.
- [ ] Monitoring and safe move demonstrated.
- [ ] Evidence recorded.
- [ ] Stop if failed or blocked.

### M1 — Routing core

- [ ] Build and test targets established.
- [ ] Matching, priority, types, globs, and source parsing implemented.
- [ ] Readiness and watcher pipeline implemented.
- [ ] Safe moves and conflicts implemented.
- [ ] Persistence and bookmark access implemented.
- [ ] Disposable end-to-end routing demonstrated.
- [ ] Core automated tests pass.

### M2 — Complete application

- [ ] Onboarding complete.
- [ ] Menu bar and settings complete.
- [ ] Rule management complete.
- [ ] Activity and actionable errors complete.
- [ ] Import/export complete.
- [ ] Pause, resume, and relaunch behavior complete.
- [ ] Fresh user can configure the app without editing files.

### M3 — Hardening

- [ ] Permission and folder failures exercised.
- [ ] Temporary files and bursts tested.
- [ ] Recovery behavior tested.
- [ ] Persistence corruption handled.
- [ ] Keyboard and VoiceOver reviewed.
- [ ] Performance and size measured.
- [ ] No known data-loss, overwrite, or duplicate-move defects.

### M4 — Release

- [ ] Minimum-OS runtime verification complete.
- [ ] Architecture support verified honestly.
- [ ] Universal Release app passes verification.
- [ ] Downloaded ZIP tested.
- [ ] Documentation and license complete.
- [ ] Public source and assets published with authorization.
- [ ] Live repository and release verified.

### Final handoff

Codex’s final response must state:

- What is implemented.
- Which commands and tests passed.
- Which manual checks passed.
- Remaining limitations or blockers.
- Location of the app and ZIP.
- Public repository and release URLs, only if they actually exist.

**Definition of done:** AutoSort safely performs the confirmed workflow, passes its required verification gates, contains no placeholders in essential behavior, and has either a verified public release or an explicitly identified owner-dependent publication blocker.
