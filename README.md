# BeMod for Minecraft Bedrock on iOS

BeMod is a modular extension framework project for Minecraft Bedrock on iOS.

## Current status

This repository is being rebuilt from a clean foundation. The first milestone is a
small, testable package-contract layer. A manifest describing a MOD is not proof
that its payload can run on iOS; each payload type requires its own verified runtime.

## Development principles

- Make one focused change at a time.
- Record changed files and exact verification results.
- Do not claim an iPhone launch, IPA integration, or in-game behavior without
  an actual device test.
- Keep Minecraft-version-specific integration separate from portable core logic.
- Fail closed when game-adapter compatibility has not been verified.

## Project layout

- `Sources/BeModCore`: portable package metadata, validation, and ZIP archive inspection.
- `Tests/BeModCoreTests`: unit tests for the core contract and archive checks.
- `docs/ARCHITECTURE.md`: architecture boundaries and staged plan.
- `docs/DEVELOPMENT_LOG.md`: chronological implementation and test record.
- `docs/PROJECT_MEMORY.md`: persistent project handoff, device/IPA facts, a-Shell notes, and next steps.

## Build and test

Requires Swift 5.9 or newer:

```sh
swift test
```

The current package is only the metadata foundation. It does not yet load or execute
native, WASM, Java, Bedrock add-on, or other MOD payloads.
