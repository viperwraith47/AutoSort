# M0 — Source Detection and Sandbox Feasibility

**Status: OPEN. This gate is blocking and has not been executed.**

`PLAN.md` §3 makes M0 the blocking feasibility gate. It requires 18 real
samples — three from each of six acquisition paths — and it cannot be completed
without those real downloads. No row below may be filled in from a simulation,
a synthetic attribute, or an assumption.

## What must be established

| Question | How it is answered |
|---|---|
| Can every acquisition path be distinguished inside the sandboxed app? | 18 real samples, three per path, inspected from the watched folder |
| Does the quarantine attribute name the acquiring app reliably? | Recorded agent name for each sample |
| Are bookmarks durable across relaunch? | Quit and relaunch the ad-hoc-signed app and confirm the folder still resolves |
| Does FSEvents work for a selected folder? | A new file in the watched folder produces a routing attempt |
| Do same-volume moves preserve bytes and quarantine? | Move a sample and compare contents and `com.apple.quarantine` |
| Are unsupported volumes rejected? | Try a destination on another volume and confirm a typed refusal |
| Do both architectures compile for macOS 15? | `lipo -archs` on the Release build |

## Before you start

1. Build the app from this checkout and launch it once:

   ```sh
   ./scripts/build.sh --release
   open .build/products/release/AutoSort.app
   ```

2. Create three disposable folders you control, not your real Downloads folder:
   a watched folder, a destination folder, and a folder to move samples into
   afterwards. Any local folder on the same volume works.
3. Record the macOS version and each application's version:

   ```sh
   sw_vers
   defaults read /Applications/Safari.app/Contents/Info.plist CFBundleShortVersionString
   defaults read "/Applications/Google Chrome.app/Contents/Info.plist" CFBundleShortVersionString
   defaults read /Applications/Firefox.app/Contents/Info.plist CFBundleShortVersionString
   defaults read /System/Applications/Mail.app/Contents/Info.plist CFBundleShortVersionString
   defaults read /System/Applications/Messages.app/Contents/Info.plist CFBundleShortVersionString
   ```

## Collecting the samples

For each path, acquire **three distinct files** (three different extensions is
useful) and let each land in the watched folder — the folder AutoSort is
watching, after monitoring is running.

| Path | How to produce a sample |
|---|---|
| Safari | Download a file through Safari so it lands in the watched folder |
| Chrome | Download a file through Chrome |
| Firefox | Download a file through Firefox |
| Mail | Save an attachment from Mail into the watched folder |
| Messages | Save an attachment from Messages into the watched folder |
| AirDrop | AirDrop a file to this Mac and save it into the watched folder |

Do not edit, re-tag, or strip attributes on the samples. Do not use `xattr -d`.
If a path is unavailable on this machine, record it as **BLOCKED** and say what
was missing rather than substituting another source.

## Inspecting a sample

Run the read-only helper against the watched folder:

```sh
./scripts/inspect-quarantine.sh <path-to-watched-folder>
```

It prints one row per regular file with these columns:

| Column | Meaning |
|---|---|
| `FILE` | Filename |
| `TYPE` | `file`, or skipped for non-regular entries |
| `QUARANTINED` | `yes` or `no` |
| `FLAGS` | Hex flag field from the attribute |
| `TIMESTAMP(UTC)` | Decoded timestamp |
| `AGENT` | Free-text agent name, or `(empty)` |
| `EVENT-ID` | UUID field, or `(empty)` |

Notes on what the attribute does and does not contain:

- The payload is `flags;hexTimestamp;agentName;eventIdentifier`.
- **There is no bundle-identifier field in `com.apple.quarantine`.** If a
  bundle identifier is needed, record it as "not present in quarantine
  metadata".
- `AGENT` is the process that quarantined the file. That is not necessarily the
  application that produced its contents, which is exactly the reliability
  question M0 exists to answer.
- The helper reads only the extended attribute. It does not read private
  quarantine databases, does not consult filenames or timing, and does not
  modify anything.

## Deciding the verdict

| Verdict | Meaning | Action |
|---|---|---|
| **PASS** | Every one of the 18 samples is correctly identified inside the sandboxed app | Continue to M1 |
| **FAIL** | Any path cannot be reliably distinguished | Stop. Report the evidence. Do not drop the failing source and continue with a smaller product |
| **BLOCKED** | A required app, transfer, permission, or device is unavailable | Ask the owner for the missing test step |

The mapping the app currently ships (`SourceMapping.provisional` in
`AutoSort/Services/QuarantineOriginReader.swift`) is a hypothesis. If the
recorded agent names differ from it, that table is what changes.

## Results — to be filled by the owner

macOS version: `____________`  ·  Hardware: `____________`

| # | Path | App version | File | Quarantined | Flags | Agent name | Distinguished? | Notes |
|---|---|---|---|---|---|---|---|---|
| 1 | Safari | | | | | | | |
| 2 | Safari | | | | | | | |
| 3 | Safari | | | | | | | |
| 4 | Chrome | | | | | | | |
| 5 | Chrome | | | | | | | |
| 6 | Chrome | | | | | | | |
| 7 | Firefox | | | | | | | |
| 8 | Firefox | | | | | | | |
| 9 | Firefox | | | | | | | |
| 10 | Mail | | | | | | | |
| 11 | Mail | | | | | | | |
| 12 | Mail | | | | | | | |
| 13 | Messages | | | | | | | |
| 14 | Messages | | | | | | | |
| 15 | Messages | | | | | | | |
| 16 | AirDrop | | | | | | | |
| 17 | AirDrop | | | | | | | |
| 18 | AirDrop | | | | | | | |

Verdict: `________`  ·  Date: `________`  ·  Recorded in `docs/VERIFICATION.md` (yes/no)

## Remaining M0 checks

After the matrix, record each of these in `docs/VERIFICATION.md`:

- Bookmarks resolve after quitting and relaunching the ad-hoc-signed app.
- FSEvents delivers for the selected folder.
- A same-volume move preserves file bytes and the quarantine attribute.
- A destination inside the watched folder, on another volume, or the watched
  folder itself is rejected with a typed failure.
- No permission beyond selected-folder access is requested.
- Both architectures compile for the macOS 15 deployment target.
