# scripts/ — build, test, package, verify

All scripts are bash, fail loudly, and never publish or upload. Shared paths live in
`lib/common.sh` — read it first.

| Script | Use |
|---|---|
| `build.sh` | `./scripts/build.sh` = Debug; `--release` or `--dmg` = universal ad-hoc-signed Release + DMG |
| `test.sh` | Unit + integration; `--ui` adds the UI target (needs an interactive session) |
| `verify-release.sh` | Checks the Release bundle: architectures, ad-hoc signature, entitlements, icon, deployment target, size budget |
| `package.sh` | `--version x.y.z` → ZIP + `SHA256SUMS` in `.build/dist`, after `verify-release.sh` passes |
| `inspect-quarantine.sh` | Read-only: prints the quarantine metadata AutoSort would read for a folder |
| `make-icon.swift` | Regenerates the app icon PNGs and `AppIcon.icns` from code |
| `set-file-icon.swift` | Applies a custom Finder icon to a file or folder |
| `support/quarantine-inspector.swift` | Helper used by `inspect-quarantine.sh` |

Skip `.build/` output. `project.yml` (repo root) is the XcodeGen spec — regenerate with
`xcodegen generate` after editing it.
