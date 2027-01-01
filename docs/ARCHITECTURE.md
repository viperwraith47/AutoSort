# Architecture

AutoSort is deliberately small: a testable library (`AutoSortCore`) plus a thin
SwiftUI menu-bar app (`AutoSort`).

| Area | Responsibility |
|---|---|
| `AutoSort/Core` | Rules, matching, priority, globs, models, readiness, the routing coordinator |
| `AutoSort/Services` | Watching, quarantine metadata, file inspection, safe moves, volume checks, bookmark access |
| `AutoSort/Persistence` | Versioned JSON documents, preferences |
| `AutoSort/App` | Entry point, dependency wiring, lifecycle, the observable app model |
| `AutoSort/UI` | Onboarding, menu bar popover, settings, rule editor, activity, import preview |

## Module boundary

`AutoSortCore` is a static library so it can be linked into the app and into the
unit and integration test bundles without embedding a framework. Everything the
UI needs is public; nothing in Core imports SwiftUI or AppKit except where a
platform API genuinely requires it (the watcher uses CoreServices).

## Concurrency model

- **`AppModel`** is `@MainActor` and `@Observable`. It owns the UI state, the
  rule list, and the wiring. It is also the `RoutingEnvironment` the coordinator
  asks about.
- **`RoutingCoordinator`** is an actor. It serialises readiness tracking, rule
  evaluation, and moves, so two candidates can never race for the same file or
  the same destination name.
- Readiness is awaited, not polled: each candidate task sleeps on an injected
  `RoutingClock` between observations, so the app does not spin.
- Blocking filesystem work in a candidate runs inside the coordinator, off the
  main actor. Rule documents are written from a detached task.
- UI-visible state only crosses back to `AppModel` through `await` hops.

`RoutingClock` is a protocol. Production uses `SystemRoutingClock`; tests use
`ManualRoutingClock`, a lock-guarded clock whose pending sleeps the test
releases by hand. Nothing in the test suite sleeps for real.

## Routing pipeline

```
FSEvents watcher ──▶ RoutingCoordinator.handle(change)
                          │
                          ├─ list top-level entries (never recursive)
                          ├─ diff against the session identity baseline
                          ├─ enqueue candidates (deduplicated by identity)
                          └─ per candidate:
                                observe size + mtime, 1s apart
                                ready after 3 unchanged observations
                                re-read quarantine metadata
                                evaluate rules (pure, synchronous)
                                move under destination security scope
                                append an ActivityEntry
```

### Identity, not paths

`FileIdentity` is device + inode. That is what distinguishes "the same file,
renamed" from "a different file that happens to have the same name".

- Everything present when monitoring starts is recorded in the session baseline.
  Those identities are never routed, even if the file is modified or renamed
  afterwards.
- A temporary download that appears *during* the session is remembered as a
  temporary identity and not queued. When the same identity later carries a
  final name, the completion rename makes it eligible.
- A temporary download that already existed at baseline is deliberately not
  remembered that way, so an old partial download cannot become eligible.

Because the reconcile step lists the folder and compares identities, coalesced,
duplicated, and replayed events are harmless.

### Readiness

`ReadinessTracker` counts consecutive observations with unchanged size *and*
modification time; it resets to one on any change. Three unchanged observations
one second apart mark the file ready. Each candidate has a bounded number of
samples, so a file that never stops changing is eventually abandoned rather than
watched forever.

This is a heuristic. A producer that pauses longer than the sampling window can
still be moved mid-write. That limitation is documented in the README.

## Rules

`Rule` holds an enabled flag, a `SourcePredicate` (Any App or one specific
source), a `FileTypePredicate` (any, one extension, or one UTType identifier), an
optional filename glob, and a `FolderReference` destination.

`RuleMatcher` is pure and synchronous:

1. Source-specific rules outrank Any App rules.
2. More specified predicates outrank fewer (source, type, filename).
3. Earlier list position breaks ties.

`RoutingDecision` is either `.move(ruleID:ruleSummary:destination:)` or
`.leaveInPlace(reason:)`. There is no editable fallback rule; unmatched files
simply stay put.

Globs are matched by a small two-pointer wildcard matcher over `Character`
arrays. It is deliberately not a regex engine: `*`, `?`, literal everything
else, whole filename including extension, case-insensitive, `/` and NUL
rejected.

