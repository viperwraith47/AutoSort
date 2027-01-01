# AutoSort app source

Swift application modules for the macOS menu-bar app.

## Open for

| Job | Read first |
|---|---|
| App lifecycle and dependency wiring | `App/AppModel.swift` |
| Routing rules and matching | `Core/RuleMatcher.swift`, `Core/RoutingCoordinator.swift` |
| Folder watching and safe moves | `Services/` and `docs/ARCHITECTURE.md` |
| Persistence and bookmarks | `Persistence/` |
| Screens and controls | `UI/DesignTokens.swift`, then the relevant view |
| Entitlements and resources | `Resources/AutoSort.entitlements` |

## Skip

Skip generated `AutoSort.xcodeproj` files when changing project configuration; edit
`project.yml` and run `xcodegen generate`. Skip unrelated modules when investigating a
single feature. Use tests and `docs/VERIFICATION.md` for behavior evidence rather than
assuming the source alone proves a check passed.
