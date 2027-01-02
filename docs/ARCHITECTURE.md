# BeMod architecture and staged plan

## Product definition

BeMod is intended to add a genuine MOD framework to Minecraft Bedrock on iOS. It is **not merely a resource-pack, behavior-pack, or Add-On manager**.

The core product consists of:
- a Minecraft-side integration shim / loader;
- a stable BeMod host API and runtime;
- real MOD lifecycle and capability management;
- an in-game ModMenu that reports actual runtime state;
- a separate companion workflow only where useful for package creation/import/configuration.

Required future MOD examples include BeMod Debug, BeMod Optimization, and BeMod Voice Chat. BeMod Voice Chat must ultimately interoperate bidirectionally with existing Java Simple Voice Chat users. Java JAR execution/compatibility remains a separate runtime project; it must not be conflated with native Bedrock MODs.

Add-Ons, resource packs, behavior packs and Script API may be supported as separate formats or used for narrow experiments. They do not, by themselves, satisfy the native MOD framework goal.

This is a product target, not a claim that the current repository or Minecraft IPA already implements it.

## Current feasibility decision

The leading hypothesis is a Minecraft-bundled integration host: Minecraft must explicitly call a version-pinned BeMod shim inside its own process. A separate sandboxed app cannot simply attach to stock Minecraft's memory or inject arbitrary native code.

An embedded interpreted runtime (for example WASM) may be safer for user-supplied modules than downloading native dylibs, but it still needs the Minecraft-side bridge and a deliberately limited host API. Native modules remain unproven and must not be treated as loadable merely because their package is recognized.

See [iOS Native MOD Feasibility Research](IOS_NATIVE_MOD_FEASIBILITY.md) for the full assessment, constraints, open questions and proof plan. See [Minecraft-embedded BeMod entry point plan](EMBEDDED_HOST_ENTRY_PLAN.md) for the concrete entry-point architecture and proof gates. See [Script MOD format](SCRIPT_MODS.md) for the current file-based executable module format.

## Non-negotiable platform constraints

1. iOS sandboxing and mandatory code signing apply. SideStore does not grant arbitrary process injection, private entitlements, or unrestricted dynamic code loading.
2. Adding a framework to an IPA does not make Minecraft call it. A concrete call path / loader must be proven.
3. App containers are isolated. Do not assume BeMod can read Minecraft's private files or memory. App Groups require matching entitlements and a common developer-team configuration; do not assume they can be added to the stock Minecraft app.
4. A package being imported, validated, installed or enabled does not mean its payload is loaded or running.
5. Bedrock Add-Ons, Script API, WASM modules, native iOS modules and Java Edition mods are distinct payload/runtime types with separate adapters.
6. Minecraft private APIs and binary layouts must be version-pinned and backed by evidence. Unknown or mismatched adapters must fail closed.
7. No IPA modification, signing, installation, launch, or in-game success may be claimed without evidence for that exact stage.

## Architecture boundaries

- **Minecraft integration shim:** in-process, version-specific boundary; exposes only verified events/state and owns thread/lifetime rules.
- **BeMod host/runtime:** module discovery, manifest validation, dependency resolution, capability permissions, lifecycle, settings, logging and failure reporting.
- **Module contract:** explicit API/runtime version, supported Minecraft versions, entry point, hash, declared capabilities, dependencies and settings schema.
- **Runtime adapters:** one adapter per payload/runtime type. A type is not supported until executable tests and real integration tests pass.
- **Storage/import:** safe archive inspection, controlled extraction, atomic install and app-owned storage. Companion-to-Minecraft transfer must use a verified user-mediated or explicitly entitled mechanism.
- **ModMenu:** displays actual runtime state; never labels imported-but-not-running modules as loaded.
- **Diagnostics:** distinguish discovered, validated, installed, enabled, loaded, running, failed and blocked states with actionable reasons.

## Module lifecycle and safety

- Enable means user intent; loaded means the runtime instantiated the module; running means callbacks are active.
- Interpreted modules may be stopped by gating callbacks and releasing host-owned resources when the runtime supports safe teardown.
- Native hooks/resources may not be safely unloadable. For native modules, cooperative disable and Minecraft restart may be required; do not promise hot-unload without proof.
- Apply capability permissions, resource/time budgets where supported, dependency checks, version checks and fail-closed behavior.
- In-process native faults can still crash Minecraft. A manifest is not a security sandbox.

