# BeMod Universal API — architecture and implementation contract

Status: initial design baseline (not frozen)
Target: Minecraft Bedrock iOS 1.26.71.01, ARM64
Scope: general-purpose extensible MOD platform; not a single sample MOD

## 1. Design decision

BeMod will expose one coherent, extensible API system backed by BeMod Core. It will not create unrelated APIs with duplicated state or independent permissions.

"Universal" means one discoverable namespace and a common contract for all supported capabilities. It does **not** mean every module receives unrestricted access, nor that every capability is available on every Minecraft build.

The public surface may look like one API:

```javascript
BeMod.player.getPosition()
BeMod.world.getBlock(position)
BeMod.entity.query(filter)
BeMod.events.on("world.tick", handler)
BeMod.render.register(renderer)
BeMod.mods.setEnabled("example.mod", true)
```

These are illustrative future APIs, not implemented functions. A call succeeds only when its capability is implemented by the active host adapter, declared by the MOD, granted by policy, and valid on the required thread.

## 2. Layering

```text
Minecraft Bedrock process
  Version-specific Minecraft Adapter
    Verified hooks, thread dispatch, copied values
      Host Bridge (private integration ABI)
        BeMod Core
          Capability Registry / Broker
          Event Bus
          Mod Registry and Lifecycle
          Permission Policy
          Settings and Persistence
          Diagnostics
            Universal API facade
              Mod API client
              In-game UI client
              External API client
              Loader API client
```

- **Host Bridge** is a narrow, version-specific native boundary. It is not the public MOD API.
- **BeMod Core** is the single source of truth for MOD state, capabilities, permissions, settings, events, and diagnostics.
- **Universal API** is the common public contract/facade over Core services.
- **Mod, Game, External, and Loader interfaces** are role-specific clients/adapters of the same Core. They must not maintain competing registries or duplicate game state.
- ExternalAPI initially manages packages/settings through an explicit transfer mechanism. It does not gain process-memory access merely because it uses the Universal API model.

## 3. Capability domains

Capabilities are independently versioned and may be added without changing unrelated domains:

| Domain | Examples | Initial policy |
|---|---|---|
| diagnostics | log, inspect runtime status | first available capability |
| lifecycle | menu/loading/world phase, lifecycle events | read-only after device proof |
| player.read | copied player state | future; verify source/thread |
| world.read | block/world queries | future; bounded copied results |
| entity.read | entity enumeration and snapshots | future; bounded queries |
| input | observe or register input handlers | future; explicit priority and cancellation rules |
| render | register render callbacks/resources | future; renderer/thread proof required |
| audio | audio events/effects | future; separate permission |
| network | documented network state/events | future; no arbitrary traffic interception |
| ui | register BeMod panels/actions | staged after UI lifecycle proof |
| mods.manage | install/enable/disable/configure packages | Core-owned management operations |
| storage | namespaced MOD data/settings | per-MOD quota and path isolation |

Do not advertise a domain until the exact implementation and acceptance tests exist. Unsupported operations return structured `NOT_SUPPORTED`; unavailable or uninitialized providers return `NOT_READY`.

## 4. One API, composable namespaces

The public API should be a stable facade with feature namespaces (for example `BeMod.player`, `BeMod.world`, `BeMod.events`). Internally, each namespace is backed by a capability provider registered with Core.

This avoids two bad extremes:
- a giant monolithic implementation where every feature is tightly coupled;
- many unrelated APIs that duplicate lifecycle, permissions, error handling, and state.

A capability provider declares:
- stable capability identifier and semantic version;
- minimum compatible Universal API version;
- host-build constraints;
- supported operations and required thread;
- permissions required for each operation;
- value schemas, bounds, and error codes;
- lifecycle/teardown behaviour.

The facade can expose a consistent discoverability method such as `BeMod.capabilities.list()` and `BeMod.capabilities.has("world.read")`. These names are proposals until implemented.

## 5. Call contract

Every operation must follow the same rules:

1. Validate API version and argument schema.
2. Resolve the capability provider for the active Minecraft build.
3. Check MOD declaration and user-granted permission.
4. Check lifecycle state and thread/queue requirement.
5. Execute a bounded operation; never block a game hook for file or network I/O.
6. Return copied values or a structured result/error.
7. Record diagnostics without leaking private game pointers.

Errors should be stable and machine-readable, including at least:
- `NOT_READY`
- `NOT_SUPPORTED`
- `PERMISSION_DENIED`
- `INVALID_ARGUMENT`
- `WRONG_THREAD`
- `TIMEOUT`
- `INTERNAL_ERROR`

