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
  unsafe entrypoints, JSON round-tripping, and validated JSON decoding.
- Added a validated manifest decoder and made omitted `formatVersion` default to version 1.
  A test exposed that synthesized Codable decoding did not apply the initializer default;
  a custom decoder was added to fix that.
- Added a macOS GitHub Actions workflow to run `swift test`.

### Verification status
- GitHub branch creation: successful.
- GitHub file writes: successful.
- Local Swift 6.2.1 / Linux validation: **passed**; the manifest model and seven XCTest cases from this branch were recreated in an isolated Swift package and `swift test` completed with 7 tests, 0 failures after fixing the default-format decoding issue. This validates the current core logic, but is not an Apple-platform build.
- GitHub Actions: two attempts ended `cancelled` before exposing any step logs; the workflow is active, but no CI pass is claimed.
- IPA integration: not run.
- iPhone installation / startup: not run.
- In-game behavior: not tested.

### Important scope note
The manifest's `ModKind` values are package declarations only. No native, WASM,
Java, Bedrock add-on, or other payload runtime is implemented by this milestone.
The architecture document records why those formats need separate adapters.

### Next step
Next: implement safe MOD archive inspection and staging as an isolated core milestone. The archive layer must reject path traversal and resource-exhaustion cases before extraction. Continue investigating GitHub Actions cancellation; do not claim IPA or iPhone validation.
