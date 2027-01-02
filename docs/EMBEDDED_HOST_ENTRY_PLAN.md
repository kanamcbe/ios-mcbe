# Minecraft-embedded BeMod entry point plan

Status: design note for Minecraft Bedrock iOS 1.26.71. This is not a completed
binary patch and does not claim an in-game integration.

## The idea

Treat the integration as a small BeMod entry point inside the Minecraft
process. Minecraft must reach that entry point through a deliberate call path.
The entry point initializes a version-specific adapter and registers it with
the existing BeMod Host Bridge. The bridge then exposes only capabilities that
have been verified against this exact Minecraft build.

"Create a hole" means creating a real call site / entry point in the host
execution path, not merely reserving unused bytes in the Mach-O file or placing
a framework beside the app. A function that is never called is not an
integration.

## Preferred shape

1. **Minecraft-side entry call** — a version-pinned, minimal call from a
   verified Minecraft lifecycle point into BeMod.
2. **Minecraft adapter** — translates only proven game state/events into the
   Host Bridge callbacks. It owns thread affinity and object lifetime.
3. **BeMod Host Bridge** — the existing C ABI in
   Sources/BeModBootstrapEntry/include/BeModHostBridge.h registers the adapter
   and returns copied, pointer-free snapshots to the runtime.
4. **BeMod runtime** — discovers and manages modules. The first proof should
   only report initialization and a harmless diagnostic; no arbitrary module
   code execution yet.

## Candidate integration routes

Evaluate in this order, without assuming any route works on the target device:

- A pre-install injected, consistently signed shim whose constructor registers
  a harmless bootstrap marker, if the chosen injection/signing workflow is
  compatible with the exact iOS and Minecraft build.
- A direct call inserted at a verified Minecraft lifecycle call site, if the
  executable can be safely patched and the modified app can be signed,
  installed, and launched.
- A controlled supported instrumentation environment, if available for the
  target OS and app.

A framework merely copied into Frameworks/ is insufficient. A constructor
only proves image loading; it does not by itself provide game state or a
stable game callback. A separate companion app cannot be treated as an
in-process entry point.

## Current evidence and boundaries

- The target executable is ARM64 Mach-O, Minecraft Bedrock 1.26.71.
- The repository already has a provisional BeModHostBridgeV1 ABI and
  registration/query functions. The bridge currently has no proven
  Minecraft-specific provider.
- minecraftpeViewController UIKit layout-hook code is an overlay attachment
  experiment, not a game-engine API or a verified BeMod entry point. Do not
  use its existence as evidence that the game bridge works.
- The Objective-C ivar metadata identifies mCreateGame as a
  std::move_only_function<std::unique_ptr<IMinecraftGame ()>...> field on
  minecraftpeViewControllerBase, at ivar offset 32. The adjacent method code
  includes a candidate indirect call at VM address 0x10001e468, but its
  register/data flow and owning method selector still need confirmation.
- startApp begins at 0x10001e36c and ends at 0x10001e40c; the candidate
  indirect call at 0x10001e468 is in a different method. Keep these methods
  separate during analysis.
- Recent thunk decoding resolved setKeyboardAndMouseHandler: and
  initWithTextBoxController:. These are input/UI paths, not proof of the
  game-creation path.

## Required proof gates

### E0 — Identify the correct host lifecycle point
- Recover the selector/name of the method containing 0x10001e468.
- Confirm the mCreateGame ivar access and callable data flow.
- Find the assignment/initialization path for mCreateGame, not only reads.
- Identify a lifecycle point that is safe to call before/after game creation.

### E1 — Prove the entry point without touching game state
- Add a harmless, version-specific entry function.
- On invocation, emit one uniquely identifiable BeMod diagnostic marker.
- Confirm the marker in a controlled host build / device log.
- Do not claim success from a CI build alone.

### E2 — Register the Minecraft adapter
- Implement static-lifetime BeModHostBridgeV1 table and context.
- Register exactly once and verify BeModCopyHostInfoV1.
- Return NOT_SUPPORTED for all unproven game operations.
- Confirm thread and lifetime assumptions before exposing callbacks.

### E3 — First game capability
- Add one read-only, copied value or harmless lifecycle event.
- Verify it repeatedly in-game on Minecraft 1.26.71 / target iOS.
- Only then advertise the corresponding capability bit.

## Safety and scope

- Work only on a duplicate/test IPA; preserve the original.
- Do not bypass DRM, entitlement checks, or code-signature enforcement.
- Do not patch guessed offsets or treat raw disassembly as proof of semantics.
- Keep native third-party module loading out of the first proof. An embedded
  interpreted runtime can be evaluated after the host bridge works.
- Record each stage separately: source change, CI, packaging/signing,
  installation, launch, entry marker, bridge registration, and in-game callback.
