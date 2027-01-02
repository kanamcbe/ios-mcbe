# BeMod Dual Interface Architecture

Status: architecture proposal, based on the current BeMod repository state.
Target: Minecraft Bedrock iOS 1.26.71, iPhone 16e / iOS 27.2.1 (user-reported).
This document does not claim that either interface or a live Minecraft bridge is implemented.

## Product goal

BeMod is a general-purpose extensibility platform for Minecraft Bedrock on iOS. It is not limited to a particular MOD such as Entity Culling. The platform should let users install, remove, enable, disable, configure, and update compatible MOD packages, and should leave room for additional MOD runtimes/loaders.

The in-game Mods screen is the primary user interface. A separate companion/launcher app is optional and must remain a second client of the same BeMod management API, not a prerequisite for the core product.

## High-level architecture

```text
                    Minecraft Bedrock process
                              |
                    Version-pinned game adapter
                              |
                       BeMod Host Bridge
                              |
                          BeMod Core
             +----------------+----------------+
             |                |                |
        Mod Registry     Mod Runtime       Settings/
        & Lifecycle      Manager           Permissions
             |                |
        +----+----------------+----------------+
        |                                     |
  Game Interface                         External Interface
  in-game Mods UI                         companion app
  (GameAPI client)                         (ExternalAPI client)
```

There are two user-facing connection surfaces and one shared internal core:

1. **Game Interface** — an in-process UI surface integrated into Minecraft (initial target: a Mods entry near the upper-right of the relevant Minecraft screen). It calls the same Core management operations as the external client.
2. **External Interface** — an optional companion/launcher app. It communicates through an explicitly supported transport adapter; it must not assume access to Minecraft's private container or process memory.
3. **Shared Core** — owns the authoritative MOD registry, enabled state, settings, dependency resolution, permissions, runtime lifecycle, and diagnostics. The two interfaces are clients, not separate sources of truth.

## API boundaries

### GameAPI (Minecraft-side adapter)

The game adapter is version-specific and exposes only verified game capabilities. It owns:
- game-thread dispatch and thread-affinity checks;
- lifecycle and callback registration;
- translation from engine objects to copied, documented values;
- UI attachment and safe teardown;
- capability reporting for the exact Minecraft build.

Do not expose raw engine pointers or claim hooks that have not passed device verification. Unsupported operations must return an explicit NOT_SUPPORTED result.

### ModAPI (module-facing contract)

The MOD API is versioned independently of the host ABI. It should include:
- module lifecycle: discover, validate, load, enable, disable, unload (only where safe);
- declared capabilities and permissions;
- event subscription with documented payload schemas;
- settings schema and persistence;
- logging and diagnostics;
- dependency and compatibility declarations.

A hook name in a manifest is a declaration, not proof that the underlying game hook exists.

### ExternalAPI (companion-facing contract)

ExternalAPI exposes management operations, not arbitrary game-memory access:
- list installed packages and their states;
- import/export packages through an explicit transfer route;
- enable/disable and configure packages;
- inspect compatibility, dependencies, and diagnostics;
- request safe refresh/reload operations when supported.

Every request must be validated by the Core. The protocol should include a version, request identifier, operation, bounded payload, and structured result/error. Add authentication/authorization appropriate to the selected transport; never expose an unauthenticated network listener by default.

### Transport adapters

Keep ExternalAPI independent of transport. Candidate transports, in order of conservative evaluation:
1. user-mediated Files/document-picker import/export (works without assuming shared entitlements);
2. an explicitly entitled shared container only if both binaries can legitimately carry matching App Group entitlements under the same developer team;
3. a narrowly scoped local IPC/communication mechanism only after its iOS lifecycle, permissions, and background behavior are proven.

Do not assume the official Minecraft app can be given BeMod's App Group entitlement. A companion app cannot directly browse Minecraft's private sandbox. Do not design around unrestricted cross-process memory access.

## MOD runtime strategy

