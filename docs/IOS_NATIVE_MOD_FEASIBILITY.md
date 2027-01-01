# iOS Bedrock Native MOD Feasibility Research

Date: 2027-01-01
Target under investigation: Minecraft Bedrock iOS 1.26.71 on iPhone 16e / iOS 27.2.1 (user-reported).
Status: desktop research and previously user-reported read-only IPA observations only. No IPA modification, signing, installation, or device runtime test was performed.

## Executive conclusion

A true Bedrock-native MOD framework is not an ordinary standalone iOS app feature. BeMod must execute in, or be called by, the Minecraft process to inspect or alter client-side game state, rendering, input, audio, and UI. A separate sandboxed BeMod app cannot simply attach to Minecraft's memory or inject a library.

The most plausible research direction is a **Minecraft-bundled integration host**: add a version-pinned BeMod bridge/loader to the Minecraft app bundle, then expose a narrow, stable MOD API to modules. This requires proving a legitimate and repeatable way for the modified Minecraft executable to call the host. Merely adding a .framework to Frameworks/ or re-signing an IPA does not create a call site or plugin loader.

A second, lower-risk direction is an interpreted runtime (for example, a WASM runtime embedded in the host) with a deliberately restricted host API. This can execute MOD logic as data without loading arbitrary native dylibs, but it still needs the Minecraft-side bridge and cannot automatically access private engine internals. It is a potential first runtime, not proof that all native-level features are achievable.

**Feasibility status:**
- Separate BeMod app freely injecting native code into stock Minecraft: not supported by normal iOS app sandbox/signing model.
- Modified Minecraft bundle with an embedded, pre-signed host and explicit call path: technically conceivable, but not yet proven for this Minecraft build and remains update-fragile.
- Dynamic third-party native MOD dylibs downloaded after install: blocked or heavily constrained by iOS code-signing/library-validation policy; do not design around unrestricted dlopen.
- Interpreted/WASM MODs inside an embedded host: plausible as a controlled runtime, contingent on a working game bridge and an appropriate runtime/API.
- Bedrock Script API/Add-ons: official supported customization surface, but does not satisfy the product definition of a true native Bedrock MOD framework by itself.

## 1A. New concrete precedent: HynisLoader (non-jailbroken injection path)

