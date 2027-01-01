# AutoSortTests/ — unit tests

Fast XCTest coverage of the pure logic in `AutoSort/Core` and the small helpers in `Services`.
No real sleeps: time is driven by a manual clock.

| File | Covers |
|---|---|
| `RuleMatchingTests.swift` | Predicates, priority, tie-breaking |
| `GlobTests.swift` | Filename pattern matching |
| `MoveNamingTests.swift` | Collision names and timestamps |
| `FileTypeTests.swift` | File-type classification |
| `QuarantineParsingTests.swift` | Parsing quarantine metadata |
| `SourceIdentityTests.swift` | Source-app identity rules |
| `ReadinessTrackerTests.swift` | When a download counts as settled |
| `ImportExportTests.swift` | Rule document round-trip |
| `PersistenceTests.swift` | Versioned JSON store |
| `TestSupport.swift` | Shared fixtures — read this first when adding a test |

Skip `.build/` and generated results. Behavior naming: `testVerbOutcome()`.
Evidence goes to `docs/VERIFICATION.md`, not here.
