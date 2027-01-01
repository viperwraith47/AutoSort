# AutoSortIntegrationTests/ — integration tests

Exercise the app's real filesystem and sandbox paths against disposable folders.
Never point these at a personal Downloads folder.

| File | Covers |
|---|---|
| `RoutingCoordinatorTests.swift` | End-to-end routing of a new file |
| `ExclusiveFileMoverTests.swift` | Atomic move, collision handling, refusals |
| `DestinationValidatorTests.swift` | Which destinations are refused |
| `FSEventsWatcherTests.swift` | Watching and event delivery |
| `BookmarkRoundTripTests.swift` | Security-scoped bookmark round trip |
| `IntegrationSupport.swift` | Temp-folder helpers — read first |

Evidence from a run is recorded in `docs/VERIFICATION.md` with the date and OS.
