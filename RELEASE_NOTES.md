# Release Notes

## v1.0.0 — 2027-01-01

Published: <https://github.com/viperwraith47/AutoSort/releases/tag/v1.0.0>

AutoSort is a menu-bar app that watches one folder you choose and moves newly
arrived files into destination folders according to ordered rules. It runs
entirely on your Mac: no account, no telemetry, no network access.

### Download

| Asset | Use |
|---|---|
| `AutoSort-v1.0.0-universal-macos.dmg` | Open it and drag `AutoSort.app` onto the Applications shortcut |
| `AutoSort-v1.0.0-universal-macos.zip` | Unzip and move `AutoSort.app` to Applications |
| `SHA256SUMS` | Verify with `shasum -a 256 -c SHA256SUMS` |

The app is a universal build for Apple Silicon and Intel with a minimum of
macOS 15. It is ad-hoc signed, not Developer ID signed or notarized.

### What is in this version

- Menu-bar interface with Running, Paused, Needs permission, Not set up, and
  Error states. Status is always shown as text and a symbol, never colour alone.
- First-run onboarding that explains what is watched, why folder access is
  needed, and that existing and unmatched files are left alone. Nothing moves
  until you press Start Monitoring.
- Rules matching a source application, a file type (extension or UTType family),
  a filename glob, or any combination, with a visible explanation of priority.
- Rule management: create, edit, enable, disable, reorder, delete.
- Portable rule export and a validated import with a preview, fresh rule
  identifiers, and mandatory destination re-authorization.
- Recent activity for the last 50 routing attempts, with actionable error text
  and Reveal in Finder when permission still allows it.
- Safe moves: exclusive atomic rename on one local volume, timestamped and
  numbered collision names, no overwrite, no cross-volume fallback, no
  copy-and-delete.
- FSEvents-based watching with top-level reconciliation, session identity
  de-duplication, temporary-download handling, pause/resume, and permission
  repair.
- Versioned JSON storage that never silently replaces an unreadable document.
- A Credits tab naming the author, the source repository, and Codex as the
  collaborating coding agent.

### Verification status

What was actually checked, and what was not:

- 87 unit tests and 31 integration tests pass on macOS 27.4 (Apple Silicon).
- `verify-release.sh` passes: universal `arm64`/`x86_64` binary, ad-hoc
  signature, the expected sandbox entitlements and nothing else, the app icon,
  and a bundle under 10 MB.
- The last completed UI test run passed 7 tests before the Credits tab was
  added. Its updated assertions have not been executed because the test machine
  was locked; see `docs/VERIFICATION.md`.
- Not yet run on macOS 15 or on Intel hardware. The deployment target is 15.0,
  but deployment-target compilation is not runtime verification.
- **The M0 real-source matrix has not been executed.** Files from Safari,
  Chrome, Firefox, Mail, Messages, and AirDrop have not each been sampled and
  verified. Source-specific rules therefore depend on a quarantine-metadata
  heuristic that is not yet confirmed end to end; treat them as experimental
  and confirm the result in Activity after the first few moves.

### Signing disclosure

> AutoSort is ad-hoc signed, not Developer ID signed or notarized. macOS may
> block it or require an explicit user override. Building from source is
> available.

If macOS refuses to open the app, approve it in System Settings under Privacy &
Security. Do not disable Gatekeeper and do not strip quarantine attributes.

### Known limitations

- Only the direct contents of one watched folder are watched. Subfolders,
  packages, aliases, hidden files, and files that already exist are ignored.
- Moves are only within one local filesystem volume. With AutoSort sandboxed,
  destinations are effectively limited to the same volume as the watched folder.
- There is no undo. AutoSort moves files; it does not copy them.
- Readiness is inferred from size and modification time settling over three
  one-second observations. That is a heuristic, not proof that the writing
  process closed the file.
- Activity history is capped at 50 entries. Files that match no rule are
  recorded as left in place.
- The `com.apple.quarantine` attribute records a quarantining agent, which is
  not always the application that produced the file.

### Not yet done

- The M0 six-source real-download matrix described above.
- Runtime verification on macOS 15 and on Intel hardware.
- A UI test run covering the Credits tab.
