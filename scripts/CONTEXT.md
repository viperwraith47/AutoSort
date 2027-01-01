# Scripts

Build, test, release verification, packaging, icon generation, and shared shell helpers.

## Open for

| Job | Read first |
|---|---|
| Shell conventions and shared checks | `lib/common.sh` |
| Build app | `build.sh` |
| Run tests | `test.sh` |
| Verify release bundle | `verify-release.sh` |
| Make ZIP and checksums | `package.sh` |
| Make app icon | `make-icon.swift` |

## Skip

Skip package and publish-adjacent scripts when only running tests. Scripts are local-only:
they do not publish, push, or upload. Never edit generated build output as source.