## Milestones

### M0 — Repository foundation
- Swift package, manifest model, deterministic validation, ZIP inspection and CI workflow.

Acceptance: tests pass and CI status is verified.

### M1 — Native integration feasibility
- Complete read-only IPA inventory and platform research.
- Identify a concrete Minecraft call path or record a no-go for the candidate.
- Establish a safe test-copy packaging/signing/launch procedure before patching.

Acceptance: evidence-backed integration proposal; original IPA remains untouched.

### M2 — Minimal embedded-host proof
- Build a harmless host component and prove it can be called from a controlled host.
- Only then test the exact Minecraft build integration.
- Verify nested signing and launch.

Acceptance: modified test app launches and invokes the host. This is not yet MOD loading.

### M3 — Game bridge proof
- Expose one harmless, verified game event or read-only value.
- Verify thread, object lifetime and version assumptions.

Acceptance: repeatable in-game callback on the target Minecraft version.

### M4 — First runtime and ModMenu
- First file-based interpreted runtime: JavaScriptCore (`manifest.json` + `main.js` in each MOD folder).
- Implement module discovery, declared-hook registration, event dispatch, explicit enable/disable and error reporting.
- Connect the runtime to verified Minecraft host hooks; hook names alone are not proof of a working game API.
- Connect ModMenu to actual host state.

Acceptance: executable file MODs load from the host's Mods directory, callbacks run only when enabled, and ModMenu reflects actual runtime state. The current JavaScriptCore runtime is a committed first step but is not yet connected to Minecraft's live hooks.

### M5 — Real MODs
- Debug overlay only after player/world APIs are verified.
- Optimization only after profiling and render/tick hooks are proven.
- Voice Chat only after audio, identity/session and Java Simple Voice Chat interoperability are separately proven.

## Verification labels

Every report must distinguish:
- source review / research;
- unit tests;
- CI build;
- Apple-platform build;
- IPA packaging and nested signing;
- SideStore installation and app startup;
- in-game bridge callback;
- MOD runtime lifecycle;
- feature-level device verification.

Passing an earlier stage is never evidence that a later stage passed.


## Floating ModMenu overlay contract

- The in-game entry point is a small floating toggle, initially collapsed. Expanding it reveals the Mods and Settings shortcuts; collapsing it hides those shortcuts.
- `BeModOverlayModel` owns the expanded/collapsed state and rejects page-shortcut actions while collapsed.
- `BeModOverlayLayout` calculates point-based control frames using the viewport, safe-area insets and selected BeMod menu scale. The platform adapter must provide the actual viewport and safe insets.
- Hit-testing returns a BeMod action only for a visible control. A nil hit-test result means the UI adapter must not consume the touch; it must preserve Minecraft's normal input path. The adapter must verify this against the actual UIKit/Metal/input implementation before claiming pass-through works in game.
- Settings are stored as Codable data through `BeModSettingsStore` in the host's UserDefaults domain. The Minecraft integration must use only a storage domain it is authorized to access; this code does not create App Group entitlements or cross-container access.
- This is the portable layout/state/persistence layer, not the actual Minecraft renderer. No SwiftUI overlay, UIKit view, Metal draw call, game touch hook, or in-game rendering path is claimed until a supported Minecraft integration point is proven.


## 2027-01-01 — Initial UIKit menu shell and explicit attachment API

- Added `BeModMenuPanelView`: Mods reports that the runtime bridge is not
  connected and explicitly does not claim any module is loaded. Settings edits
  the existing BeMod preferences and persists them through
  `BeModSettingsStore`.
- Connected the floating Mods and Settings shortcuts to the panel. The panel
  participates in hit testing only while visible; the floating controls retain
  their own hit regions.
- Added `BeModOverlayInstaller.install(in:)` and `uninstall(_:)` as an
  explicit UIKit attachment API. The caller must already possess the correct
  Minecraft-owned host view and call on the main actor.
- This is **not automatic Minecraft controller discovery**. No code in this
  commit resolves `minecraftpeViewControllerImpl`, modifies its lifecycle,
  or injects the overlay into a live Minecraft instance. The previously
  researched private controller is not yet a verified UIKit attachment point.
- The installer is therefore a host-side seam for controlled integration
  testing, not proof of in-game display or touch pass-through. Those require
  an exact controller/view acquisition path and device validation.
- No IPA, executable, signature, entitlements, or device state was changed.
