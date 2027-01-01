# Privacy

AutoSort is local-only software. It has no accounts, no telemetry, no analytics,
no automatic updates, and no cloud component. The app is sandboxed and has no
network entitlement, so it cannot open an outbound connection even if a future
change tried to.

## What AutoSort reads

- The direct contents of the one folder you choose as the watched folder.
- The `com.apple.quarantine` extended attribute of a new file, to work out its
  source application. If that attribute is missing, malformed, or names an agent
  AutoSort does not recognise, the source is shown as **Unknown**. AutoSort never
  guesses the source from filenames, timing, the foreground application, or
  private quarantine databases.
- File metadata needed to identify and move a file: name, type, size,
  modification time, and the device/inode pair that identifies the file.

AutoSort does not read file contents, index your disk, or scan folders you did
not select.

## What AutoSort stores

Everything is written inside the app's own sandbox container, under
`Library/Application Support/AutoSort/`:

| File | Contents |
|---|---|
| `rules.json` | Rules (source, file type, filename pattern), enabled state, list order, and destination display labels. |
| `bookmarks.json` | Security-scoped bookmarks for the folders you authorized. These are permission tokens, stored separately from the rules so exporting rules can never leak them. |
| `activity.json` | The latest 50 routing attempts. |

Two simple flags live in the app's preferences: whether you have completed
onboarding, and whether monitoring is paused.

## What the activity log records

For each routing attempt AutoSort records: timestamp, filename, source, the
matching rule's summary, the destination's display label, the resulting filename,
and the outcome.

It deliberately does **not** record absolute paths, file contents, or any
identifier of a person. "Reveal in Finder" works by resolving the destination
bookmark at the moment you ask for it, and only while that permission is still
valid.

## What leaves your Mac

Nothing. AutoSort has no networking code and no network entitlement. Exporting a
rules file writes a local JSON file to a location you choose in a save panel.

## Revoking access

Deleting AutoSort removes its container and with it every rule, bookmark, and
activity entry. You can also re-select a folder in Settings, which replaces the
stored bookmark for that folder.

## Source identification caveat

The source shown in the interface is derived from quarantine metadata, which
records the process that quarantined a file. That process is not necessarily the
application that downloaded it. The source-identification matrix in
`docs/VERIFICATION.md` records which acquisition paths have been confirmed and
which have not.