The product must not be restricted to one MOD type, but support is capability-based and staged:
- JavaScriptCore script modules are the first practical interpreted runtime already present in the project.
- WASM may be evaluated as a future portable runtime behind the same ModAPI.
- Native iOS modules are an advanced optional track only if code-signing, library validation, installation, and update constraints are proven for the target distribution route.
- Bedrock add-ons/resource packs may be supported as package types, but they do not substitute for the native/in-process MOD platform goal.
- Existing Java Edition Fabric/Forge mods are not automatically compatible; they require a compatible implementation/bridge and should not be promised as directly loadable.

Each runtime advertises capabilities. A module must not receive a capability merely because its manifest requests it.

## iOS security and reliability constraints

- Minecraft and a companion app are separate sandboxes unless a valid shared entitlement is available.
- A separate app cannot simply inject into or read/write the Minecraft process.
- A bundled/pre-install native shim may be a research route for an in-process bridge, but injection, nested signing, installation, loading, and callback execution are separate proof gates.
- Do not rely on downloading arbitrary native dylibs after installation as the baseline.
- Script/WASM execution is still in-process code and requires resource limits, careful API design, and trusted-package warnings; JavaScriptCore alone is not a security sandbox.
- Do not allow UI or external requests to call game APIs from the wrong thread.
- A MOD fault should be isolated where possible and must not leave the registry reporting a false enabled/running state.

## Current repository facts and gaps

- `BeModHostBridgeV1` exists as a provisional C ABI draft. It currently covers host info, optional game snapshot/lifecycle callbacks, and diagnostics.
- `ModManifest` validates package metadata and declares multiple possible payload kinds, but a declared kind does not mean that runtime is implemented.
- JavaScriptCore script runtime and basic module discovery/enable state exist.
- The UIKit overlay hook is an experiment; it is not proof of a live game-engine bridge.
- The Minecraft-specific bridge provider and a repeatable in-game callback are not yet proven on the target device.
- The ExternalAPI, transport adapter, and in-game Mods management screen are not yet implemented.
- Do not freeze a third-party binary ABI until the bridge and capability contracts have tests and a deliberate versioning policy.

## Implementation milestones

### M0 — Preserve and verify baseline
- Keep the original IPA untouched and work only on a duplicate/test build.
- Record repository branch/commit, build artifact, IPA identity, and signing/install results.
- Separate evidence for: framework packaged, framework loaded, entry marker called, adapter registered, game callback fired.

### M1 — Prove the in-process host bridge
- Complete a harmless, version-pinned entry path for Minecraft 1.26.71.
- Register a static-lifetime `BeModHostBridgeV1` provider.
- Query host info and emit a unique diagnostic marker.
- Advertise only diagnostics until a game capability is actually verified.
- Confirm on-device; CI success alone is insufficient.

### M2 — Stabilize Core management API
- Define package registry/state transitions and settings persistence.
- Define structured errors, capability declarations, permissions, and API version compatibility.
- Add tests for install/enable/disable/failure/recovery state transitions.

### M3 — Add the in-game Mods interface
- Add a small Mods entry point to the Minecraft UI only after a safe UI integration point is verified.
- Show actual Core state: installed, enabled, running, failed, unsupported.
- Add per-MOD settings based on validated schemas.

### M4 — Add ExternalAPI
- Define transport-neutral request/response types.
- Begin with explicit Files/document-picker transfer if no legitimate shared entitlement is available.
- Add an external client only after the in-process Core API is stable.
- Keep external and in-game clients on the same Core operations and source of truth.

### M5 — Expand runtimes and capabilities
- Improve JavaScriptCore host APIs once game callbacks are proven.
- Evaluate WASM and other loaders behind the same ModAPI.
- Add native extensions only as a separately verified, opt-in capability.
- Build sample MODs as tests, not as limits on the platform.

## Acceptance criteria

BeMod is not considered to have achieved dual-interface support until:
- a real Minecraft-side entry point is called on the target build;
- the in-process bridge registers and reports verified capabilities;
- the in-game Mods UI can query and mutate the Core registry;
- an external client can perform an authorized management operation through a proven transport;
- both interfaces observe the same resulting MOD state;
- failures and unsupported capabilities are reported honestly.

Entity Culling and other sample modules are test fixtures for the platform, not the product's scope limit.
