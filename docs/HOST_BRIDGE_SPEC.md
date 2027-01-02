# BeMod Host Bridge — first implementation contract

Date: 2027-01-02
Target baseline: Minecraft Bedrock iOS 1.26.71.01, ARM64
Status: design contract; no Minecraft game API is yet verified

## Purpose

The Host Bridge is the only boundary through which BeMod may observe or interact
with Minecraft-owned objects and behavior. It connects the Minecraft process
to the BeMod runtime. It is distinct from the UIKit overlay attachment hook:
showing a button is not proof that BeMod can read game state or receive game
events.

The bridge must be version-aware, evidence-backed, minimal, and fail closed.
Unknown Minecraft builds must not use guessed addresses, offsets, selectors,
or object layouts.

## System boundaries

1. **Minecraft integration shim (in-process):** the version-specific code that
   is actually called by, or safely hooks a verified Minecraft-owned entry
   point. It owns all interaction with private Minecraft implementation details.
2. **Host Bridge ABI:** a small C-compatible boundary between the shim and
   BeMod runtime. It exposes opaque handles and copied values, not raw game
   object pointers to third-party modules.
3. **BeMod Runtime:** validates bridge version/capabilities, dispatches events,
   manages module lifecycle, permissions, logging, and settings.
4. **Mods:** use only the documented BeMod Mod API. They must not call private
   Minecraft symbols or inspect process memory directly.
5. **Launcher:** manages user-owned Minecraft imports/versions, profiles,
   mod packages, and launch workflow. It is not the in-process bridge and
   cannot independently access Minecraft's private process memory.

## Initial bridge contract

The first bridge release must be deliberately read-only.

Required metadata:
- bridge ABI major/minor version;
- exact supported Minecraft build identifier;
- platform and architecture;
- feature/capability bitset;
- initialization result and diagnostic reason.

Initial operations:
- query bridge/runtime compatibility;
- query a stable, copied snapshot of basic game lifecycle state, but only after
  the relevant source has been proven (for example: menu, loading, in-world);
- subscribe/unsubscribe to one harmless lifecycle event, only after its
  callback source, thread, lifetime, and teardown behavior have been verified;
- write structured diagnostics to the BeMod log.

Not in the first bridge:
- changing player/world state;
- invoking game commands or internal methods;
- modifying network traffic or authentication;
- reading arbitrary game memory;
- rendering through private game graphics interfaces;
- exposing internal pointers or private C++ objects to mods.

Coordinates, player identity, inventory, entity/world access, rendering hooks,
audio capture/playback, and network integration are future capabilities. Each
requires separate evidence, an explicit API contract, and its own tests.

## ABI and ownership rules

- The public bridge header is C-compatible and must build from C, Objective-C,
  and Swift callers.
- Use fixed-width integer types, explicit enum values, and size/version fields
  on extensible structs. Do not expose Swift classes or C++ STL types.
- Values crossing the boundary are copied into BeMod-owned structs or buffers.
  Any future opaque handle must document its owner, valid thread, lifetime,
  and release operation.
- No borrowed Minecraft pointer may be retained by the runtime or a mod unless
  a separately reviewed ownership contract explicitly permits it.
- Every callback has a documented queue/thread, ordering rule, cancellation
  rule, and teardown point. Main-thread-only UIKit work stays on the main
  thread; game callbacks must not be assumed to run there.
- No blocking I/O, network operation, archive parsing, or mod execution may
  occur inside a Minecraft hook/callback.
- The bridge must be idempotent on initialization and safe if shutdown or
  partial initialization occurs.
- ABI major mismatch, unknown game build, missing capability, invalid handle,
  or failed precondition returns an explicit error and does no work.

## Version adapter model

Keep private implementation knowledge in a version-specific adapter, not in
the stable public Mod API.

Each adapter records:
- exact Minecraft build and executable identity/hash;
- architecture and minimum iOS version;
- class/symbol/selector evidence and type encodings where applicable;
- resolved inheritance and object ownership evidence;
- hook/callback location and original-call behavior;
- thread, lifecycle, teardown, and failure behavior;
- test evidence and known limitations.

The adapter is marked supported only after its acceptance tests pass on the
target device. Static metadata inspection alone is insufficient. A new game
build starts as unsupported until its adapter is independently validated.

## Development gates

### HB0 — Evidence inventory
- Reconcile the exact binary metadata, dyld fixups, Objective-C class chain,
  selector/type encodings, and candidate host object.
- Determine whether the proposed in-process entry point is genuinely reachable
  and compatible with iOS signing/loading constraints.
- Keep all work read-only.

Pass condition: a reviewable evidence record; no guessed superclass or IMP.

### HB1 — Bootstrap presence
- Prove the BeMod image loads inside the actual Minecraft process.
- Distinguish image-load marker from runtime initialization.

Pass condition: device log evidence from the exact test build.