A public Bedrock iOS project, HynisLoader (https://github.com/HynisDev/HynisLoader), is important counter-evidence to an overly pessimistic reading of the platform constraints.

Its README describes:
- a Minecraft Bedrock iOS tweak that hooks `fopen()` to redirect RenderDragon renderer-file loading;
- a jailbreak tweak installation route;
- a separate non-jailbroken route: inject its `libhynisloader.dylib` into Minecraft using TrollFools or by modifying the IPA executable with sideloading tools, then install the modified/re-signed app.

This demonstrates that **Minecraft-side native code modification/injection can be achieved in at least some non-jailbroken iOS setups**. Therefore, the previous wording must not imply that non-jailbroken native integration is categorically impossible.

Important limits:
- HynisLoader's stated function is renderer/resource-file redirection, not a general-purpose MOD API, module manager, or arbitrary MOD runtime.
- Its README is a project claim; it does not prove compatibility with this user's exact iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71 combination.
- Its workflow still modifies and re-signs the Minecraft app. It does not remove code-signing requirements; rather, it uses a library injected before installation as part of the modified bundle.
- It does not establish that independently downloaded dylibs can be loaded after installation, nor that arbitrary third-party Team IDs can be loaded into the process.
- It does not grant BeMod access to the stock Minecraft container from a separate app.

Revised decision: treat **pre-install IPA injection into a modified Minecraft copy** as a serious candidate for BeMod's first native integration proof, alongside jailbreak-based research. Do not assume jailbreak is mandatory. Test only on a duplicate/test IPA, preserve the original, and verify each stage independently: injection, nested signing, installation, launch, shim initialization, then one harmless in-game hook. Check the project's license and code before reuse; do not assume compatibility or reuse rights from its existence alone.

## 1. Can iOS Minecraft receive a native MOD mechanism?

Minecraft Bedrock's client is native C++ code. Community native-modding references identify Clang/libc++ as the relevant compiler family for iOS targets, but compiler/ABI compatibility alone does not provide a loader, stable ABI, or supported hooks.

The target IPA observations recorded in PROJECT_MEMORY.md:
- App bundle: minecraftpe.app; executable: minecraftpe; bundle ID com.mojang.minecraftpe; version 1.26.71; minimum OS 14.0.
- Main executable is ARM64 Mach-O and links five embedded frameworks via @rpath.
- The five observed frameworks are ARM64 dynamic libraries.
- No public MOD/plugin loader or supported BeMod extension point has been established by those observations.
- Prior string scans did not find clear dlopen/dlsym/NSBundle loader strings. This is weak negative evidence only; it does not prove no indirect loading mechanism exists.
- IPA bytes have not been provided to this assistant; observations above came from user-run read-only a-Shell commands.

Implication: we cannot assume Minecraft already has a generic plugin interface. If none exists, BeMod needs a host call path. Candidate research tracks:
A. Find a real, existing, supported Minecraft extension entry point (not yet found).
B. Build a version-specific embedded host and prove a safe, minimal call path from Minecraft into it.
C. Evaluate an interpreted runtime behind that host for MOD logic.
Do not begin with broad binary patching or arbitrary runtime hooks. First prove a single harmless callback and a reproducible build/sign/launch path.

## 2. Minecraft ↔ BeMod connection architecture

Preferred conceptual architecture:

1. **Minecraft integration shim (in the Minecraft process):** a small, version-pinned native component called through an explicit integration point. It owns the game-thread boundary and translates verified game events/state into the public BeMod API.
2. **BeMod host/runtime:** owns module discovery, manifest validation, dependency resolution, capability permissions, lifecycle, settings schema, logging, and fault containment.
3. **MOD modules:** initially interpreted/sandboxed modules where practical; native modules only if the signing and loading model is proven and explicitly constrained.
4. **ModMenu UI:** displays actual runtime state reported by the host. It must never show an imported-but-not-running package as loaded.
5. **BeMod companion app (optional):** package authoring/import, update and settings tools. It cannot directly read Minecraft's private container or memory. Data transfer must use user-mediated Files/document-picker flows, or an explicitly entitled shared container if both binaries are under the same developer team (not assumed for the stock Minecraft app).

The integration shim must expose only verified capabilities. Example API areas, each individually gated:
- lifecycle: onLoad, onEnable, onDisable, onUnload (unload only if safe);
- game events: tick, player/world/session events;
- read-only player/world snapshots;
- controlled UI overlay registration;
- audio capture/playback and spatial audio;
- rendering hooks;
- input hooks;
- networking.
Do not claim a capability until a proof-of-concept demonstrates it on the exact game build.

A separate app and Minecraft do not automatically share files, memory, or IPC. Apple documents that apps are sandboxed and that App Groups require matching entitlements configured for apps from the same developer team. Since Minecraft is a third-party app, BeMod cannot assume it can add an App Group entitlement to the unmodified official app. User-mediated document import/export is the conservative transfer route until a bundled integration is proven.

## 3. iOS signing, sandbox, and executable-code constraints

Apple's platform security documentation establishes:
- iOS requires executable code to be signed with an Apple-issued certificate.
- Dynamic libraries linked into a process are subject to code-signature validation; Apple describes Team ID matching for app-embedded frameworks.
- iOS provisioning profiles constrain who may sign code, which apps may be signed, where/when they may run, and which entitlements they may have.
- App sandboxes isolate app containers. App Groups and their IPC/shared-container facilities require explicit entitlements and a common developer-team setup.
- Apple's App Store agreement generally disallows downloading/installing executable code, with limited rules for interpreted code; this is a distribution-policy constraint distinct from whether a local technical prototype can run.

Consequences for BeMod:
- SideStore installation does not grant unrestricted access to another process, private entitlements, JIT, debugger/task-port access, or arbitrary code injection.
- Re-signing a modified IPA is not proof that its new frameworks can be loaded. The host must contain a call path, nested code must be signed consistently, and iOS must accept the resulting app and libraries.
- A downloaded native dylib is not a safe baseline. It may fail signature/library validation and would create a serious security and update problem.
- Prefer modules as data interpreted by an embedded runtime. This still needs a defined host API and must not be presented as unrestricted native code.
- A companion app cannot directly browse Minecraft's app container. Use Files/document picker for explicit transfer, unless a shared entitlement is genuinely available in a custom bundled build.
- Do not assume macOS Hardened Runtime entitlements (such as allow-jit or disable-library-validation) are available to an ordinary iOS app. Apple's docs for similarly named entitlements are not evidence that iOS grants them.

This is a technical assessment, not legal advice. Distribution and Minecraft terms must be reviewed separately before public release.

## 4. MOD loading, disabling, and settings

Separate the package lifecycle from the runtime lifecycle:

- **Discovered:** manifest found.
- **Validated:** archive, hashes, ABI/API version, permissions, dependencies and entry point checked.
- **Installed:** copied atomically into BeMod-owned storage.
- **Enabled:** user intent recorded; dependencies satisfied.
- **Loaded:** runtime actually instantiated the module.
- **Running:** callbacks are registered and the module is active.
- **Failed / blocked:** explicit reason and diagnostics.

A ModMenu entry may say Running only after the host confirms successful initialization. Imported, installed, enabled, loaded and running are different states.

Recommended manifest/runtime contract:
- stable MOD identifier and semantic version;
- supported Minecraft build range;
- BeMod API version and runtime kind;
- entry point and module hash;
- declared capabilities and permission prompts;
- dependencies/conflicts;
- settings schema with validated defaults;
- lifecycle hooks and resource limits.

Enable/disable:
- Interpreted modules can usually be disabled by stopping callback dispatch and releasing host-owned resources.
- Unload is only supported if the runtime guarantees safe teardown. Native hooks, callbacks, audio/render resources and engine references may not be safely removable.
- For native modules, design "disable" as a cooperative inactive state; require Minecraft restart for full unload unless proven otherwise.
- Add watchdog/time budgets, memory limits where supported, exception boundaries, and fail-closed behavior. In-process native crashes can still crash Minecraft; a WASM/interpreted sandbox may improve isolation but does not eliminate host bugs.

Settings:
- MOD declares a typed schema (boolean, number/range, enum, string, keybind where supported).
- Host validates and stores settings in BeMod-owned persistent storage.
- Runtime receives settings changes through a controlled API.
- Settings must not be confused with game state; never fabricate unavailable telemetry.
- Use per-MOD versioned settings migrations and reset/export controls.

## 5. Four core questions — current answer

### Can we add a true native MOD mechanism?
Not through an ordinary separate app attaching to stock Minecraft. A modified/bundled Minecraft integration host is the leading hypothesis, but not proven. A native module loader and a stable game API still need a minimal end-to-end proof.

### How does Minecraft communicate with BeMod?
The reliable conceptual route is an in-process shim calling an embedded BeMod host. Companion-app communication is only for package/config transfer and must use documented user-mediated or explicitly entitled mechanisms. No cross-process memory access is assumed.

### What do signing and sandbox rules mean?
Every executable component must satisfy iOS signing rules. Sandbox isolation prevents BeMod from simply opening Minecraft's private files or memory. App Groups require matching entitlements; SideStore does not remove these constraints. Downloaded native code is not a viable default module format.

### How should modules load, stop and configure?
Use a host-controlled lifecycle and capability API. Distinguish installed/enabled/loaded/running. Prefer interpreted modules for a first runtime; cooperative disable first, full unload only where safe. Store typed settings separately and expose real runtime status to ModMenu.

## 6. Recommended staged proof plan

P0 — Establish integration feasibility (no patch yet)
- Preserve original IPA.
- Complete read-only inventory of executable, load commands, symbols/strings where useful, signatures, embedded frameworks and app metadata.
- Identify whether a documented call site or supported extension point exists.
- Decide what signing workflow is available for a user-owned test copy. Do not assume entitlement availability.
Exit: written evidence for a specific integration point, or a documented no-go for that route.

P1 — Minimal embedded-host proof
- Build a harmless native host component with one exported function and a visible/loggable version marker.
- Add a call from a controlled test host first; only then investigate the exact Minecraft integration.
- Prove nested code signing and launch on a test copy without altering the original.
Exit: modified app launches and calls the host once; no MOD execution yet.

P2 — Game bridge proof
- Expose one harmless, verified Minecraft event or read-only value.
- Confirm thread, lifetime and version assumptions.
Exit: repeatable in-game callback on Minecraft 1.26.71.

P3 — First module runtime
- Compare an embedded WASM/interpreter runtime with a statically bundled native module approach.
- Implement one toy MOD with load, enable, disable, settings and error reporting.
Exit: ModMenu status matches actual runtime state; test survives enable/disable cycles.

P4 — Real MODs
- Debug overlay after verified player/world APIs.
- Optimization only after render/tick profiling and safe hooks exist.
- Voice Chat only after microphone/audio APIs, session identity and Java Simple Voice Chat interoperability/gateway design are independently proven.

## 7. Risks and open questions

- No official Bedrock iOS native MOD API or generic client plugin loader has been established.
- The Minecraft executable is version-specific and may be stripped/obfuscated; private binary hooks can break on every update.
- We do not yet know whether a modified Minecraft app can be reliably packaged, signed and launched on the user's device with the intended host component.
- A new embedded host does not magically grant private iOS entitlements.
- App Store distribution may impose additional restrictions beyond a local SideStore experiment.
- A native module running in-process can crash or corrupt Minecraft. Full isolation is not available merely by using a manifest.
- Performance mods require measured access to the render/tick pipeline; no such access has been proven.
- Voice Chat requires working microphone/audio integration and separate protocol interoperability; it is not a first loader proof.

## Sources

- Apple Platform Security — mandatory code signing and dynamic-library validation: https://support.apple.com/guide/security-pdf/app-code-signing-process-sec7c917bf14/web
- Apple Developer — provisioning profile fundamentals: https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles
- Apple Developer — shared data and app sandbox/App Groups: https://developer.apple.com/documentation/technologyoverviews/shared-data
- Apple Developer — App Groups entitlement: https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.security.application-groups
- Apple Developer — App Store executable-code rules: https://developer.apple.com/support/terms/apple-developer-program-license-agreement/
- Microsoft Learn — Bedrock architecture, protocol instability and unsupported client/server protocol use: https://learn.microsoft.com/minecraft/creator/documents/moreinfosources?view=minecraft-bedrock-stable
- Microsoft Learn — Bedrock Script API on Dedicated Server (not a native client plugin API): https://learn.microsoft.com/en-us/minecraft/creator/documents/scriptingservers?view=minecraft-bedrock-stable
- Minecraft Help — Add-Ons are resource/behavior packs, distinct from Java Edition mods: https://help.minecraft.net/hc/en-us/articles/4409140076813
- Bedrock Native Modding community wiki — iOS compiler/STL guidance (community source, not an official Mojang API): https://bedrock-native-modding.github.io/wiki/tools/configuring-your-compiler.html

## Verification statement

This document records a desktop research assessment and historical user-reported read-only IPA observations. No code was added to the Minecraft IPA, no native loader was built, no IPA was re-signed, no SideStore install or launch was performed, and no in-game MOD was loaded. All implementation feasibility claims remain provisional until the proof-plan exit criteria are met.


## 1B. Source review: HynisLoader and HyniSign (2027-01-01)

Reviewed current public source files in HynisLoader and its HyniSign companion project, rather than relying only on README claims.

### What HynisLoader actually does

- Tweak.x declares a replacement for C fopen() and installs a fishhook rebinding in Logos %ctor using rebind_symbols.
- The hook checks paths containing data/renderer, resolves matching files from active global resource packs, and forwards either the replacement path or original path to the saved original fopen.
- It builds caches by scanning resource-pack directories / .zip / .mcpack archives and reading pack manifests. It does not expose a generic game-event callback API or a general module discovery/runtime lifecycle.
- libhynisloader.plist filters for bundle ID com.mojang.minecraftpe.
- The Theos Makefile targets arm64 / iOS 14.0 and builds a tweak from Tweak.x, fishhook.c, ZipHandler.m, and HyniSign sources.
- The source includes <substrate.h>, Logos %ctor, and its Debian control declares Depends: mobilesubstrate. This creates a packaging/runtime detail that must be reconciled with the README's non-jailbroken standalone-dylib instructions. Do not assume that a normal jailbreak .deb artifact can be injected unchanged into a jailed IPA. Inspect the exact release artifact, its linked dependencies, load commands, and any standalone build/signing adjustments before choosing it as a build template.
- The README describes non-jailbroken IPA injection and re-signing, but this source review alone does not verify the release artifact or the user's exact device/game combination.

### HyniSign companion findings

Reviewed vanhoof/HyniSign source and README:
- Its tweak rebinds Security.framework APIs imported by Minecraft / Xal (SecItemAdd, SecItemCopyMatching, SecItemUpdate, SecItemDelete, SecKeyCreateRandomKey, SecKeyGeneratePair) and strips the original kSecAttrAccessGroup attribute before forwarding.
- The stated purpose is to address a Keychain access-group entitlement mismatch after IPA re-signing, not to bypass signing or sandbox policy.
- Its README explicitly says it does not sign/install the IPA and does not bypass App Attest / DeviceCheck.
- Its published compatibility claim is tested on iPadOS 26.4.2 / Minecraft 1.26.13 / Sideloadly; this is not evidence of compatibility with this user's iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71.
- HyniSign's Makefile documents a standalone dylib build that removes CydiaSubstrate dependency and uses an @executable_path install name; its README describes injection at IPA patch time or sign time. This is a useful separate example of packaging/signing concerns being handled explicitly.
- HyniSign is MIT according to its README; HynisLoader's repository license must be reviewed independently before any code reuse. No source code was copied into BeMod.

### BeMod implications

1. The most reusable technical pattern is in-process symbol rebinding at a narrow, verified boundary, not HynisLoader's renderer-pack logic.
2. BeMod still needs a verified Minecraft call path into its own shim and then a deliberate game-facing API. fopen interception is not a substitute for tick/player/render/audio callbacks.
3. First inspect exact release dylib artifacts and dependency/load-command metadata, including whether a jailed build is substrate-free or carries a compatibility shim.
4. Keep the first proof deliberately small: an injected BeMod marker/log, then one harmless call through a verified Minecraft import boundary. Do not patch gameplay or assume generic hooks.
5. Treat HyniSign-style signing/keychain adaptation as a separate compatibility concern, not part of the BeMod module runtime. Any such adaptation needs a concrete observed failure and narrow justification.

Sources:
- https://github.com/HynisDev/HynisLoader
- https://github.com/HynisDev/HynisLoader/blob/main/Tweak.x
- https://github.com/HynisDev/HynisLoader/blob/main/Makefile
- https://github.com/HynisDev/HynisLoader/blob/main/control
- https://github.com/vanhoof/HyniSign
- https://github.com/vanhoof/HyniSign/blob/main/Tweak.x
- https://github.com/vanhoof/HyniSign/blob/main/README.md


## 1C. Exact HynisLoader 1.4.3 / HyniSign release review (2027-01-01)

The exact HynisLoader tag 1.4.3 was reviewed via GitHub source and release metadata.

- Latest release tag: 1.4.3 (published 2026-07-10).
- Published standalone asset: `libhynisloader.dylib`, 89,952 bytes, SHA-256 `93cd62db3f9afacbafd276879f8605645ec02eccd64bc237062ae283472f2c73`.
- ARM64 Debian package: `com.congcq.hynisloader_1.4.3_iphoneos-arm64.deb`, 13,940 bytes, SHA-256 `3494fbf40c62a1adf8772c09f85674032b38d77dd0d88e2956c0e98c240d6cb7`.
- The exact-tag `tests/check-build.sh` expects the built dylib to be arm64-only, use `@executable_path/libhynisloader.dylib`, link Apple frameworks plus libz, contain the fopen hook and HyniSign helper, and have no CydiaSubstrate linkage. These are intended build assertions, not independently verified properties of the release binary.
- The exact-tag Makefile compiles HyniSign source into HynisLoader. `Tweak.x` uses `%ctor` and fishhook to rebind `fopen`; it redirects RenderDragon renderer-file reads. This remains a narrow resource-file hook, not a generic Bedrock MOD API.
- The Debian `control` file separately declares `Depends: mobilesubstrate`. Do not conflate the jailbreak package dependency with the standalone dylib's load commands; the smoke test explicitly expects no CydiaSubstrate dependency in the dylib.
- HynisLoader's repository license is GPL-3.0. HyniSign states MIT for its own code, while fishhook is BSD-3-Clause. No code was copied into BeMod; any future reuse needs an explicit license review.
- Latest HyniSign release is v1.0.0 (2026-05-04), with a 72,112-byte `HyniSign.dylib` asset. Its Makefile produces an `@executable_path` install name and ad-hoc signed artifact for subsequent sideloader re-signing. Its CI builds on macOS and runs smoke/unit tests.
- HyniSign's documented test matrix remains iPadOS 26.4.2 / Minecraft 1.26.13 / Sideloadly, not the user's iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71. Its workflow does not establish that SideStore itself can inject dylibs.
- The release API exposes SHA-256 digests, but the dylib bytes were not downloaded or parsed in this review. Therefore actual Mach-O load commands, code signature, and runtime compatibility remain unverified.
- Revised assessment: a non-jailbroken pre-install injection route is a concrete candidate, with a public standalone artifact and explicit no-Substrate build checks. It is not yet a verified route on the user's device. The next gate is binary inspection, then an injection/signing workflow that the user can actually perform, followed by a harmless marker-only test.
- No BeMod build, IPA patch, re-sign, install, launch, or device test was performed.

References:
- https://github.com/HynisDev/HynisLoader/releases/tag/1.4.3
- https://github.com/HynisDev/HynisLoader/blob/1.4.3/Makefile
- https://github.com/HynisDev/HynisLoader/blob/1.4.3/Tweak.x
- https://github.com/HynisDev/HynisLoader/blob/1.4.3/tests/check-build.sh
- https://github.com/HynisDev/HynisLoader/blob/1.4.3/control
- https://github.com/HynisDev/HynisLoader/blob/1.4.3/LICENSE
- https://github.com/vanhoof/HyniSign/releases/tag/v1.0.0
- https://github.com/vanhoof/HyniSign/blob/main/Makefile
- https://github.com/vanhoof/HyniSign/blob/main/.github/workflows/ci.yml
- https://github.com/vanhoof/HyniSign/blob/main/README.md


## 2027-01-01 — iOS embedded-code and sideload signing research

### Platform rules confirmed from Apple documentation

- Apple documents that iOS supports third-party **frameworks** embedded at the top level of an app bundle, conventionally under `App.app/Frameworks/`.
- Apple explicitly states that iOS does **not** support third-party standalone dynamic libraries (the ordinary loose `.dylib` form), except Swift system libraries supplied by Xcode. This is an important distinction for HynisLoader's released loose dylib artifact: its Mach-O validity and ARM64 architecture do not establish that the artifact is a supported iOS bundle layout.
- iOS validates linked dynamic code at launch. Apple's platform security description says a third-party framework linked by an app must have a matching Team ID to the main executable (or be an Apple platform library). Re-signing a modified app and its nested framework under one development team is therefore a plausible route, but it does not prove the app will launch or that the loader will resolve the framework.
- Apple says nested executable code must be signed as nested code; framework signing and the outer app signature are separate steps. Do not add macOS-only Hardened Runtime entitlements such as disable-library-validation to an iOS design based on similarly named macOS docs.
- Apple's bundle guidance says the app bundle is read-only at runtime on iOS. MOD data/config must live in a writable app data location, not be written back into the signed app bundle after install.

### SideStore / SideSign findings

- SideStore's own project description says it re-signs sideloaded apps with the user's personal development certificate before installation. SideStore is an installation/signing route, not a jailbreak or process-attachment mechanism.
- SideSign (SideStore's signing library) documents support for recursively signing nested app extensions, plugins and embedded frameworks, as well as main executables and entitlements. This supports investigating a framework-based pre-install injection workflow.
- These project descriptions do **not** prove that the current SideStore UI accepts an arbitrarily modified Minecraft IPA, preserves a newly inserted framework/load command correctly, or can sign every relevant nested component in this exact IPA. Those exact behaviors remain to be tested or verified in source.

### Encryption is a separate hard gate

- OWASP MASTG's non-jailbroken dynamic-analysis guidance says patch-and-repackage injection can work on a non-jailbroken device, but an App Store-derived executable must first be decrypted; it notes temporary jailbreak access is required to decrypt an App Store binary. A pre-decrypted IPA from another legitimate development/source route avoids that particular decryption step.
- The user's IPA source and actual FairPlay encryption state have not yet been established. The existing ZIP/Info.plist/Mach-O observations do not establish decryption. We must inspect the Mach-O encryption load command and `cryptid` read-only before deciding whether the current IPA is patchable.

### Revised technical assessment

A non-jailbroken, pre-install integration remains a credible research path, but the supported layout to investigate is **an embedded iOS framework**, not a loose standalone dylib. A modified main executable must contain a valid dependency/load path to that framework (or another proven explicit call mechanism); merely copying a framework into the bundle is insufficient. The framework and executable must be signed compatibly, and the original IPA must remain untouched.

The next concrete gates, in order:
1. Read-only inspect the user's IPA main executable for `LC_ENCRYPTION_INFO` / `LC_ENCRYPTION_INFO_64` and `cryptid`; record whether the executable is encrypted. Do not modify it.
2. Read-only inspect the Mach-O header/load-command area for available header padding and existing framework load paths; no patching yet.
3. Build a tiny original iOS framework and a controlled test app, verify nested signing and load-at-launch on the user's iPhone/iOS version through a supported signing route.
4. Only after that controlled test succeeds, evaluate a duplicate Minecraft IPA and a harmless marker-only shim.

### Sources reviewed

- Apple, Placing Content in a Bundle: https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle
- Apple Platform Security, App code signing process: https://support.apple.com/guide/security-pdf/app-code-signing-process-sec7c917bf14/web
- Apple, Embedding nonstandard code structures in a bundle: https://developer.apple.com/documentation/xcode/embedding-nonstandard-code-structures-in-a-bundle
- SideStore project: https://git.sidestore.io/SideStore/SideStore
- SideSign project: https://github.com/SideStore/SideSign
- OWASP MASTG, Dynamic Analysis on Non-Jailbroken Devices: https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0146/
- OWASP MASTG, Injecting Libraries into an IPA Manually: https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0091/

Status: desktop documentation research only. The user's Minecraft IPA has not yet been checked for cryptid in this session. No framework has been built; no IPA has been modified, signed, installed, launched, or tested.
