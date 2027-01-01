# Integration tests

Tests for filesystem moves, folder authorization boundaries, readiness, watcher events,
collisions, pause/resume, and end-to-end routing.

## Open for

| Job | Read first |
|---|---|
| Shared fixtures | `IntegrationSupport.swift` |
| Move and collision behavior | files named for moves, collisions, or destinations |
| Watcher behavior | files named for FSEvents, readiness, reconciliation, or watcher |
| Bookmark and sandbox-adjacent behavior | files named for bookmarks or authorization |
| Pause and resume | files named for pause or resume |

## Skip

Skip unit-test-only implementation details when investigating integration behavior. These
run in test processes, so do not assume they prove behavior inside the sandboxed app.
