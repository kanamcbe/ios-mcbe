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
- Added ZIP central-directory inspection before extraction, including path traversal,
  absolute path, duplicate path, encrypted entry, symlink, unsupported compression,
  entry count, archive size, expanded size, and compression-ratio checks.
- Added eight archive-inspection tests.
- Added a macOS GitHub Actions workflow to run `swift test`.

### Verification status
- GitHub branch creation: successful.
- GitHub file writes: successful.
- Local Swift 6.2.1 / Linux validation: **passed**; the current manifest and ZIP-inspector core plus 15 XCTest cases were compiled and run in an isolated Swift package. Result: 15 tests, 0 failures. This validates the core logic on Linux, not an Apple-platform build. The test sources were recreated from the branch contents in the isolated package.
- GitHub Actions: two attempts ended `cancelled` before exposing any step logs; the workflow is active, but no CI pass is claimed.
- IPA integration: not run.
- iPhone installation / startup: not run.
- In-game behavior: not tested.

### Important scope note
The manifest's `ModKind` values are package declarations only. No native, WASM,
Java, Bedrock add-on, or other payload runtime is implemented by this milestone.
The architecture document records why those formats need separate adapters.

### Next step
Next: add a controlled extraction/staging layer that rechecks local ZIP headers and writes only validated files into an app-owned staging directory. Do not treat archive metadata inspection as extraction or installation. Continue investigating GitHub Actions cancellation; do not claim IPA or iPhone validation.


## 2027-01-01 — Persistent handoff and a-Shell integration planning

- Added `docs/PROJECT_MEMORY.md` as the durable project handoff covering goals,
  device/tool constraints, verified IPA observations, a-Shell inspection workflow,
  signing caveats, current blockers, and milestone reporting requirements.
- Updated README to point to the handoff.
- Confirmed the repository's active branch and latest commits through GitHub.
- A separate memo repository was not created because the connected GitHub actions
  available in this session do not expose repository creation. The handoff is kept
  inside the implementation repository instead, so it is versioned alongside code.
- No local IPA bytes were available to this session; no IPA integration or signing
  was performed during this documentation step.


## 2027-01-01 — Read-only inspection of user's Minecraft IPA

- User confirmed the IPA in `~/Documents`: `Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa` (674M).
- User ran a Python `zipfile` + `plistlib` read-only inspection in a-Shell.
- Observed app bundle: `minecraftpe.app`; executable: `minecraftpe`; bundle ID:
  `com.mojang.minecraftpe`; app version: `1.26.71`; minimum OS: `14.0`.
- Observed embedded frameworks: `xsapi-c.framework`, `MinecraftSwift.framework`,
  `PlayFabMultiplayerFramework_iOS.framework`, `Xal.framework`, and
  `HttpClient.framework`.
- No IPA bytes were uploaded to the assistant; no extraction, binary inspection,
  modification, signing, repackaging, SideStore install, or device launch occurred.
- Full exact command and output are preserved in `docs/PROJECT_MEMORY.md`.
- Next: read-only inspection of framework metadata and Mach-O architecture/load
  commands using tools available in a-Shell; preserve the original IPA.


## 2027-01-01 — Framework metadata and Mach-O magic inspection

- User ran a second read-only Python ZIP/Info.plist inspection in a-Shell.
- Observed one loose dynamic library: `libswift_Concurrency.dylib`.
- Captured bundle identifiers, executable names, minimum OS versions, and SDK
  metadata for all five embedded frameworks:
  - HttpClient: `com.microsoft.libhttpclient`, min iOS 14.0.
  - MinecraftSwift: `com.mojang.minecraftpe.minecraftswift`, min iOS 14.0.
  - PlayFabMultiplayerFramework_iOS: `Microsoft.PlayFabMultiplayer`, min iOS 12.0,
    iPhoneOS 17.5 / Xcode 15.4 metadata.
  - Xal: `com.microsoft.Xal`, min iOS 11.0, iPhoneOS 26.2 / Xcode 26.3 metadata.
  - xsapi-c: `com.microsoft.xsapi-c`, min iOS 12.0, iPhoneOS 26.2 / Xcode 26.3 metadata.
- The first four bytes of the app executable and five framework executables were
  all `cffaedfe`, consistent with 64-bit Mach-O magic. This does not identify
  CPU architecture slices or validate dependencies/signatures.
- Full output and exact command were added to PROJECT_MEMORY.md.
- No IPA modifications, framework injection, signing, repackaging, installation,
  or launch were performed.
- Next: inspect Mach-O architecture/load commands and signature metadata with
  available a-Shell tooling, then select a safe integration strategy.


## 2027-01-01 — a-Shell Mach-O tooling check

- User attempted `which otool`, `which llvm-objdump`, and `which file`; a-Shell reported `which: command not found`. This only confirms the `which` utility is missing, not necessarily the queried tools.
- Python `importlib.util.find_spec('lief')` returned `False`; `lief` is not installed.
- No package was installed and the IPA was not modified.
- Next: parse Mach-O 64-bit headers/load commands using Python standard library directly from the IPA ZIP.


## 2027-01-01 — Main executable Mach-O header check

- User ran a one-line Python command in a-Shell against the IPA's main executable.
- Observed CPU type `0x100000c` (ARM64), file type `2` (MH_EXECUTE), and 52 load commands.
- Python `shutil.which` returned `None` for `otool`, `llvm-objdump`, and `file`.
- Main executable size: 312,005,344 bytes.
- This did not yet parse individual load commands or framework architectures.
- IPA remains untouched; no extraction, modification, signing, repackaging, installation, or launch.
- Exact command/output and caveats recorded in PROJECT_MEMORY.md.
- Next: parse load commands with Python standard library.

## 2027-01-01 — Main executable load commands

- User ran a Python standard-library Mach-O load-command parser against the Minecraft main executable.
- Confirmed iOS build platform, minimum OS iOS 14.0, SDK iOS 26.0.
- Confirmed `@executable_path/Frameworks` rpath.
- Confirmed main executable links the five embedded frameworks using @rpath: PlayFabMultiplayerFramework_iOS, HttpClient, xsapi-c, Xal, MinecraftSwift.
- Also listed system dependencies including UIKit, Foundation, Metal, WebKit, AVFoundation, OpenGLES and others; GameController, UserNotifications, AppTrackingTransparency were weak-linked.
- Found code-signature blob range: offset 309,586,368, size 2,418,976 bytes. This is presence metadata only, not cryptographic signature validation.
- No IPA modification, signing, repackaging, install, or launch occurred.
- Full output is retained in PROJECT_MEMORY.md.
- Next: inspect each embedded framework's Mach-O header and load commands.