### HB2 — Host lifecycle attachment
- Identify the active Minecraft-owned view/controller and its lifetime.
- Attach/detach a harmless BeMod marker without disrupting game input or
  rendering.

Pass condition: repeatable device test through launch, gameplay, background,
  foreground, and shutdown.

### HB3 — First game signal
- Receive one harmless read-only game lifecycle signal.
- Record callback thread, frequency, ordering, and teardown behavior.

Pass condition: repeatable logs on the target build, no crash/hang, no retained
invalid object, and no gameplay input regression.

### HB4 — Stable bridge API
- Freeze the first C ABI and publish a host test harness.
- Add unit tests for version negotiation, capability checks, invalid inputs,
  lifecycle transitions, callback cancellation, and error paths.

Pass condition: tests pass and the in-game sample reports the same state as the
bridge diagnostics.

### HB5 — First external module
- Build a sample module separately using only the public Mod SDK.
- Load it through the runtime and expose only the verified lifecycle signal.

Pass condition: independent sample builds, registers, receives the event,
disables cleanly, and reports errors accurately.

## Verification language

Reports must label each result as one of:
- source-reviewed;
- static-binary evidence;
- unit-tested;
- CI-built;
- packaged/signed;
- installed/launched;
- observed in the Minecraft process;
- observed in-game;
- independently verified module.

A successful unit test or CI build never implies an in-game bridge works.

## Current known status

- The provisional C header now provides table validation and a bounded host-info query helper. The helper clears output on provider errors and rejects ABI-major mismatches, undersized structs, unterminated build identifiers, and advertised capabilities without matching callbacks. These are ABI-shape safeguards only; no Minecraft provider is registered or verified.

As of 2027-01-02:
- The repository has a SwiftUI/UIKit overlay shell and an explicit host-view
  installer API.
- A C Objective-C runtime hook attempt targets
  `minecraftpeViewController` / `viewDidLayoutSubviews`.
- Static metadata showed
  `minecraftpeViewControllerImpl` -> `minecraftpeViewController` ->
  `minecraftpeViewControllerBase`, and that the base class declares
  `viewDidLayoutSubviews`. The final superclass relationship to UIKit's
  `UIViewController` is not yet decoded/verified.
- Therefore the current hook is an unverified attachment attempt. It is not
  the Host Bridge, does not expose game state, and does not prove a callback.
- No stable bridge ABI, game event, native mod loader, or SDK is implemented.

## Immediate next task

Complete HB0 only: resolve and document the target class hierarchy and
Objective-C method contract from the exact IPA using read-only parsing, then
decide whether the current UIKit hook is valid. Do not add more hook code or
claim an API until HB0 evidence supports it.


## 2027-01-02 — Native adapter registration seam and Swift runtime client

Added a process-lifetime registration API in the C bootstrap entry:

- `BeModRegisterHostBridgeV1` validates the complete table and successfully
  queries host metadata before publishing the provider pointer atomically.
- The first provider wins; a repeated registration of the same pointer is
  idempotent, while a different provider is rejected.
- The provider table and its context must remain valid for the process lifetime.
  There is intentionally no unregister/replacement API in this first draft.
- `BeModCopyHostInfoV1` returns a bounded, validated value copy and reports
  NOT_READY until registration succeeds.
- `BeModHostBridgeClient.hostInfo()` is the Swift Runtime-facing read-only
  client. It returns copied metadata and maps bridge status values to typed
  Swift errors. It never exposes a Minecraft pointer.

Unit tests cover a missing provider table and the not-ready runtime state.
The registration seam is provider-independent and is suitable for a mock
provider test next. No Minecraft-specific provider is registered by the current
code, and the runtime client is expected to report adapterNotReady in the
present build.

This does not pass HB0-HB3. The version-specific Minecraft adapter cannot be
implemented safely until the exact target's class/view lifecycle and a viable
in-process loading/signing path are verified. The current UIKit hook remains
an unverified attachment attempt and is not treated as the provider.


## 2027-01-02 — Read-only game snapshot path and mock provider tests

Added `BeModCopyGameSnapshotV1` in the native entry layer. It checks that a
provider is registered, revalidates host metadata/capabilities, requires the
snapshot capability and callback, and returns only a copied
`BeModGameSnapshotV1`. It rejects undersized results and unknown game phases,
and clears the output on provider failure.

The Swift Runtime client now exposes `gameSnapshot()` as a value-only
`BeModGameRuntimeSnapshot`; no host-owned pointer crosses the API boundary.

A dedicated C test-support target supplies:
- a valid mock provider advertising diagnostics and game snapshots;
- a mock snapshot reporting an in-world phase;
- a malformed provider whose build identifier is not NUL-terminated.

Tests exercise metadata validation, malformed-provider rejection, and the
mock snapshot callback. These are mock-host unit tests, not a Minecraft
adapter or in-game signal. The actual Minecraft adapter remains unimplemented
until HB0/HB1 evidence identifies a safe and reachable in-process entry path.
