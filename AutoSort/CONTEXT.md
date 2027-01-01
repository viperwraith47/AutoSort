# AutoSort/ — the app source

One app target plus the `AutoSortCore` static library. Files are grouped by responsibility.

| Folder | What is in here | Read for |
|---|---|---|
| `Core/` | Rules, matching, priority, globs, models, readiness, the routing coordinator, activity records | Any change to *what gets moved where* |
| `Services/` | Folder watching (FSEvents), quarantine metadata, file inspection, the exclusive mover, naming, volume checks, bookmark access | Any change to *how a file is touched* |
| `Persistence/` | Versioned JSON store, bookmark store, activity log, preferences | Saved state and migrations |
| `App/` | Entry point, dependency wiring, lifecycle, `AppModel`, folder picker, onboarding presenter | Startup, state ownership |
| `UI/` | Onboarding, menu-bar popover, settings, rule editor, activity list, import preview, credits, design tokens | Any visible screen |
| `Resources/` | `AutoSort.entitlements`, `Info.plist`, `PrivacyInfo.xcprivacy`, `AppIcon.icns`, `Assets.xcassets/` | Signing, sandbox, menu-bar-only presentation |

## Which files to read for each job

- **Rule priority or matching** — `Core/RuleMatcher.swift`, `Core/RuleBook.swift`, `Core/RoutingDecision.swift`.
- **The move pipeline** — `Core/RoutingCoordinator.swift`, then `Services/ExclusiveFileMover.swift`, `Services/MoveNaming.swift`, `Services/DestinationValidator.swift`.
- **Watching for new files** — `Services/FolderWatcher.swift`, `Core/ReadinessTracker.swift`.
- **Source-app detection** — `Services/QuarantineOriginReader.swift`, `Core/SourceIdentity.swift`.
- **A screen** — start at `UI/<Screen>View.swift`; shared pieces are in `UI/Components.swift` and `UI/DesignTokens.swift`.
- **Import/export of rules** — `Core/RuleBook.swift`, `UI/ImportPreviewView.swift`.
- **Sandbox and entitlements** — `Resources/AutoSort.entitlements`; the contract is in `docs/ARCHITECTURE.md` and `PLAN.md`.

## Skip

- `Resources/Assets.xcassets/**` and `AppIcon.icns` — generated binary assets, not hand-edited.
- Generated build products live in `.build/`, not here.