## 2027-01-01 — Embedded framework Mach-O inspection

- User ran a read-only Python Mach-O parser against the five embedded framework binaries.
- All five are ARM64 (`0x100000c`) and MH_DYLIB (file type 6).
- Captured each framework's load-command count, dependencies, rpaths, and code-signature data range.
- Important dependency edges: Xal loads HttpClient; xsapi-c loads Xal and HttpClient; MinecraftSwift weak-links the app's `libswift_Concurrency.dylib`.
- Signature command ranges exist, but no cryptographic signature validation was performed.
- Full per-framework details are in PROJECT_MEMORY.md.
- No IPA changes, signing, packaging, install, or launch.
- Next: inspect app metadata/resources and available extension/plugin integration points read-only; do not patch the executable without a viable hook.

## 2027-01-01 — Info.plist integration-point inspection

- User inspected the original IPA's app Info.plist and ZIP member names.
- URL schemes: Facebook-style app scheme, `minecraft`, and XAL authentication scheme `ms-xal-000000004c17c01a`.
- Registered document types: `.mcworld`, `.mcpack`, `.mctemplate`, `.mcaddon` via their UTIs.
- No app-group key, Extension-named Info.plist key, embedded.mobileprovision archive member, .appex bundle, or .plugin bundle found.
- This confirms Bedrock document import declarations, not a generic plugin loader.
- No IPA mutation/sign/install/launch.
- Next targeted read-only clue search: main executable printable strings for dynamic-loading and plugin-related terms.

## 2027-01-01 — Main executable string clue scan

- User scanned printable strings in the original main executable for dynamic-loading and plugin terms.
- No clear `dlopen`, `dlsym`, `NSBundle`, or `loadAndReturnError` strings appeared.
- Broad `mod` matches were mostly unrelated model/module/Modulus/graphics mode/V8 internals; these are false positives for native mod loading.
- This is weak negative evidence only, not proof the APIs are absent; stripped/indirect references may not appear as strings.
- V8 JS/Wasm module support is not native iOS plugin support.
- No IPA mutation/sign/install/launch.
- Stop broad string scans. Next work should focus on a concrete supported Bedrock pack integration path or a controlled app-code hook, not speculative binary patching.

## 2027-01-01 — Architecture decision: create our own connection point

- User raised the key architectural possibility: we may need to create our own Minecraft↔BeMod connection point rather than search indefinitely for a pre-existing generic plugin loader.
- Agreed: BeMod requires an entry-point/loader, a stable bridge API, and separate MOD runtime adapters. Merely adding a framework does not make Minecraft call it.
- First investigate a low-risk Bedrock Script API + resource-pack UI proof of concept for the exact target version. This can validate supported pack/script hooks, but cannot provide arbitrary native code or unrestricted filesystem access.
- If supported pack UI cannot provide the requested persistent top-corner buttons or manager behavior, consider a native app-level hook only after feasibility research; no Minecraft source is available, and binary patching is high-risk/update-fragile.
- Keep Java Simple Voice Chat as a later, separate compatibility project; a Java JAR cannot simply be loaded by Bedrock iOS.
- No IPA modification, signing, install, or launch. Continue one-feature-at-a-time with verification after each stage.

## 2027-01-01 — Stable item-use trigger candidate identified

- Targeted official Microsoft Learn search found stable `world.afterEvents.itemUse`, which fires when a player successfully uses an item.
- This provides a better candidate than pre-release chat-send hooks for a dedicated BeMod controller item. The controller can dispatch to Debug visibility toggle or ModMenu form.
- Avoid ordinary-item hijacking; define a dedicated controller item and validate its custom-item definition, event payload, and iOS touch interaction.
- Current server module docs list stable 2.11.0 as available by Minecraft 1.26.60; 1.26.71 is newer, but actual iOS pack load remains untested.
- No code, pack, IPA modification, signing, installation, or in-game test yet.
- Next: inspect exact event payload/custom-item requirements, implement minimal behavior pack, validate syntax, then ask user to import and test one step at a time.


## 2027-01-01 — Product definition corrected: native Bedrock MOD framework

- User clarified that BeMod must be a genuine Bedrock iOS MOD framework, not a resource-pack/behavior-pack manager.
- Explicit target examples: a Bedrock-native Simple Voice Chat-like MOD and performance/optimization MODs, plus other game-function MODs. The voice feature is to be implemented for Bedrock; simply loading the Java Simple Voice Chat JAR is not the goal or a sufficient solution.
- Java Edition JAR compatibility remains a separate desired runtime. Keep Bedrock-native MODs, Java compatibility, and Bedrock add-on/pack support as distinct categories.
- ModMenu must manage actual runtime MODs, including configuration and enable/disable where lifecycle permits.
- Pack/Script API prototypes may be used for narrow experiments only; they do not satisfy the target framework by themselves.
- Revisit architecture around a real Minecraft↔BeMod native integration point, bridge/API, MOD ABI/runtime, lifecycle, permissions, and manager. Research iOS signing/loading constraints before implementation claims.
- No code, IPA patch, signing, installation, or in-game verification was performed in this milestone.
- Next: feasibility assessment for a native Bedrock integration point and smallest native MOD proof of concept; separately scope voice-chat networking/audio and optimization hooks.


## 2027-01-01 — BeMod Voice Chat must interoperate with Java Simple Voice Chat

- User clarified that Bedrock-native BeMod Voice Chat must communicate with existing Java Edition Simple Voice Chat users in both directions.
- Required: Bedrock-to-Java transmit, Java-to-Bedrock receive, proximity audio, mute/deafen, and per-player volume.
- Official SVC FAQ says the existing mod does not support Bedrock; voice uses a separate UDP setup (default commonly 24454). This is a protocol/client interoperability task, not a simple Bedrock add-on.
- Evaluate both a native SVC-compatible client adapter and a server-side gateway. Sonus advertises SVC protocol support plus a WebRTC browser frontend; determine whether its supported WebRTC interface can be used from iOS BeMod without requiring Java users to change clients.
- SVC project listing reports ARR; do not copy/repackage its code without permission. Protocol compatibility and code reuse are separate issues.
- No voice feature implementation or interoperability test has occurred.
- Sources: https://dev.modrepo.de/minecraft/voicechat/faq ; https://dev.modrepo.de/minecraft/voicechat/wiki/server_setup ; https://modrinth.com/mod/simple-voice-chat ; https://github.com/MinceraftMC/Sonus


## 2027-01-01 — iOS native Bedrock MOD feasibility research

