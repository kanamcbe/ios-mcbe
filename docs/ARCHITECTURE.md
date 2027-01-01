# BeMod architecture and staged plan

## Product target

Integrate a BeMod manager into the Minecraft Bedrock iOS application so users can
import and manage supported extensions from the iOS Files app. The intended UI has
a settings entry and a MOD entry inside Minecraft, with a dedicated manager screen.

This is a target, not a claim that the current repository already integrates with
Minecraft.

## Non-negotiable platform constraints

1. iOS app sandboxing and code-signing rules apply. Installing an IPA with SideStore
   does not grant arbitrary process injection or unrestricted dynamic code loading.
2. A package being recognized or imported does not mean its payload is executable.
3. Bedrock add-ons, resource packs, behavior packs, WASM modules, native iOS code,
   and Java Edition mods are different formats and need distinct adapters/runtimes.
4. Java Edition mods such as Simple Voice Chat cannot be treated as Bedrock mods.
   Any compatibility bridge requires a separately designed and tested protocol,
   audio, identity, and game-state integration.
5. Minecraft private APIs and binary layouts must be version-pinned and supported
   by concrete evidence. Unknown or mismatched adapters must fail closed.

## Architecture boundaries

- **Package contract**: parse and validate metadata without executing payloads.
- **Import/storage**: safely inspect archives, reject traversal and unsafe entries,
  stage extraction, and atomically install validated packages.
- **Runtime adapters**: one adapter per supported payload type. No adapter is
  considered supported until it has executable tests and a real integration test.
- **Game adapter**: version-specific bridge to Minecraft. Must expose only verified
  capabilities and must not fabricate player/world telemetry.
- **In-game UI**: manager overlay and import flow, isolated from payload execution.
- **Diagnostics**: explicit compatibility state, logs, and failure reasons.

## Milestones

### M0 — Repository foundation
- Swift package and unit-test target.
- Manifest model and deterministic validation.
- Development log and architecture boundaries.

Acceptance: `swift test` passes in CI.

### M1 — Safe package import
- Archive preflight, path traversal rejection, size/count limits.
- Staging directory and atomic install.
- Tests for malformed archives and rollback.

Acceptance: malicious and malformed fixtures are rejected without modifying the
installed package directory.

### M2 — Manager data model and UI
- Installed package listing, enable/disable state, removal.
- Import entry point compatible with the iOS document picker.
- No execution of unsupported payloads.

Acceptance: import/manage flow works in a test host before Minecraft integration.

### M3 — Minecraft integration proof
- Identify the exact Minecraft build and app structure.
- Prove a minimal, non-destructive in-game entry point.
- Add version-specific adapter evidence and a repeatable IPA integration procedure.

Acceptance: user confirms the modified IPA launches and the in-game manager opens.
No claim of success before that device test.

### M4 — First supported payload
Choose one payload type and implement it end-to-end. Do not add multiple runtimes
in parallel. Bedrock-native pack support should be evaluated separately from any
custom executable runtime.

### Later research
- WASM runtime, only after a narrow host API and sandbox policy are defined.
- Java compatibility bridge, including Simple Voice Chat, as a separate feasibility
  project. It is not part of the initial acceptance criteria.

## Verification labels

Every milestone report must distinguish:
- source review,
- unit tests,
- CI build,
- IPA packaging/integration,
- iPhone installation and startup,
- in-game functional verification.

A completed earlier level must never be presented as proof of a later level.
