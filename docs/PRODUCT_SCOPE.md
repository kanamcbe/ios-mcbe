# BeMod product scope

Date: 2027-01-02
Target: Minecraft Bedrock iOS 1.26.71 (ARM64)

## Product direction

BeMod is a **native-style mod framework for Minecraft Bedrock on iOS**.
It is not intended to become a Minecraft launcher/client that competes with
Atlas Launcher. A launcher may eventually be useful as an optional delivery or
management surface, but it is not the product's defining feature and must not
become a prerequisite for the in-game mod runtime.

Atlas is a useful external reference for interaction quality: clear navigation,
polished controls, compact HUD presentation, discoverability, and a reliable
launch-to-game experience. Those are UX references only. BeMod must not copy
proprietary implementation details or assume Atlas's internal architecture.

## Core product requirements

1. **In-game ModMenu** — manage installed/enabled mods from within Minecraft.
2. **Native Bedrock integration layer** — provide a version-aware boundary for
   verified game callbacks and native services. Do not present resource packs,
   behavior packs, Script API add-ons, or Java Edition mods as equivalent to
   native Bedrock mods.
3. **Mod lifecycle and API** — define load, enable, disable, unload, dependency,
   compatibility, permission, and error-reporting contracts before loading
   third-party code.
4. **Mod SDK** — provide documented headers/interfaces, examples, build
   guidance, and compatibility metadata so independent developers can create
   modules.
5. **Real modules** — prioritize a small number of end-to-end native modules
   over a large menu of nonfunctional toggles. Voice/chat and performance
   modules are longer-term examples, not capabilities currently implemented.
6. **Version safety** — identify supported Minecraft builds explicitly; reject
   unknown layouts/versions rather than applying guessed offsets or hooks.

## Architecture boundaries

- **Bootstrap / integration:** load BeMod in the Minecraft process and establish
  only verified, version-pinned host integration points.
- **Host adapter:** connect verified Minecraft-owned views, callbacks, and
  lifecycle events to BeMod without breaking gameplay input or rendering.
- **Core runtime:** own module registry, lifecycle, compatibility checks,
  permissions, logging, and stable APIs.
- **ModMenu / HUD:** present runtime state and user controls; never pretend a
  UI-only placeholder is an active mod.
- **Distribution tooling:** optional packaging, signing, installation, or update
  assistance. These are supporting workflows, not the core runtime.

## Acceptance gates

1. **Image load:** a BeMod marker is observed in the actual Minecraft process.
2. **Host attachment:** the overlay appears on the correct live Minecraft view.
3. **Input safety:** gameplay touch, gestures, rotation, and app lifecycle remain
   correct with the overlay collapsed and expanded.
4. **Verified callback:** one harmless callback is observed and logged without
   destabilizing the game.
5. **Runtime foundation:** module registration and lifecycle tests pass, with a
   real module loaded and unloaded in the target process.
6. **SDK proof:** a separately built sample module uses only the documented API.
7. **Compatibility:** each supported Minecraft build has its own evidence and
   regression checks.

A passing source build or CI job is not proof of any device/runtime gate.

## Current status (2027-01-02)

- The BeMod menu and UIKit overlay shell exist.
- The C bootstrap contains a version-pinned Objective-C controller hook attempt
  with bounded retry while runtime classes are unavailable.
- Static IPA metadata confirms the class chain
  `minecraftpeViewControllerImpl` -> `minecraftpeViewController` ->
  `minecraftpeViewControllerBase`. It does **not** yet prove that the base
  class ultimately derives from UIKit's `UIViewController`; its on-disk
  superclass field needs correct dyld chained-fixup interpretation.
- The current hook must therefore remain unverified until runtime hierarchy,
  selector/type encoding, view ownership, and touch behavior are confirmed.
- GitHub Actions run 121 (commit
  `dd2d1d5803994ffaff7554591623af148ad00a69`) passed Swift tests, the iOS
  ARM64 framework build/package, and read-only IPA preflight tests. Its artifact
  is a framework build only; it is not an injected, signed, installed, or
  runtime-tested Minecraft app.
- No native mod loader, stable mod ABI, SDK, voice chat, or optimization mod
  is currently claimed as implemented.

## Immediate engineering priority

Do not spend the next milestone reproducing launcher screens or adding
placeholder client features. Resolve the actual host integration safely:

1. Decode the target class's superclass reference using the executable's
   dyld chained-fixup metadata (read-only; no guessed pointer arithmetic).
2. Cross-check the runtime selector/type contract for
   `viewDidLayoutSubviews` and the exact target class.
3. Establish the active controller's actual view and lifecycle/teardown path.
4. Only after those are supported by evidence, run a controlled device test of
   the bootstrap marker and overlay attachment.
5. Keep native module runtime work behind the verified host integration gate.