- Added `docs/IOS_NATIVE_MOD_FEASIBILITY.md` covering the four requested areas: native MOD feasibility, Minecraft↔BeMod integration, iOS signing/sandbox constraints, and module load/disable/settings lifecycle.
- Updated `docs/ARCHITECTURE.md` to make the product definition explicit: BeMod is a genuine Bedrock iOS MOD framework, not merely an Add-On/resource-pack manager.
- Main technical conclusion: a separate sandboxed BeMod app cannot simply inject into or access stock Minecraft's process. The leading hypothesis is an embedded, version-pinned Minecraft-side integration shim that calls a BeMod host. This call path is not yet proven.
- An embedded interpreted/WASM runtime is a candidate for user modules, but it still depends on a working game bridge and limited host API. Downloaded native dylibs are not the default plan because iOS code-signing/library-validation rules constrain executable loading.
- Clarified lifecycle states: discovered, validated, installed, enabled, loaded, running, failed/blocked. ModMenu must reflect real host state. Native unload/hot-disable is not promised; restart may be required.
- Sources reviewed: Apple Platform Security (code signing and dynamic libraries), Apple shared-data/App Groups documentation, Apple provisioning-profile and App Store executable-code rules, Microsoft Bedrock documentation, and community iOS native Bedrock compiler guidance.
- This is desktop research plus historical user-reported read-only IPA observations. No new IPA inspection was performed in this step. No source code for a loader was written; no IPA was patched, re-signed, installed or launched; no in-game test occurred.
- Next proof sequence: identify a concrete call path → prove a harmless embedded host call → prove one verified game callback → implement one toy module lifecycle → connect ModMenu.
- Research commit: `87c96efd9ac63fb7a892bb6058f7b2b3ba8c83ee`
- Architecture commit: `ceb7f38d055d501e83f15a6c996135e4b552e7c7`


## 2027-01-01 — Important feasibility correction: non-jailbroken Minecraft injection precedent

