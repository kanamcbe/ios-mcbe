# Development log

## 2027-01-01 — Clean foundation started

### Repository state before changes
- Repository: `kanamcbe/ios-mcbe`
- Base branch: `main`
- Base commit: `fa46ac44ba7fc1caf34cf1f5ca57fa13ca6449c1`
- Initial contents: README.md only.
- Working branch: `work/initial-foundation`

### Changes committed
- Updated README with project purpose, boundaries, and build command.
- Added architecture boundaries and staged acceptance plan.
- Added this chronological development log.
- Added a Swift Package with a portable `BeModCore` target.
- Added a MOD manifest model with identifier, metadata, and safe-entrypoint validation.
- Added unit tests for valid metadata, invalid identifiers, unsupported format versions,
  unsafe entrypoints, and JSON round-tripping.
- Added a macOS GitHub Actions workflow to run `swift test`.

### Verification status
- GitHub branch creation: successful.
- GitHub file writes: successful.
- Local Swift 6.2.1 / Linux validation: **passed**; the manifest model and five XCTest cases fetched from this branch were recreated in an isolated Swift package and `swift test` completed with 5 tests, 0 failures. This validates the current core logic, but is not an Apple-platform build.
- GitHub Actions: two attempts ended `cancelled` before exposing any step logs; the workflow is active, but no CI pass is claimed.
- IPA integration: not run.
- iPhone installation / startup: not run.
- In-game behavior: not tested.

### Important scope note
The manifest's `ModKind` values are package declarations only. No native, WASM,
Java, Bedrock add-on, or other payload runtime is implemented by this milestone.
The architecture document records why those formats need separate adapters.

### Next step
Investigate why GitHub Actions is cancelling before steps become visible. In parallel, implement safe MOD archive inspection and staging as the next isolated core milestone; do not claim IPA or iPhone validation.
