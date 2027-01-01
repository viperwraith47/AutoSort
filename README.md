# AutoSort

A sandboxed macOS menu-bar app that watches one folder and moves newly arrived
files into folders you choose, using rules you define. Everything happens on
your Mac.

Source: <https://github.com/viperwraith47/AutoSort>

Website: <https://viperwraith47.github.io/AutoSort/>

The source and a v1.0.0 release are published. It builds locally, passes its
automated tests, and packages into a universal ad-hoc-signed app; see
[docs/VERIFICATION.md](docs/VERIFICATION.md) for exactly what has been checked.

## What it does

- Watches the **direct contents** of one folder you pick.
- Waits for a newly arrived file to settle, works out what it is, and moves it
  into the destination of the single best matching rule.
- Leaves everything else exactly where it is.
- Records what it did in a short activity list so a move can be explained after
  the fact.

## What it refuses to do

- It never sorts files that already exist in the watched folder.
- It never recurses into subfolders, and never moves folders, packages, aliases,
  symbolic links, or hidden files.
- It never overwrites a file, and never copies and deletes across volumes.
- It never creates folders, runs scripts, evaluates regular expressions, or
  reads file contents.
- It never guesses a source application.
- It never opens a network connection. There is no network entitlement.

## Installation

Download the release from
<https://github.com/viperwraith47/AutoSort/releases/latest>, verify the
asset against `SHA256SUMS`, and either unzip the ZIP or open the DMG and drag
`AutoSort.app` onto the `Applications` shortcut.

The `.dmg` is the easier option to share. It is built by
`./scripts/build.sh --release` alongside the ZIP.

> AutoSort is ad-hoc signed, not Developer ID signed or notarized. macOS may
> block it or require an explicit user override. Building from source is
> available.

If macOS refuses to open the app, you can approve it yourself in System
Settings under Privacy & Security. Do not disable Gatekeeper and do not strip
quarantine attributes. If the downloaded app cannot be approved on your Mac,
build it from source instead.

## Building from source

Requirements: macOS 15 or later, Xcode with Swift 6, and XcodeGen.

```sh
git clone https://github.com/viperwraith47/AutoSort.git
cd AutoSort
brew install xcodegen
xcodegen generate
./scripts/build.sh              # Debug
./scripts/build.sh --release    # universal, ad-hoc signed app + shareable DMG
./scripts/build.sh --dmg        # same as --release
./scripts/verify-release.sh
./scripts/package.sh --version 1.0.0
./scripts/make-icon.swift       # only when changing the app icon
```

Outputs:

| Command | Result |
|---|---|
| `./scripts/build.sh` | `.build/products/debug/AutoSort.app` |
| `./scripts/build.sh --release` | `.build/products/release/AutoSort.app` and `.build/dist/AutoSort-v1.0.0-universal-macos.dmg` |
| `./scripts/build.sh --dmg` | same as `--release` — compiles the app into a shareable DMG |
| `./scripts/test.sh` | unit and integration XCTest suites |
| `./scripts/test.sh --ui` | additionally runs the UI suite (needs a GUI session) |
| `./scripts/verify-release.sh` | architecture, signature, entitlement, size checks |
| `./scripts/package.sh --version 1.0.0` | `.build/dist/AutoSort-v1.0.0-universal-macos.zip` + `SHA256SUMS` |
| `./scripts/make-icon.swift` | regenerates the app icon assets and `AutoSort.icns` |

The Release build is verified before the disk image is created, and the
packaging script verifies it again before writing the ZIP. Both refuse to ship a
build that fails verification. `.build/dist/SHA256SUMS` covers every artifact in
that folder. No script publishes, uploads, or pushes anything.

The disk image is compressed, ad-hoc signed to match the app, and contains
`AutoSort.app` plus an `Applications` shortcut for drag-to-install. Both the
volume and the `.dmg` file carry the AutoSort icon. It is written with
`hdiutil`; creating it needs no GUI session.

## Permissions

AutoSort is sandboxed. Its entitlements are exactly:

- App Sandbox
- User-selected files, read/write
- App-scoped bookmarks

That means macOS only lets AutoSort touch folders you select yourself in a
system panel. AutoSort stores a security-scoped bookmark for each folder you
pick and keeps access only as long as it needs it. It does not request
Accessibility, Full Disk Access, or any network entitlement, and it does not
use your stored paths as authorization.

## Using it

1. **First run.** The setup window explains what AutoSort does. Choose the folder
   to watch, then press **Start Monitoring**. Nothing is moved before that.
2. **Create rules.** A rule can match a source application, a file type, a
   filename pattern, or any combination. Conditions are ANDed.
3. **Let it run.** The menu bar shows the current state. Pause and resume from
   the menu bar; the paused state survives relaunch.

### Rule priority