- Follow-up research found HynisLoader (https://github.com/HynisDev/HynisLoader), a public Minecraft Bedrock iOS project.
- Its README documents both a jailbreak tweak route and a non-jailbroken route that injects a dylib into Minecraft before installation (TrollFools or modified IPA + sideload/re-sign).
- This is concrete evidence that native Minecraft-side modification is not categorically impossible on every non-jailbroken iOS setup. It corrects any overly broad interpretation of the earlier sandbox/signing discussion.
- Scope is limited: HynisLoader redirects RenderDragon renderer-file loading; it is not a general MOD loader and does not prove arbitrary module loading, post-install dylib downloads, or compatibility with iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71.
- Updated `docs/IOS_NATIVE_MOD_FEASIBILITY.md` to include this precedent and make pre-install IPA injection a serious candidate for BeMod's first integration proof.
- New research commit: `4a4e41ae7f82456374fb47f67830622c60ee4c08`
- No IPA was modified or installed in this step; no device test was performed.


## 2027-01-01 — Source-level review of HynisLoader / HyniSign

- Retrieved and reviewed HynisLoader Tweak.x, Makefile, libhynisloader.plist, ZipHandler.m/.h, control, and README from its public main branch.
- Confirmed HynisLoader's actual core mechanism: Logos %ctor installs a fishhook rebinding for fopen(). The hook redirects selected RenderDragon data/renderer file reads to matching files in active global resource packs. Pack lookup scans manifests and directory / ZIP / MCPACK content and caches results.
- Confirmed this is a narrow file-I/O interception feature. It does not provide a generic Bedrock game-event API, MOD ABI, arbitrary module loader, or ModMenu lifecycle.
- Important unresolved packaging detail: source Tweak.x includes <substrate.h>, uses Logos %ctor, Theos tweak.mk, and Debian control declares Depends: mobilesubstrate. The README separately documents non-jailbroken dylib injection. Before using its release as a jailed template, inspect the exact release artifact's dependencies/load commands and determine how the standalone build handles Substrate. Do not assume the jailbreak package and sideload dylib are interchangeable.
- Reviewed HyniSign companion source (vanhoof/HyniSign). It uses fishhook to rebind selected Security.framework calls and remove the original kSecAttrAccessGroup from keychain queries/attributes, addressing a re-signing entitlement mismatch. Its README explicitly says it does not sign/install the IPA or bypass App Attest / DeviceCheck.
- HyniSign documents an @executable_path standalone dylib build and injection during IPA patching or signing. Its stated test matrix is iPadOS 26.4.2 / Minecraft 1.26.13 / Sideloadly, not this user's iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71.
- BeMod takeaway: study symbol rebinding as a possible narrow in-process hook technique, but build our own minimal shim and verified game bridge. Renderer fopen hook does not prove access to tick/player/render/audio APIs. HyniSign's keychain adaptation is a separate, failure-driven compatibility topic.
- No source code was copied. No IPA was modified, built, re-signed, installed, or launched; no device test was performed.
- Sources: https://github.com/HynisDev/HynisLoader ; https://github.com/vanhoof/HyniSign


## 2027-01-01 — HynisLoader 1.4.3 release-artifact and jailed-build review

- Queried the GitHub Releases API for the latest HynisLoader release. Latest tag: `1.4.3`, published 2026-07-10.
- Release assets:
  - `libhynisloader.dylib`, 89,952 bytes; published asset SHA-256 digest: `93cd62db3f9afacbafd276879f8605645ec02eccd64bc237062ae283472f2c73`.
  - `com.congcq.hynisloader_1.4.3_iphoneos-arm64.deb`, 13,940 bytes; digest: `3494fbf40c62a1adf8772c09f85674032b38d77dd0d88e2956c0e98c240d6cb7`.
  - An additional armv7 .deb is published; it is not the target architecture for the user's ARM64 iPhone.
- Retrieved the exact tag 1.4.3 source files, not just the README: `Makefile`, `Tweak.x`, `control`, `tests/check-build.sh`, and `LICENSE`.
- The tag's build smoke test is explicitly designed to check that the resulting dylib is ARM64-only, has install name `@executable_path/libhynisloader.dylib`, links expected Apple frameworks and libz, has **no CydiaSubstrate dependency**, and contains the fopen hook and bundled HyniSign helper symbols. This is source-level evidence of an intended jailed/sideload-ready artifact workflow; the script itself was not run here and its assertions do not independently verify the released binary.
- The tag's Theos Makefile compiles `Tweak.x`, `fishhook.c`, `ZipHandler.m`, `HyniSign/Tweak.x`, and `HyniSign/access_group.c`. The constructor `%ctor` initializes caches, installs fishhook rebinding for `fopen`, and schedules the loading banner. The hook remains renderer-file redirection, not a generic MOD callback API.
- Important distinction: Debian `control` declares `Depends: mobilesubstrate` for the jailbreak .deb package. The dylib smoke test separately asserts that the dylib itself must not link CydiaSubstrate because that framework is absent on stock iOS. Therefore do not treat the .deb package dependency as proof that the standalone dylib necessarily has the same runtime dependency; inspect the actual dylib load commands before use.
- The HynisLoader repository's LICENSE is GNU GPL v3. Do not copy or adapt its code into BeMod without a deliberate GPL compliance/licensing decision. The HyniSign project states MIT for its own code; fishhook is separately BSD-3-Clause. Keep each license boundary distinct.
- Latest HyniSign release API result: tag `v1.0.0`, published 2026-05-04; asset `HyniSign.dylib`, 72,112 bytes, digest `7d2f2b35836f84f5c9dbd47a508f4f20e8cf388fb1fe20426f28773bc58ee77f`.
- HyniSign Makefile documents a sideload-ready output with install name `@executable_path/HyniSign.dylib` and ad-hoc signature before the sideloader re-signs it. Its CI workflow builds on macOS, runs build smoke tests and unit tests, then publishes the dylib for version tags.
- HyniSign README's concrete compatibility test is iPadOS 26.4.2 / Minecraft 1.26.13 / Sideloadly. It describes adding both dylibs before or during IPA signing. This is not a test of iPhone 16e / iOS 27.2.1 / Minecraft 1.26.71, and it does not establish SideStore's ability to inject dylibs itself.
- **Important correction to the previous source-review note:** the source's Debian control file does declare mobilesubstrate, but the exact-tag smoke-test source explicitly expects a standalone dylib with no CydiaSubstrate linkage. The earlier warning was valid as a reason to inspect the artifact, but should not be interpreted as proof that the released jailed dylib cannot work.
- Artifact limitation: the GitHub release metadata and checksums were inspected, but the binary asset itself was not downloaded or parsed in this session. No claim is made about the actual binary's Mach-O load commands, signature, or successful runtime loading.
- No source was copied into BeMod. No build was run. The user's Minecraft IPA was not modified, re-signed, installed, or launched. No iPhone or in-game test occurred.
- Next: obtain and inspect the actual `libhynisloader.dylib` release bytes (architecture, LC_ID_DYLIB, LC_LOAD_DYLIB, symbol table, code-signature state); if that cannot be done from the current toolchain, ask the user to run a read-only inspection command on a locally downloaded artifact. Then compare the injection method supported by the user's available signing app; do not assume SideStore provides an injection stage.
- Sources: https://github.com/HynisDev/HynisLoader/releases/tag/1.4.3 ; https://github.com/HynisDev/HynisLoader/blob/1.4.3/Makefile ; https://github.com/HynisDev/HynisLoader/blob/1.4.3/tests/check-build.sh ; https://github.com/HynisDev/HynisLoader/blob/1.4.3/Tweak.x ; https://github.com/HynisDev/HynisLoader/blob/1.4.3/control ; https://github.com/HynisDev/HynisLoader/blob/1.4.3/LICENSE ; https://github.com/vanhoof/HyniSign/releases/tag/v1.0.0 ; https://github.com/vanhoof/HyniSign/blob/main/Makefile ; https://github.com/vanhoof/HyniSign/blob/main/.github/workflows/ci.yml ; https://github.com/vanhoof/HyniSign/blob/main/README.md


## 2027-01-01 — HynisLoader 1.4.3 binary retrieval checkpoint

- Re-queried the exact GitHub release API for tag 1.4.3 and independently confirmed the published libhynisloader.dylib asset metadata: 89,952 bytes; SHA-256 93cd62db3f9afacbafd276879f8605645ec02eccd64bc237062ae283472f2c73; published 2026-07-10.
- Confirmed the same release contains separate arm64 and arm (32-bit) Debian packages. The existence of the arm64 .deb must not be confused with proof that the standalone dylib's Mach-O metadata has been inspected.
- Attempted to retrieve the raw dylib through the available GitHub/web retrieval paths in this session. The GitHub connector can fetch UTF-8 repository text and release metadata but not binary asset bytes; the web open path did not expose the binary. Therefore no local file, otool, llvm-objdump, nm, or Mach-O parser result is claimed.
- The asset digest and size are release metadata, not a substitute for independently hashing and parsing the downloaded bytes.
- Next: obtain the exact release asset on the user's a-Shell device (or another environment with a working binary download path), verify SHA-256 against the release digest, then perform read-only Mach-O inspection: file type/architecture, platform/minimum OS, LC_LOAD_DYLIB dependencies, LC_ID_DYLIB install name, rpaths, and code-signature presence. Do not inject it into the user's IPA yet.
- No BeMod code/build, IPA modification, re-signing, installation, launch, or device test occurred.


## 2027-01-01 — HynisLoader 1.4.3 standalone dylib inspected on user's a-Shell

- User downloaded the official release asset to `~/Documents/libhynisloader.dylib` using Python 3.13.1 because `curl` is unavailable in the user's a-Shell environment.
- Observed file size: 89,952 bytes. User-computed SHA-256: `93cd62db3f9afacbafd276879f8605645ec02eccd64bc237062ae283472f2c73`, exactly matching the published release digest.
- Read-only Python Mach-O header inspection: magic `0xfeedfacf` (64-bit Mach-O), CPU type `16777228` (ARM64), subtype 0, file type 6 (MH_DYLIB), 28 load commands.
- Parsed load commands: install name `@rpath/libhynisloader.dylib`; iOS build-version command indicates platform iOS, minimum OS 14.0, SDK 16.5; dependencies include libobjc, Foundation, CoreFoundation, UIKit, libSystem, CoreGraphics, QuartzCore, Security, and libz.1.
- RPATHs observed: `/var/jb/Library/Frameworks`, `/var/jb/usr/lib`, `@loader_path/.jbroot/Library/Frameworks`, and `@loader_path/.jbroot/usr/lib`. These paths are jailbreak/rootless-oriented clues and raise a compatibility question for stock/non-jailbroken execution; they do not alone prove the dylib cannot run in a jailed/sideloaded configuration. Resolve actual load behavior and the release build's intended route before relying on it.
- LC_CODE_SIGNATURE command is present with data offset 88,864 and size 1,088. This proves only that a signature blob is referenced; it does not validate the signature or establish acceptance after IPA re-signing.
- The user's first attempted multi-line parser failed due to shell quoting/indentation. A corrected one-line Python exec parser succeeded. The first subsequent diagnostic command printed only the first load command because its loop expression was incorrectly constructed; do not treat that output as a complete scan.
- BeMod decision: HynisLoader remains a narrow renderer-file hook precedent, not BeMod's loader or runtime. Study the injection/bridging concept, but design and verify BeMod's own minimal Minecraft-side shim and game bridge. Keep the target unchanged: a genuine native Bedrock iOS MOD framework with a real ModMenu; Java SVC compatibility remains a separate later track.
- No source code was copied. No build was run. No Minecraft IPA was modified, injected, re-signed, installed, or launched. No iPhone runtime or in-game test occurred.
- Next: stop inspecting HynisLoader as if it were the product. Decide and document the smallest BeMod integration proof: a version-pinned embedded shim that emits a verifiable marker/log in the Minecraft process, followed by one harmless confirmed game callback. Before any IPA modification, establish the actual injection/re-signing workflow and preserve the original IPA.


## 2027-01-01 — iOS framework loading / SideStore signing research

Research established a critical format distinction: Apple supports third-party frameworks embedded at the top level of an iOS app bundle, but explicitly does not support ordinary standalone third-party `.dylib` files on iOS. Therefore HynisLoader's released loose `.dylib` is not automatically suitable for stock iOS just because it is a valid ARM64 Mach-O. BeMod should investigate an iOS framework bundle and a valid main-executable dependency/call path instead.

Apple's platform security documentation requires valid code signatures and describes Team ID matching for app-linked third-party dynamic code. SideStore re-signs sideloaded apps with the user's development certificate; SideSign documents recursive signing for embedded frameworks and nested code. This makes a modified-and-resigned app a plausible experiment, but SideStore's existence is not proof that this particular modified Minecraft IPA will install or launch.

A separate blocker is FairPlay encryption. OWASP's non-jailbroken injection guidance says App Store-derived executables need to be decrypted before patch/repackage injection; its guidance identifies temporary jailbreak access as the decryption route for App Store binaries. We do not yet know whether the user's externally sourced IPA is encrypted. Its current Mach-O observations did not inspect `LC_ENCRYPTION_INFO_64.cryptid`.

Next exact step: read-only inspect the user's IPA main executable for encryption metadata, then inspect load-command/header padding. No IPA changes until these facts are known. Preserve the original IPA and perform any later signing test first with a tiny controlled app/framework, not Minecraft.

Sources: Apple bundle placement (https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle); Apple Platform Security (https://support.apple.com/guide/security-pdf/app-code-signing-process-sec7c917bf14/web); SideStore (https://git.sidestore.io/SideStore/SideStore); SideSign (https://github.com/SideStore/SideSign); OWASP non-jailbroken analysis (https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0146/); OWASP IPA injection (https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0091/).

Status: research only; no build, patch, signing, installation, launch, or device runtime test.


## 2027-01-01 — Minecraft 1.26.71 Objective-C metadata and chained-fixups investigation

Read-only analysis continued in the user's a-Shell against the original IPA. No executable or IPA bytes were changed.

### Objective-C class names and selector strings

- Extracted 246 NUL-delimited strings from the main executable's `__objc_classname` section.
- Relevant names include `BedrockExtensions`, `ApplicationInit_Apple`, `minecraftpeViewControllerImpl`, `minecraftpeAppDelegate`, `GameControllerHandler_apple`, and `KeyboardAndMouseHandler_apple`.
- Scanned `__objc_methname` strings; 297 strings matched broad terms such as bedrock, extension, init, game, minecraft, load, plugin, or mod.
- Interesting strings include `getMinecraftGame`, `mCreateGame`, `onAppInit`, `mApplicationInit`, `customExtensions`, `getCustomExtensions`, and `hasCustomExtensions`.
- These are string-table clues only. The scan includes method names, ivar/property names, and unrelated SDK strings. It does not prove that `BedrockExtensions` is a public MOD API or that any method is safely callable from an injected module.
- Exact class-name occurrence scan found `BedrockExtensions` once, at file offset `0x10e662c5`, within `__objc_classname`.

### Objective-C class list

- Parsed the main executable's `LC_SEGMENT_64` section metadata.
- `__DATA_CONST,__objc_classlist`: VM address `0x112116918`, size `0x570` (1,392 bytes), file offset `0x12116918`.
- The section contains 174 64-bit entries by size. Raw first 96 bytes were captured; values are not yet resolved to class structures because dyld chained fixups must be applied correctly.
- Do not treat raw classlist words as direct file offsets or ordinary pointers.

### Main executable chained fixups

- `LC_DYLD_CHAINED_FIXUPS`: file offset `0x122c4000`, size 699,328 bytes.
- Fixups header reports 5 segment-start entries.
- Segment 2: pointer format 2 (`DYLD_CHAINED_PTR_64`), page size 16,384, segment offset `0x11994000`, page count 481.
- Segment 3: pointer format 2, page size 16,384, segment offset `0x12118000`, page count 107.
- Segment 2 page-start array was read. First 40 raw 16-bit values:
  `[0,0,0,0,0,0,0,0,0,8,0,8,0,8,16,0,0,16,0,0,0,16,0,0,0,16,8,0,0,65535,65535,65535,65535,65535,65535,15320,0,0,280,0]`.
- **Correction to the diagnostic output label:** the value printed as "page extras count" (481) was read from offset +20, which is the `page_count` field, not a separate extras count. The page-start array begins at offset +22. The raw values have not yet been fully interpreted; values 0xffff are consistent with the chained-starts NONE sentinel, but multi-start entries and chain traversal still need format-correct parsing.
- Pointer decoding is not yet complete. No Objective-C class structure or method list has been successfully resolved from these raw values.

### Tooling checkpoint

- Neither `c++filt` nor `llvm-cxxfilt` is available in the user's a-Shell PATH.
- Python modules `cxxfilt` and `itanium_demangler` are also absent. No packages were installed.
- A symbol-range scan reported 1,889 text/code candidates and 488 data candidates using the then-current address filters. The code range matched only unrelated WebM parser names for the selected engine keywords. The data range in that command used an incorrect broad interval and must not be treated as a validated data classification.
- The export-trie parser previously found 3,689 unique names, matching the reported defined-symbol count, but exact equivalence with the symbol table has not yet been proven.

### Current interpretation and next step

- `BedrockExtensions` and the nearby initialization/game-related names are useful leads, not proof of a native MOD interface.
- Next: correctly decode segment 2's chained-starts page-start and multi-start representation according to `DYLD_CHAINED_PTR_64`, then resolve classlist pointers and inspect the `BedrockExtensions` class_ro/class_rw metadata and method list. Keep all steps read-only and validate address conversions before dereferencing.
- Do not infer a callable hook or patch the IPA from names alone.

### Verification boundary

This remains static, read-only IPA inspection performed by the user in a-Shell. No BeMod loader or runtime was built; no IPA was modified, re-signed, installed, or launched; no Minecraft callback, MOD loading, or in-game behavior has been tested.

## 2027-01-01 — Objective-C category resolution: BedrockExtensions is NSData helper

Further read-only analysis of the user's Minecraft 1.26.71 main executable resolved the first Objective-C category entry:

- `__objc_catlist` contains 10 category pointers. Category index 0 is `BedrockExtensions` at file offset `0x12118318`.
- The category's `class` field is a chained bind pointer with import ordinal `0x14db` (5339). Resolving import 5339 in the chained-fixups import table yielded `_OBJC_CLASS_$_NSData`.
- Therefore `BedrockExtensions` is an Objective-C category on Foundation's `NSData`, not an independent Minecraft class or protocol.
- Its instance method list begins at file offset `0xfbd7b18`; header `entsizeAndFlags=0x8000000c`, count 1, indicating one 12-byte relative method entry.
- The method type encoding is `@16@0:8`; selector reference resolves to `toHexadecimalUTF8String`. The relative IMP resolves to file offset `0x157b0`.
- The 96 bytes at `0x157b0` are ARM64 instruction-looking bytes. No disassembly or semantic analysis has yet been performed; do not claim the method's exact implementation behavior.
- Interpretation: this particular category appears to be a data/string conversion helper, not evidence of a Bedrock MOD registration API. This does not rule out other internal extension points.
- Next: inspect the remaining Objective-C categories and targeted Minecraft-specific selectors/classes, prioritizing `ApplicationInit_Apple`, `getMinecraftGame`, `mCreateGame`, `onAppInit`, and `customExtensions`. Resolve references and call sites rather than relying on strings alone.
- State remains static analysis only. No BeMod loader/runtime has been built; no IPA modified, signed, installed, or launched; no game callback or MOD loading verified.


## 2027-01-01 — First native BeMod bootstrap implementation

- Added a separate Swift package target, `BeModBootstrap`, and exposed it as a dynamic library product.
- Added two C-callable entry points: `BeModInitialize()` and `BeModGetStatus()`.
- Initialization is process-local, idempotent, protected by `NSLock`, and emits an NSLog marker: `[BeMod] Initialized — bootstrap only; no Minecraft API connected`.
- Added an XCTest that checks initialization, status reporting, and repeated-call behavior.
- This is original BeMod bootstrap code. It does not inspect Minecraft state, install hooks, load MOD payloads, or establish a Minecraft call path.
- Files: `Package.swift`, `Sources/BeModBootstrap/Bootstrap.swift`, `Tests/BeModBootstrapTests/BootstrapTests.swift`.
- GitHub commits: source `4a89c52645d4c7341ef92c65ffc1d32935694ac9`; test `25d7c14fe297637e6f48f149870a0b720a82999d`; package wiring `ce527ab2b30c30c904481527246a7bd123cd39d1`.
- Verification: each file was fetched back from the branch and content verified. GitHub Actions query returned no workflow runs for the package commit; no successful CI/build is claimed. No Apple-platform build, framework packaging, iPhone host-app load, IPA modification, Minecraft injection, installation, launch, or in-game callback has been performed.
- Next: obtain a real Apple-platform build of the dynamic framework and load it from a controlled iOS host app; verify exported C symbols and the log marker before attempting Minecraft integration.


## 2027-01-01 — BeMod ModMenu navigation foundation

- Added `Sources/BeModCore/ModMenuModel.swift` with the initial home destinations and stable primary actions: `Mods` and `Settings`.
- The model supports navigation from Home to the Mods page or Settings page and a return-to-Home operation.
- Added `Tests/BeModCoreTests/ModMenuModelTests.swift` covering button order/titles and each navigation transition.
- This is a platform-independent navigation model only. It does not draw buttons in Minecraft, intercept touch input, enumerate real loaded modules, or display runtime state. A Minecraft UI/render/input adapter remains required.
- Source and tests were committed to `work/initial-foundation`; GitHub Actions execution and test results have not yet been checked.
- Next: add the Minecraft-side UI adapter only after the in-process bridge and rendering/input path are established; connect the Mods page to actual runtime state rather than placeholder data.


## 2027-01-01 — Initial BeMod Settings model

- Added `Sources/BeModCore/BeModSettings.swift` with three Settings sections: General, Interface, and Diagnostics.
- General preferences: show the BeMod menu shortcut (default on) and reopen the last BeMod page (default off).
- Interface preference: BeMod menu scale (Small/Medium/Large; default Medium). This is explicitly a BeMod menu presentation preference, not a Minecraft render-scale control.
- Diagnostics preferences: BeMod log verbosity (Errors/Info/Debug; default Info) and save diagnostic log (default on).
- Added Codable round-trip and default-value tests in `Tests/BeModCoreTests/BeModSettingsTests.swift`.
- These are data-model defaults only. Settings are not yet persisted, bound to live controls, or connected to Minecraft. No setting changes Minecraft graphics, gameplay, network behavior, or MOD permissions.
- Files were committed and fetched back from GitHub for source-level verification. CI/test execution has not yet been verified.
- Next: implement the Settings page UI adapter and persistence after the in-game menu rendering/input bridge is established.


## 2027-01-01 — Floating in-game ModMenu overlay model

- Added `Sources/BeModCore/BeModOverlayModel.swift`.
- The overlay starts collapsed; a persistent floating toggle expands/collapses it. When expanded, the Mods and Settings shortcuts are exposed.
- The model routes only identified BeMod control hits to BeMod. A touch outside a BeMod control is explicitly classified as pass-through for Minecraft gameplay input.
- Added tests for initial state, expand/collapse, page navigation gating and gameplay touch pass-through in `Tests/BeModCoreTests/BeModOverlayModelTests.swift`.
- This is a platform-independent state/input-routing contract. It does not yet draw the overlay, perform geometric hit-testing, intercept or forward UIKit/Metal touches, or run inside Minecraft. A Minecraft rendering and touch adapter must implement the contract and be tested in-game.
- Source and tests were committed and fetched back from GitHub. CI/test execution has not been verified.
- Next: implement the renderer-side overlay and hit-testing only after the Minecraft in-process integration and verified input path are available.


## 2027-01-01 — Overlay geometry and persistent Settings implementation

- Added `Sources/BeModCore/BeModOverlayLayout.swift`: point-based floating-control geometry for the Mods and Settings shortcuts plus the persistent toggle. Layout accepts viewport size, safe-area insets and Small/Medium/Large scale.
- Added hit-testing that returns an action only when a visible BeMod control is hit. A nil hit-test result is the explicit pass-through contract for Minecraft input.
- Added layout tests for collapsed/expanded visibility, control hit targets, outside-touch pass-through, safe insets and scale.
- Added `Sources/BeModCore/BeModSettingsStore.swift`: Codable settings persistence through an injected UserDefaults domain, with defaults fallback and reset.
- Added persistence tests for missing values, save/load round-trip and reset.
- Updated BeModSettings documentation and ARCHITECTURE.md with the overlay, hit-test and storage contracts.
- All new files were committed and fetched back from GitHub for source-level verification.
- Important boundary: this remains platform-independent core code. It does not create a UIKit/SwiftUI view, draw with Minecraft's renderer/Metal, hook Minecraft touch events, or prove that touches are passed through in the game. The actual adapter depends on a verified in-process Minecraft integration point and must be device-tested.
- CI/test status for these latest commits has not yet been checked. No Apple-platform build, IPA modification, signing, installation, launch or in-game UI test has occurred.
- Next: run the Swift package CI and resolve any compile/test failures. After that, investigate the exact Minecraft render/input callback needed to attach the adapter without disrupting gameplay.


### Follow-up verification — portable overlay/settings subset

- Recreated the overlay, settings and navigation source subset in an isolated Swift package using Swift 6.2.1 on Linux.
- Build succeeded and 13 XCTest cases passed with 0 failures, covering overlay state, geometry/hit-testing, safe insets/scale, settings defaults/Codable, and UserDefaults persistence/reset.
- This was an isolated subset check, not the repository's full `swift test`, not GitHub Actions CI, and not an Apple/iOS build. It does not verify UIKit/Metal integration or Minecraft touch pass-through.


## 2027-01-01 — Targeted renderer/input string scan

- User ran a read-only Python scan of the Minecraft 1.26.71 main executable for UIKit, Metal view/layer, touch dispatch, display-link and game-controller strings. No queried strings were found.
- User repeated a focused scan against `MinecraftSwift.framework/MinecraftSwift` for UIKit view/controller, Metal view/layer, touch, layout and drawing selectors. No queried strings were found.
- These are weak negative results only: stripped symbols, Swift/C++ mangling, indirect calls, or implementation in other frameworks/binaries can hide the relevant path. They do not establish that renderer/input functionality is absent.
- No IPA contents were modified; no build, signing, install, launch, or in-game test occurred.
- Next: avoid further broad ASCII string scans. Inspect Mach-O symbol/export metadata and targeted Objective-C class/selector metadata in the main executable and relevant embedded frameworks, then follow only evidence-backed candidates.


## 2027-01-01 — Filtered Mach-O symbol scan

- User ran a read-only scan of the main executable's 5,488-entry LC_SYMTAB for defined section symbols matching game lifecycle, client, input, UI, Cohtml, rendering, and dynamic-loading terms.
- The filtered scan returned six entries; all were data symbols for the AppPlatform ServiceLocator and Cohtml RenderFrame allocator state. No callable touch-dispatch, game-client, or loader function was identified by these names.
- This does not prove such code is absent: the symbol table is limited/partially stripped, C++ names may not contain the searched terms, and relevant implementations may be in other images or reachable indirectly.
- Stop repeating keyword-only symbol scans. Next inspect Objective-C runtime metadata and the app initialization path, then follow concrete references rather than guessing hook targets.
- No IPA mutation, build, signing, install, launch, or in-game verification occurred.


## 2027-01-01 — Objective-C runtime metadata inspection

- Read-only inspection of the Minecraft 1.26.71 main executable's Mach-O sections found Objective-C metadata:
  - `__objc_classname` contains `minecraftpeViewControllerImpl`, `minecraftpeViewControllerBase`, `minecraftpeViewController`, `EAGLView`, `GameControllerHandler_apple`, and `ApplicationInit_Apple`.
  - `__objc_methname` includes selectors/metadata such as `_viewController`, `_window`, `activeApplicationViewController`, `applicationWillEnterForeground:`, `gamepad`, `extendedGamepad`, `locationInView:`, and `_getIndexForTouch:`.
  - `__objc_selrefs` section contains 5,902 null-separated strings/entries as counted by the inspection script; this is a useful next source for narrowing selector references.
- Interpretation: this provides concrete iOS view-controller, rendering-view, and game-controller class names in the Minecraft executable. It does not yet identify the actual touch-event dispatch path, prove that gamepad handling is the screen-touch path, or establish a supported BeMod integration API.
- Evidence level: read-only IPA metadata inspection only. No IPA modification, Apple build, signing, install, launch, or in-game callback verification.
- Next: inspect the complete relevant selector names around `minecraftpeViewControllerImpl`, `minecraftpeViewControllerBase`, `EAGLView`, and `GameControllerHandler_apple`; then map class method metadata/implementations and determine whether a viable, safe callback path exists.


## 2027-01-01 — Touch and rendering selector discovery

- Read-only inspection of `__objc_methname` in the Minecraft 1.26.71 executable found relevant selectors:
  - Touch lifecycle: `touchesBegan:withEvent:`, `touchesMoved:withEvent:`, `touchesEnded:withEvent:`, `touchesCancelled:withEvent:`.
  - Tracking candidates: `_startTrackingTouch:`, `_stopTrackingTouch:`, `_getIndexForTouch:`.
  - View/render lifecycle candidates: `drawFrame`, `drawInRect:`, `initView`, `layoutSubviews`, `viewDidLoad`, `viewDidLayoutSubviews`.
  - Input handlers: `GameControllerHandler_apple`, `KeyboardAndMouseHandler_apple`, and selectors including `onConnectController:`, `onConnectMouse:`, `mouseInput`.
- Interpretation: the binary contains Objective-C selectors for UIKit-style touch lifecycle and rendering/view management. The selector list alone does not identify the owning class, implementation address, runtime call frequency, or whether these methods are part of the Minecraft gameplay view versus another embedded UI component.
- Evidence level: static Mach-O Objective-C section inspection only. No binary patching, Apple build, signing, install, launch, or in-game callback verification.
- Next: map relevant selectors to their owning Objective-C classes and implementation addresses by parsing class-list/class-ro method metadata; prioritize the Minecraft view-controller classes and `EAGLView`, and distinguish app-owned methods from SDK/library methods.


## 2027-01-01 — Objective-C method list decoding: EAGLView and input handlers

- Continued read-only inspection of the Minecraft 1.26.71 main executable. Correctly decoded relative Objective-C method-list entries, including the indirect selector pointer, and recovered all 10 EAGLView method names: initWithCoder:, dealloc, setContext:, createFramebuffer, deleteFramebuffer, setFramebuffer, presentFramebuffer, layoutSubviews, isMultipleTouchEnabled, and context.
- Recovered all 12 GameControllerHandler_apple method names: controller connect/disconnect/setup, button/stick/trigger processing, button-change handling, handler setup, and state accessors.
- Recovered all 7 KeyboardAndMouseHandler_apple method names: initialization/deallocation, text-input begin/end, keyboard/mouse connect, and mouse disconnect.
- These class method names establish concrete candidates for the rendering-view and external input-device paths. They do not establish the UIKit gameplay touch path, method implementation semantics, a safe hook point, or an available native mod API.
- All work was read-only against the user's local IPA. No IPA mutation, build, signing, installation, launch, or in-game test occurred.
- Efficiency improvement: stop running one-class-at-a-time selector scripts. Next use one consolidated parser to enumerate the remaining relevant classes and their method names, then extract type encodings and IMP addresses only for a shortlist of touch/view lifecycle methods. Avoid repeating broad string scans and avoid analyzing unrelated classes.


## 2027-01-01 — Overlay layout hardening

- Inspected the existing portable overlay model, layout, settings store, and unit tests on `work/initial-foundation`; preserved those implementations rather than recreating them.
- Created `work/overlay-layout-hardening` from the existing working branch so the change is isolated and `main` remains untouched.
- Hardened `BeModOverlayLayout` to clamp controls to the supplied viewport and safe-area insets. Expanded controls now scale down for compact landscape/small host views and keep the two shortcuts separate from the bottom toggle.
- Added regression tests for compact landscape, extreme safe insets, tiny/zero-sized viewports, control containment, and overlap.
- Verification: source and tests were reviewed through GitHub. No Apple SDK build or local `swift test` was run in this session. Existing recent GitHub Actions runs on the prior branch were cancelled; no CI pass is claimed. No UIKit adapter, IPA packaging, signing, installation, or in-game overlay test was performed.
- Next: run the Swift package test suite on CI; then implement a separate UIKit adapter target only after its host-view lifecycle and touch pass-through behavior can be tested independently. Do not connect it to Minecraft touch IMPs or private C++ helpers.

- Follow-up test correction: the new compact-landscape test initially detected that the top shortcuts and bottom toggle could touch at their edges. Added a vertical separation budget to the expanded-layout calculation; this was caught by the new regression test before treating the change as complete.

- Verification update: reconstructed an isolated Swift package from the exact fetched overlay layout source and overlay layout test source, then ran `swift test` with Swift 6.2.1 on Linux. Result: 6 overlay-layout tests passed, 0 failures. This is a focused host-side test of the changed layout code, not a full repository test run, Apple SDK build, or iOS runtime test.


## 2027-01-01 — Mac-free CI build path

- User confirmed there is no Mac or PC available; the iPhone has a-Shell,
  SideStore, and LiveContainer. LiveContainer is for temporary verification only;
  the final target remains a directly installed Minecraft IPA.
- Added `.github/workflows/ios-validation.yml` on
  `work/overlay-layout-hardening`: macOS Swift package tests plus an iOS ARM64
  compile check using the hosted iPhoneOS SDK, with a short-lived diagnostic
  artifact.
- Added `docs/MAC_FREE_BUILD_PATH.md` documenting the Mac-free workflow and
  acceptance gates.
- Important: the SwiftPM dynamic product artifact is not yet a final embedded
  `.framework`; workflow success is not yet known. No build result, framework
  load, IPA modification, signing, direct install, or Minecraft runtime test is
  claimed.
- Next: inspect the Actions run; fix any real failures; then package and inspect
  a proper framework bundle before considering any IPA integration.


## 2027-01-01 — iPhone-side framework artifact inspection

- User downloaded and extracted the CI artifact, copied
  `BeModBootstrap.framework` into a-Shell Documents, and inspected it read-only.
- Observed executable size 87,328 bytes; Info.plist size 758 bytes;
  bundle ID `ios-mcbe.BeModBootstrap`; minimum OS iOS 16.0.
- Python Mach-O parser reported magic `0xfeedfacf`, CPU `0x0100000c`
  (ARM64), file type 6 (`MH_DYLIB`), and 24 load commands.
- Parsed `LC_ID_DYLIB` as
  `@rpath/BeModBootstrap.framework/BeModBootstrap`.
- Observed dependencies: Foundation, libobjc.A.dylib, libSystem.B.dylib,
  and libswiftCore.dylib. No `LC_RPATH` or `LC_CODE_SIGNATURE` was
  reported; CI intentionally builds the distributable framework unsigned.
- A first multiline a-Shell command was interpreted as shell commands because
  of quoting/newline handling; replaced it with a one-line Python invocation,
  which produced the successful results above. No files were modified.
- This confirms structural Mach-O/framework metadata only. It does not prove
  cryptographic signing validity, host-app compatibility, SideStore signing,
  installation, or in-process loading.
- Original Minecraft IPA remains untouched.
- Next: implement a read-only integration preflight for exact IPA identity,
  executable hash, existing rpath/framework layout, and candidate framework
  metadata. Fail closed on any mismatch. Do not patch the executable or
  re-sign an IPA before the signing and rollback workflow is established.


## 2027-01-02 — Automatic Minecraft UIKit attachment implementation

To move beyond the explicit BeModOverlayInstaller API, added a version-pinned
UIKit lifecycle hook for the Minecraft 1.26.71 Objective-C controller class
minecraftpeViewController. The C hook resolves the runtime class, verifies it
is a UIViewController subclass, adds/replaces a subclass-local
viewDidLayoutSubviews implementation, preserves and calls the previous IMP,
then forwards the controller's view to a Swift @MainActor attachment bridge.
The C image constructor schedules installation on the main queue. The
framework build script now checks that the hook and bridge symbols are exported.

Implementation review notes:
- The hook targets UIViewController.view and does not assume _pointerView is
  the render view.
- class_replaceMethod is applied to the concrete subclass, so an inherited
  base implementation is overridden only for that subclass.
- The previous IMP is captured before class_replaceMethod and called first.
- The overlay installer is idempotent, so repeated layout callbacks should not
  stack duplicate overlay views.
- Runtime class lookup and UIViewController ancestry checks fail closed.

Verification boundary: source is committed, but the new hook has not yet
passed a macOS compile or iOS framework build. No IPA load command was patched,
no framework was embedded or signed, and no SideStore installation or in-game
launch has been performed. The controller's actual view hierarchy and touch
behaviour remain to be confirmed on device. Do not report Minecraft as
connected until the hook log and visible overlay are observed in the actual
Minecraft process.
