# Release Notes

## v0.1.0 — unreleased

**Status: source published, no release artifact published yet.**

Source: <https://github.com/viperwraith47/AutoSort>

AutoSort is a menu-bar app that watches one folder you choose and moves newly
arrived files into destination folders according to ordered rules.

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
  not always the application that produced the file. Source identification is
  only claimed for acquisition paths that have been confirmed by real samples.

### Signing disclosure

> AutoSort is ad-hoc signed, not Developer ID signed or notarized. macOS may
> block it or require an explicit user override. Building from source is
> available.

The downloadable app is a universal build for Apple Silicon and Intel Macs with
a minimum of macOS 15. It has not been verified running on macOS 15 or on Intel
hardware; see `docs/VERIFICATION.md` for what has actually been checked.

Two artifacts are produced locally: a `.dmg` for sharing (open it and drag
`AutoSort.app` onto the Applications shortcut) and a `.zip`. Both are ad-hoc
signed and covered by `.build/dist/SHA256SUMS`. Neither has been published.

### Not yet done

- The M0 six-source real-download matrix has not been executed. It is the
  blocking gate and requires real samples from Safari, Chrome, Firefox, Mail,
  Messages, and AirDrop.
- Public repository creation, push, and release publication have not been
  performed and require owner authorization.