Among enabled rules that match a file:

1. Rules naming a specific source outrank **Any App** rules.
2. More specified predicates outrank fewer — source, file type, and filename
   each count.
3. Earlier position in the list breaks ties.

Reordering never lets a generic rule override a source-specific one. At most one
rule applies to a file, and if the chosen rule's destination is unavailable the
move is reported as a failure rather than quietly falling through to another
rule.

### Filename patterns

Patterns match the whole filename including the extension, ignoring case. `*`
matches any sequence, `?` matches exactly one character, and every other
character is literal. Patterns containing `/` or a null character are rejected.
There is no regex and no shell execution.

### Collisions

If the destination already contains a file with that name, AutoSort inserts
`-YYYYMMDD-HHmmss` before the extension and, if that also exists, adds a numeric
suffix. Collision safety does not depend on a prior existence check: the move
uses an exclusive atomic rename, so another process creating the same name
cannot be overwritten.

## Limitations

- **Readiness is a heuristic.** AutoSort waits until a file's size and
  modification time have been observed unchanged three times, one second apart.
  A process that pauses for longer than that before writing again can still be
  moved while incomplete. Stable size is not proof that the producer closed the
  file.
- **One folder, top level only.** Files that arrive while AutoSort is not
  running, or while paused, are not backfilled; resuming establishes a fresh
  baseline.
- **One local volume.** Cross-volume, removable-volume, and network destinations
  are rejected.
- **No undo.** AutoSort moves files; it does not keep a copy.
- **No source when metadata is absent.** Source comes from the
  `com.apple.quarantine` attribute. If it is missing, malformed, or names an
  unrecognised agent, the source is Unknown and only Any App rules can match.
- **Source is a quarantining agent, not necessarily the creating app.**
  Quarantine metadata records who quarantined a file. The mapping from agent
  name to displayed source is provisional until confirmed by real samples; see
  [docs/M0-SPIKE-PROCEDURE.md](docs/M0-SPIKE-PROCEDURE.md).
- **Not verified everywhere.** Automated checks ran on macOS 27.4 (arm64).
  macOS 15 runtime, Intel runtime, VoiceOver, and the performance gates have not
  been exercised yet.

## Privacy

Local only, no accounts, no telemetry, no network. See [PRIVACY.md](PRIVACY.md).

## Troubleshooting

| Symptom | What to try |
|---|---|
| Status says **Needs permission** | In Settings → General press **Repair Access…** and choose the folder again. |
| Status says **Error** | The message names the failed step. If the watched folder moved or was deleted, choose it again. |
| A file was not moved | Check Activity for a "Left in place" row: no enabled rule matched, or the source was Unknown. |
| A rule never matches | Open the rule; an invalid filename pattern is flagged and never matches. |
| Imported rules stay disabled | Each destination has to be authorized again; re-run the import and choose every folder. |
| A settings file is unreadable | AutoSort leaves the file in place, writes a `.corrupt-<timestamp>` copy beside it, and refuses to overwrite your configuration. |

## App icon

![AutoSort app icon](docs/images/app-icon.png)

The icon is drawn from code by `./scripts/make-icon.swift`, which writes the
asset catalog plus the `.icns` used for the disk-image volume. The Release build
bundles it from `Assets.xcassets`, and `./scripts/verify-release.sh` fails if the
icon is missing or lacks its 1024 px rendition.

## Screenshots

The first-run setup window, captured from the Release build:

![AutoSort setup window](docs/images/setup-window.png)

Screenshots of the menu bar popover and the Settings tabs are still pending.

## Documents

- [PLAN.md](PLAN.md) — implementation contract and milestones
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — how it is put together
- [docs/examples/AutoSort-Rules.example.json](docs/examples/AutoSort-Rules.example.json) — a sample rules file to try Import with
- [docs/VERIFICATION.md](docs/VERIFICATION.md) — what has and has not been verified
- [docs/MANUAL-TEST-CHECKLIST.md](docs/MANUAL-TEST-CHECKLIST.md) — release checks
- [docs/M0-SPIKE-PROCEDURE.md](docs/M0-SPIKE-PROCEDURE.md) — the blocking source-identification gate
- [PRIVACY.md](PRIVACY.md) · [CONTRIBUTING.md](CONTRIBUTING.md) · [CONTRIBUTORS.md](CONTRIBUTORS.md) · [RELEASE_NOTES.md](RELEASE_NOTES.md)

## Contributors

AutoSort is designed and directed by
[Tanush Kulkarni](https://github.com/viperwraith47). The implementation was
written in collaboration with [Codex](https://openai.com/codex), OpenAI's coding
agent, which is credited as an implementation contributor. See
[CONTRIBUTORS.md](CONTRIBUTORS.md) for the exact split of responsibilities.

## License

[MIT](LICENSE).