`FileTypePredicate.uniformType` resolves conformance through `UTType`, so
`public.image` matches `.png` and `.jpeg` but not `.pdf`.

## Source identity

`QuarantineOriginReader` reads `com.apple.quarantine` with `getxattr` and parses
the documented payload `flags;hexTimestamp;agentName;eventIdentifier`.

`SourceMapping` maps agent names to `SupportedSource` values. Anything
unmapped, empty, missing, or malformed resolves to `.unknown`, which never
matches a source-specific rule.

The table in `SourceMapping.provisional` is a hypothesis. It is data, not logic,
so a failing row in the M0 matrix is a one-line correction. No source is
identified from filenames, timing, the foreground app, or private databases.

## Safe moves

`DestinationValidator` rejects a destination that is missing, not a directory,
the watched folder itself, inside the watched folder, on another volume, or on a
non-local volume. It resolves symlinks before comparing, so a link pointing back
into the watched folder is rejected. Volume identity comes from `statfs` (the
`fsid` pair plus the `MNT_LOCAL` flag), never from path prefixes.

`ExclusiveFileMover` re-checks the source identity immediately before moving and
then calls:

```
renamex_np(source, destination, RENAME_EXCL)
```

That single call is the collision-safety mechanism: the kernel fails with
`EEXIST` instead of overwriting, so there is no check-then-act window. On a
collision it tries `name-YYYYMMDD-HHmmss.ext`, then `name-YYYYMMDD-HHmmss-N.ext`,
up to a bounded number of attempts, never truncating the extension to fit the
255-byte component limit. `EXDEV` becomes `.unsupportedVolume`; there is no
copy-and-delete fallback.

Every failure leaves the source where it was, and nothing is reported as moved
until the rename returns success.

## Watching and recovery

`FSEventFolderWatcher` wraps FSEvents with file-level events on a utility queue
and reports a coarse `FolderChange`. That coarseness is intentional: FSEvents
coalesces and can drop events, so the coordinator reconciles by listing the
folder instead of trusting a payload.

`RootChanged`, `MustScanSubDirs`, `UserDropped`, `KernelDropped`, and
`EventIdsWrapped` all set `requiresRescan`. A root that no longer exists marks
the root unavailable, stops the candidate tasks, and surfaces a repair action.
Wake-from-sleep is handled by an explicit rescan request from the app layer.

There is no folder polling. The only filesystem reads are event-driven
reconciles plus the per-candidate readiness observations.

## Permissions

`SecurityScopedFolderAccess` creates and resolves app-scoped security bookmarks.
`FolderAccessManager` is an actor that owns the bookmark lifecycle:

- `register(url:for:)` is only ever called with a URL that came straight from an
  `NSOpenPanel` or `NSSavePanel` result.
- `withAccess(for:_:)` starts access, runs the body, and always balances the
  stop, even on throw.
- `beginAccess(for:)` / `endAccess(for:)` hold a scope open for the whole
  monitoring session.
- Stale bookmarks are refreshed when permitted; otherwise the UI asks the user to
  re-select the folder.

A stored display label is never treated as authorization. Bookmarks live in
`bookmarks.json`, keyed by `FolderReference.id`, and are excluded from export.

## Persistence

`VersionedJSONStore<Document>` handles one versioned JSON document:

- `load()` returns `nil` when the file is absent.
- A missing or malformed schema version, or a decode failure, throws
  `.corruptDocument`, leaves the original in place, and writes a
  `.corrupt-<timestamp>` copy beside it.
- A newer schema version throws `.unsupportedSchemaVersion` and does not touch
  the file.
- `save()` encodes and writes atomically (temporary file plus replacement).

AutoSort never silently replaces an unreadable configuration with empty
defaults.

## Import and export

`ExportedRuleBook` is the portable format: predicates, enabled state, list order,
and destination display labels. It contains no bookmarks, no activity, and no
absolute paths.

`RuleImportPlanner.plan` validates the whole document before anything is mutated:
format identifier, schema version, non-empty rule list, each rule's glob, and
each destination label. Any failure rejects the file with nothing applied.

Accepted rules get fresh identifiers and stay disabled until the user authorizes
each destination folder in a picker. After authorization the imported
enabled/disabled intent is preserved. Rules whose destination is skipped are not
imported.