No public MOD receives raw Minecraft C++/Objective-C pointers. Any future handle must be opaque, scoped, thread-bound, lifetime-documented, and released through the API.

## 6. Permissions and trust

A manifest may request capabilities but cannot grant them to itself. Core calculates the effective permission set from:
- user approval;
- package trust/source policy;
- runtime support;
- host adapter capability availability;
- platform restrictions.

Permissions are per MOD and preferably per operation. Read-only permissions must be distinct from mutation permissions. Network, storage, input interception, rendering, and world/player mutation require explicit separate grants.

JavaScriptCore is an execution engine, not a security sandbox. Script modules are trusted in-process code; resource limits, quotas, exception handling, and clear trust warnings are required. WASM may be evaluated later behind the same contract. Native modules remain an advanced opt-in path subject to iOS signing and library validation.

## 7. Versioning

Keep versions separate:
- Host Bridge ABI: private integration ABI, versioned independently.
- Universal API: public semantic contract, versioned independently.
- Capability versions: per-domain evolution.
- MOD manifest format: package metadata version.
- Runtime/Loader API: loader lifecycle and package-format integration.

Use semantic compatibility rules. Additive optional fields/capabilities may be minor updates; breaking changes require a major version. A MOD must declare the API/capability versions it needs. Unknown required capabilities fail closed; unknown optional capabilities may be ignored.

Do not freeze a third-party binary ABI until host integration gates and compatibility tests pass.

## 8. Implementation sequence

### U0 — Contract and inventory
- Map existing Core, JSCore runtime, Host Bridge, overlay, and tests to this design.
- Identify duplicated state and current API gaps.
- Keep the Host Bridge provisional.

### U1 — Core capability registry
- Implement capability identifiers, provider registration, availability discovery, and structured errors.
- Add deterministic unit tests for missing/duplicate providers, unsupported capabilities, and version mismatch.
- Do not expose fake Minecraft capabilities.

### U2 — Permission broker
- Add per-MOD requested/effective permissions and user decisions.
- Deny by default; test denied, granted, revoked, and unsupported cases.

### U3 — Universal API facade
- Add one stable facade used by JS modules and in-game UI.
- Start with diagnostics and lifecycle only when verified.
- Keep game operations asynchronous or explicitly thread-bound where appropriate.

### U4 — Host capability providers
- Add one domain at a time after a real Minecraft callback/source is proven.
- First useful game capability should be harmless, read-only lifecycle.
- Each domain needs device evidence, schema tests, thread/lifetime tests, and teardown tests.

### U5 — Shared clients
- Make in-game UI and ExternalAPI call the same Core management services.
- External transport begins with user-mediated Files/document-picker import/export.
- Confirm both clients observe the same MOD registry and settings.

### U6 — More runtimes and loaders
- Keep runtime-specific code behind the same MOD contract.
- Evaluate WASM and additional loaders without changing Core ownership or permissions.
- Treat Java Edition MOD compatibility as a separate implementation/porting project, not automatic compatibility.

## 9. Current code mapping and known gaps

- `BeModHostBridgeV1` is a provisional C ABI for host metadata, optional snapshots/lifecycle callbacks, and diagnostics. It is not the Universal API.
- `BeModRegisterHostBridgeV1` validates and stores a provider; `BeModCopyHostInfoV1` and `BeModCopyGameSnapshotV1` expose copied values.
- The current Minecraft-specific adapter advertises diagnostics only. It does not implement game snapshots, lifecycle events, player/world/entity/render/input/network APIs.
- `BeModScriptModule` currently exposes only `BeMod.on` and `BeMod.log`. Its hook dispatch is adapter-driven; no real Minecraft game event is established by the script runtime alone.
- The UIKit hook currently attempts to call `BeModMinecraftEntryV1` from a controller `viewDidLoad` hook. Source wiring exists, but runtime execution and safe lifecycle behaviour still require device verification.
- Existing MOD manifest declarations and package kinds do not imply that the corresponding runtime or game capability is implemented.

## 10. Acceptance criteria

The Universal API baseline is accepted only when:
- Core is the sole authority for MOD registry, permissions, settings, and lifecycle;
- all interfaces call shared Core services rather than implementing their own state;
- capability discovery matches what the active host adapter really implements;
- denied, unavailable, wrong-thread, and invalid calls fail safely and predictably;
- at least one independently built sample MOD uses only the public API;
- a real Minecraft device test proves the first advertised game capability;
- tests cover compatibility, lifecycle, permission revocation, and error paths.

This design is an extensible platform contract, not a claim that all listed game capabilities already exist.
