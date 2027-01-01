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
- Swift build / XCTest: **not yet run**; CI result is pending.
- IPA integration: not run.
- iPhone installation / startup: not run.
- In-game behavior: not tested.

### Important scope note
The manifest's `ModKind` values are package declarations only. No native, WASM,
Java, Bedrock add-on, or other payload runtime is implemented by this milestone.
The architecture document records why those formats need separate adapters.

### Next step
Wait for the CI workflow result and fix any compile/test failure before starting archive
import. Keep the next implementation limited to safe archive inspection and staging.
