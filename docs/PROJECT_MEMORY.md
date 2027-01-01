# BeMod project memory and handoff

This repository is the source of truth for implementation status. Update this file whenever a milestone, build result, IPA integration, or device test changes.

## Project goal

Build BeMod as a Minecraft Bedrock iOS integration, not as a separate launcher. The target is an in-game MOD manager with:
- a settings control at the top-left;
- a MOD control at the top-right;
- a MOD manager screen inside Minecraft;
- importing supported MOD packages through the iOS Files picker.

Longer-term MOD categories discussed: Bedrock add-ons/resource/behavior packs, data packs, WASM mods, and Java-compatibility bridges. These are different payload/runtime types. Listing a type in the manifest does not mean its runtime is implemented. Java mods such as Simple Voice Chat cannot be made compatible by merely copying a JAR into the app.

## User environment and workflow

- Device: iPhone 16e.
- iOS: user reported iOS 27.2.1.
- SideStore: user reported it is usable.
- Shell workflow: user uses a-Shell on the iPhone.
- User can access the Minecraft IPA locally in a-Shell / Files.
- On 2027-01-01, user confirmed the exact file in `~/Documents`: `Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa` (674 MiB; shell listing showed 674M). This is the current source IPA candidate; do not rename, overwrite, or assume its internal app bundle name.
- Assistant cannot inspect or modify that local IPA unless the user provides it as an upload or supplies command output.
- User prefers the assistant to implement and test code directly in GitHub, minimize manual steps, and integrate one working feature into Minecraft as soon as practical.
- Do not ask the user to run commands unless the operation requires their local IPA or device.
- Never claim IPA integration, signing, installation, launch, or in-game behavior without evidence from that exact stage.

## Repository and branches

- Main implementation repository: https://github.com/kanamcbe/ios-mcbe
- Active implementation branch: `work/initial-foundation`
- Keep implementation commits on this branch until the user explicitly asks to merge.
- This document is the persistent project handoff. If a separate memo repository is created later, mirror this directory there.

## Verified implementation state (2027-01-01)

Implemented on `work/initial-foundation`:
- Swift package `BeModCore`.
- `ModManifest` metadata model and validation.
- Validated JSON manifest decoding; missing formatVersion defaults to 1.
- `ModArchiveInspector`: ZIP central-directory metadata inspection before extraction. Checks unsafe paths, duplicates, encryption, symlinks, unsupported compression, archive/entry/count/expanded-size limits, and suspicious compression ratios.
- XCTest sources for manifest and ZIP inspection.

Validation:
- Swift 6.2.1 Linux isolated package test run: 15 tests passed, 0 failures. The sources were fetched from the GitHub branch and recreated in an isolated package.
- This is not an Xcode/iOS build.
- GitHub Actions runs previously ended cancelled; no successful CI result has been confirmed.
- No ZIP extraction/staging implementation yet.
- No Minecraft app source/framework integration yet.
- No IPA has been rebuilt or re-signed by this project.
- No SideStore installation or iPhone launch has been verified.
- No in-game UI or MOD loading has been verified.

Latest known branch commit at time of writing:
`c7b74a2c127143bda0be7f707d302a40680998d1`

## a-Shell and IPA integration notes

### What is known

The user previously used a-Shell commands including `ls`, `python3`, and `curl`. A prior inspection command opened the IPA as a ZIP and attempted to read:

`Payload/minecraftpe.app/Frameworks/BedrockModMenu.framework/BedrockModMenu`

The command searched that binary for strings containing `BIModMenu` or `ModMenuOverlay`, and produced no matching output. This is NOT proof that the framework exists or that the MOD menu was successfully integrated. Treat the path as an earlier inspection target only.

The user previously had a Minecraft IPA named approximately:
`Minecraft_ Play with Friends!_1.26.71_14.0_ipa...`
The complete exact filename was truncated in the conversation. Never guess it; use `ls -lh *.ipa` in a-Shell to identify the exact file.

### Safe inspection workflow (a-Shell)

Run these only after checking the exact IPA filename and available free space:

```sh
pwd
ls -lh *.ipa
python3 -c "import zipfile,glob; p=glob.glob('*.ipa'); print('\\n'.join(p)); z=zipfile.ZipFile(p[0]); print('\\n'.join(n for n in z.namelist() if n.startswith('Payload/') and (n.endswith('.app/Info.plist') or '/Frameworks/' in n)))"
```

Do not assume the first glob result is the desired IPA if multiple files are present. If there are multiple IPAs, specify the exact filename in the command.

To inspect the app's Info.plist without modifying the IPA, use Python's zipfile to read the exact `Payload/*.app/Info.plist` member. Do not infer the bundle directory name; list it first.

### Integration constraints

1. Do not overwrite the original IPA. Keep an untouched source copy.
2. Inspect the actual IPA layout before choosing any insertion path. Confirm app bundle name, executable, Frameworks directory, embedded frameworks, architectures, minimum OS, and code-signing metadata.
3. A framework folder placed inside an IPA is not automatically loadable. The host app must link/load it through a valid iOS mechanism and satisfy code-signing requirements.
4. Any modified app bundle must be signed consistently, including nested frameworks and extensions as applicable. SideStore signing/re-signing may be needed; do not assume an unsigned modified IPA will launch.
5. Do not patch the Minecraft executable or inject arbitrary native code as a shortcut. Prefer a supported app-bundle integration point and a documented bridge.
6. Keep the user-facing a-Shell instructions short. First establish a reproducible inspect → stage → package → sign → install → launch test sequence.
7. a-Shell may have tool/library limitations. Check actual command availability; do not assume `unzip`, `zip`, `codesign`, `xcodebuild`, or `df` exists. User previously observed `df: command not found` and a wildcard ZIP listing failure.
8. If the IPA is large, check available storage using a-Shell-supported methods before extracting or duplicating it.

### Current integration blocker

The assistant does not currently possess the user's IPA bytes or a verified local path. Therefore the assistant can implement portable Swift code and prepare exact commands, but cannot honestly claim to have modified, signed, or tested the user's IPA. To automate IPA integration later, obtain the IPA as a current-conversation upload or use a-Shell to report the exact file layout and command output. Do not ask for repeated information already captured here.

## Next implementation sequence

1. Finish robust ZIP validation and implement controlled extraction/staging. Recheck local ZIP headers against central-directory metadata, enforce limits while streaming, reject symlink/path traversal, and avoid writing outside an app-owned staging directory.
2. Add tests for malformed local headers, truncated data, CRC mismatch, conflicting metadata, nested paths, and resource limits.
3. Add a package import/store API and manifest discovery.
4. Inspect the actual Minecraft IPA bundle layout and select a viable iOS integration point.
5. Implement the smallest in-game integration and verify launch before adding more features.
6. Add MOD manager UI and Files import.
7. Keep a clear matrix for each MOD type: package recognized, payload validated, runtime implemented, loaded in-game, verified on device.

## Progress reporting format

For every milestone, record:
- exact files changed;
- commit SHA and branch;
- exact test command and result;
- whether GitHub Actions passed, failed, or was cancelled;
- whether an iOS/Xcode build passed;
- whether IPA packaging/signing was performed;
- whether SideStore installation and app launch were tested;
- observed in-game behavior;
- unresolved blockers and next action.

Never use the word "complete" for a stage unless its stated acceptance checks passed.

## Verified IPA inspection — 2027-01-01

User ran a read-only Python ZIP/Info.plist inspection in a-Shell from `~/Documents`.
Exact command used:

```sh
python3 -c 'import zipfile,plistlib; p="Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"; z=zipfile.ZipFile(p); apps=sorted({n.split("/")[1] for n in z.namelist() if n.startswith("Payload/") and len(n.split("/"))>2 and n.split("/")[1].endswith(".app")}); print("APP BUNDLES:",apps); [(lambda d: print("\\nAPP:",a,"\\nExecutable:",d.get("CFBundleExecutable"),"\\nBundle ID:",d.get("CFBundleIdentifier"),"\\nVersion:",d.get("CFBundleShortVersionString"),"\\nMinimum OS:",d.get("MinimumOSVersion"),"\\nFrameworks:",[n for n in z.namelist() if n.startswith("Payload/"+a+"/Frameworks/") and n.count("/")==4][:40]))(plistlib.loads(z.read("Payload/"+a+"/Info.plist"))) for a in apps]'
```

Exact observed output:
- App bundle: `minecraftpe.app`
- Executable: `minecraftpe`
- Bundle ID: `com.mojang.minecraftpe`
- Version: `1.26.71`
- Minimum OS: `14.0`
- Framework binaries/Info.plists observed:
  - `Payload/minecraftpe.app/Frameworks/xsapi-c.framework/`
  - `Payload/minecraftpe.app/Frameworks/MinecraftSwift.framework/`
  - `Payload/minecraftpe.app/Frameworks/PlayFabMultiplayerFramework_iOS.framework/`
  - `Payload/minecraftpe.app/Frameworks/Xal.framework/`
  - `Payload/minecraftpe.app/Frameworks/HttpClient.framework/`
  Each listed framework had its main binary and Info.plist in the ZIP listing.
- IPA file size previously observed in `ls -lh`: 674M.
- This inspection only read ZIP entries and Info.plist. No extraction, modification, signature inspection, binary architecture inspection, injection, packaging, or installation was performed.
- Original IPA remains the untouched source file in `~/Documents`.

## Verified IPA binary/framework inspection — 2027-01-01

User ran a second read-only inspection in a-Shell using Python `zipfile` and `plistlib`.

Observed:
- Only listed loose dynamic library: `Payload/minecraftpe.app/Frameworks/libswift_Concurrency.dylib`.
- Framework metadata:
  - `HttpClient.framework`: executable `HttpClient`, bundle ID `com.microsoft.libhttpclient`, min OS 14.0, version 1.0.0.
  - `MinecraftSwift.framework`: executable `MinecraftSwift`, bundle ID `com.mojang.minecraftpe.minecraftswift`, min OS 14.0, version 1.0.0.
  - `PlayFabMultiplayerFramework_iOS.framework`: executable same as framework name, bundle ID `Microsoft.PlayFabMultiplayer`, min OS 12.0, supported platform iPhoneOS, required capability arm64, SDK metadata iPhoneOS 17.5 / Xcode 15.4.
  - `Xal.framework`: executable `Xal`, bundle ID `com.microsoft.Xal`, min OS 11.0, supported platform iPhoneOS, SDK metadata iPhoneOS 26.2 / Xcode 26.3.
  - `xsapi-c.framework`: executable `xsapi-c`, bundle ID `com.microsoft.xsapi-c`, min OS 12.0, supported platform iPhoneOS, SDK metadata iPhoneOS 26.2 / Xcode 26.3.
- First four bytes of the main app executable and all five framework executables were reported as hex `cffaedfe`. This is consistent with a 64-bit Mach-O magic signature, but does not establish CPU subtype/architecture slices, dependencies, load commands, or code-signing validity.
- No framework was added or modified. No extraction, repackaging, signing, installation, or launch occurred.

## a-Shell tool availability check — 2027-01-01

User checked for Mach-O inspection tools:
- `which otool`, `which llvm-objdump`, and `which file` were attempted, but a-Shell returned `which: command not found` for each. This means the `which` command itself is unavailable; it does not conclusively prove the target tools are absent.
- Python check `importlib.util.find_spec('lief')` returned `False`; Python package `lief` is not installed.
- IPA remains unmodified.
- Next inspection approach: use Python standard library to inspect Mach-O 64-bit headers and load commands directly from ZIP entries, avoiding package installation. If needed, use `shutil.which` in Python to check whether `otool` / `llvm-objdump` / `file` are on PATH.

## Mach-O header quick check — 2027-01-01

User ran a one-line Python command in a-Shell:
- CPU field: `0x100000c` = ARM64 CPU type.
- Mach-O file type: `2` = MH_EXECUTE (main executable).
- Number of load commands: `52`.
- `shutil.which` returned `None` for `otool`, `llvm-objdump`, and `file` (not found on PATH).
- Main executable byte length: `312005344`.
- This header check was for the main app executable only. Framework architectures and dependencies have not yet been parsed.

## Main executable load-command inspection — 2027-01-01

User successfully ran the Python Mach-O load-command parser in a-Shell against `Payload/minecraftpe.app/minecraftpe` inside the untouched IPA.

Observed:
- `LC_BUILD_VERSION`: tuple `(2, 917504, 1704192, 1)`. Platform value 2 is iOS; min OS `0x000e0000` = iOS 14.0; SDK `0x001a0000` = iOS 26.0; tool count 1.
- `LC_LOAD_DYLIB` includes five embedded frameworks via `@rpath`: PlayFabMultiplayerFramework_iOS, HttpClient, xsapi-c, Xal, and MinecraftSwift.
- Other linked system libraries/frameworks include UIKit, Foundation, Metal, WebKit, CoreGraphics, CoreFoundation, AVFoundation, AudioToolbox, StoreKit, Security, GameController (weak), UserNotifications (weak), AppTrackingTransparency (weak), libc++, libobjc, libz, sqlite3, and libSystem.
- `LC_RPATH`: `@executable_path/Frameworks`.
- `LC_CODE_SIGNATURE`: data offset 309,586,368; size 2,418,976 bytes.
- This confirms the main executable explicitly links the five observed embedded frameworks via @rpath. It does not prove signatures are valid or reveal a public plugin interface.

## Embedded framework Mach-O inspection — 2027-01-01

User successfully ran the Python standard-library parser in a-Shell for all five framework executables in the untouched IPA.

Observed for every framework:
- CPU type `0x100000c` = ARM64.
- File type `6` = MH_DYLIB (dynamic library).
- Each has a code-signature load-command range. This indicates an embedded signature blob is referenced, but does not prove cryptographic validity or compatibility after modification.

Per-framework summary:
- HttpClient: 23 load commands; depends on Foundation, Security, CoreFoundation, CFNetwork, libSystem.B, libc++, libobjc; signature range offset 5,160,512, size 40,640.
- MinecraftSwift: 38 load commands; depends on libc++, libSystem.B, CoreFoundation, Foundation, StoreKit, libobjc, Swift runtime libraries; weak-links several Swift libraries including `@rpath/libswift_Concurrency.dylib`; RPATH `/usr/lib/swift`; signature range offset 145,440, size 1,488.
- PlayFabMultiplayerFramework_iOS: 24 load commands; depends on libc++, CFNetwork, UIKit, Security, Foundation, libSystem.B, CoreFoundation, libobjc; RPATHs `@executable_path/Frameworks`, `@loader_path/Frameworks`; signature range offset 4,119,664, size 32,560.
- Xal: 32 load commands; depends on sqlite3, weak Network, SystemConfiguration, zlib, weak AuthenticationServices, CoreGraphics, Foundation, HttpClient, libc++, weak SafariServices, Security, UIKit, WebKit, libSystem.B, CoreFoundation, libobjc; RPATHs `@executable_path/Frameworks`, `@loader_path/Frameworks`; signature range offset 1,775,856, size 14,192.
- xsapi-c: 26 load commands; depends on CFNetwork, UIKit, Foundation, Xal, libc++, HttpClient, Security, libSystem.B, CoreFoundation, libobjc; RPATHs `@executable_path/Frameworks`, `@loader_path/Frameworks`; signature range offset 2,042,864, size 16,288.

Interpretation:
- The five frameworks are ARM64 dynamic libraries, matching the main executable's ARM64 architecture.
- Xal depends on HttpClient and xsapi-c depends on both Xal and HttpClient.
- Main app links the five frameworks, but this does not establish a generic plugin API or prove a new framework can be loaded without an existing supported loading mechanism.
- Signature load-command presence is not signature verification.
- No IPA extraction, mutation, binary patch, re-signing, repackaging, SideStore installation, or device launch occurred.

## App Info.plist integration-point inspection — 2027-01-01

User ran a read-only plist/IPA ZIP inspection on the original, untouched Minecraft 1.26.71 IPA.

Observed:
- `CFBundleURLTypes` registers:
  - `com.mojang.minecraftpe`: schemes `fb221094574568058` and `minecraft`.
  - `com.mojang.minecraftpe.xal`: scheme `ms-xal-000000004c17c01a`.
- `CFBundleDocumentTypes` registers Minecraft World (`com.mojang.minecraftpe.mcworld`), Resource Pack (`com.mojang.minecraftpe.mcpack`), World Template (`com.mojang.minecraftpe.mctemplate`), and Add-on (`com.mojang.minecraftpe.mcaddon`) as Viewer/Owner handlers.
- No `com.apple.security.application-groups` key, Info.plist extension keys, `.appex/` or `.plugin/` bundles, or `embedded.mobileprovision` member were found in the scanned IPA.

Interpretation:
- Standard Bedrock content import is declared; this is not a general BeMod plugin loader.
- Absence of an embedded profile in the archive does not establish whether the eventual installed/re-signed app will have a valid profile.
- No plugin entry point or code-injection mechanism has been established.

## Main executable printable-string clue scan — 2027-01-01

User ran a read-only Python printable-ASCII string scan over the main executable, filtering for `dlopen`, `dlsym`, `NSBundle`, `loadAndReturnError`, `plugin`, and `mod`.

Observed:
- No clear matches for `dlopen`, `dlsym`, `NSBundle`, or `loadAndReturnError` appeared.
- Broad substring `mod` produced unrelated false positives (model, module, Modulus, language/Unicode metadata, graphics/game modes, and V8 module internals).
- No clear generic native plugin-loader string was identified.

Interpretation:
- No positive evidence of a generic native plugin loader was found. This scan cannot prove the APIs are absent.
- V8 JavaScript/WebAssembly module strings are not evidence that native iOS frameworks or Java JAR mods can be loaded.
- Do not continue broad `mod` substring scans.

## Architecture decision — BeMod bridge (2027-01-01)

If Minecraft has no suitable existing generic MOD entry point, BeMod needs a bridge/connection point that Minecraft can actually invoke. Merely placing a framework in the app bundle does not make it load.

Separate the design into:
1. Entry point/loader: supported Bedrock Script API/pack route for the first proof, or a deliberately engineered native app hook if necessary.
2. BeMod Bridge API: lifecycle, UI actions, world/player context, events, permissions, and package management.
3. MOD adapters/runtimes: Bedrock pack/script support first; other runtimes later as distinct implementations. Java Simple Voice Chat JAR is not directly executable by Bedrock/iOS.

Do not patch the Minecraft executable speculatively. First test the exact target version's supported Bedrock scripting and UI capabilities. If those cannot provide the required in-game controls, reassess native integration with explicit proof and signing constraints.

## First functional MOD decision — F3-style debug overlay (2027-01-01)

User agreed to use a real functional MOD as the first end-to-end proof, rather than only displaying that a package was recognized.

Initial MOD concept: **BeMod Debug**, a Java-F3-inspired in-game debug overlay. Candidate first features, subject to API availability in the exact Minecraft version:
- player coordinates (X/Y/Z);
- facing direction;
- current dimension;
- player health;
- an in-game show/hide toggle.

**Visibility control is a required part of the first MOD**, not an optional polish item. The overlay must start in a predictable state and be switchable by the player during gameplay; choose a practical normal control (for example a configurable key/button or an in-game UI toggle supported by the chosen Bedrock API). Do not claim keyboard controls work on iOS until tested. The feature must be verified in a live world: values update correctly, toggle hides the overlay, and toggle shows it again.

Build and test this MOD as a standalone Bedrock prototype first, then connect it to BeMod's package/bridge architecture. This validates real functionality and gives the bridge a first concrete MOD adapter. Do not confuse this prototype with proof that native MODs or Java mods can run.

Suggested sequence:
1. Verify Script API/UI capabilities available to Minecraft Bedrock 1.26.71 on iOS.
2. Implement the smallest debug overlay with a player-controlled show/hide mechanism.
3. Import it into the target Minecraft app and test values and both toggle directions.
4. Only after this works, make it the first MOD managed through BeMod.
5. Continue the one-feature-at-a-time workflow and record exact evidence.

Status: decision agreed; no BeMod Debug implementation, IPA integration, installation, or in-game test has yet been performed.


## First MOD pair: BeMod Debug + BeMod ModMenu (2027-01-01)

User confirmed proceeding with the F3-style BeMod Debug prototype and explicitly added a ModMenu MOD to the initial plan.

Treat these as two separate but integrated deliverables:
1. **BeMod Debug**: functional gameplay overlay showing supported player/world diagnostics (initial candidates: XYZ, facing direction, dimension, health), with an ordinary player-controlled show/hide toggle as a required feature.
2. **BeMod ModMenu**: an in-game menu MOD for viewing the MODs managed by BeMod and, as capabilities permit, opening each MOD's details/settings and enabling/disabling it. This is distinct from merely showing a package-import success message. The intended BeMod top-right MOD control should eventually open this manager, but a native always-visible overlay button is not yet proven possible via Bedrock Script API.

Important implementation boundary:
- First prototype the two features as a Bedrock behavior/resource pack using APIs supported by the user's exact Minecraft 1.26.71 iOS build.
- The documented `@minecraft/server-ui` module provides player-facing forms (`ActionFormData`, `MessageFormData`, `ModalFormData`); this can support a menu opened through a supported in-game trigger, but does not itself prove a permanent custom HUD button can be added.
- Microsoft Learn documentation search surfaced `@minecraft/server` 2.11.0 and `@minecraft/server-ui` 2.2.0 as stable for Minecraft 1.26.50/1.26.70-era documentation. Do not blindly assume these exact versions are accepted by the user's 1.26.71 production app; verify the app's actual scripting module availability/manifest acceptance in-game before pinning dependencies.
- The newer Data-Driven UI (DDUI) documentation describes dynamic forms and controls, but the currently surfaced docs include later 1.27.0-beta-era versions. Treat DDUI as optional/future until proven supported by Minecraft 1.26.71; prefer the stable `ActionFormData` / `ModalFormData` API for the first compatible prototype.
- A Script API form menu is not equivalent to a native app overlay or unrestricted filesystem access. BeMod's Files import and persistent mod inventory may still require a native bridge; do not claim otherwise.

Acceptance checks for the first pair:
- Debug values update in a live world.
- Debug overlay can be hidden and shown again through a practical iOS-compatible control.
- ModMenu opens reliably from an in-game trigger and lists actual registered/installed BeMod-managed mods.
- Menu can show per-mod state and only offers enable/disable where the runtime can actually enforce it.
- No claim of native top-corner buttons, Files picker access, arbitrary native MOD loading, or Java JAR compatibility until separately implemented and verified.

Status on 2027-01-01: scope decision recorded only. No Debug or ModMenu pack has yet been implemented, imported, or tested in Minecraft.


## Bedrock Script API capability check for first MOD pair — 2027-01-01

Read official Microsoft Learn documentation during planning for Minecraft 1.26.71:
- `@minecraft/server` documentation shows stable v2.10.0 shipped in Minecraft 1.26.50; v2.11.0 is shown in 1.26.70-era documentation. The exact API modules exposed by the user's 1.26.71 production iOS app still need in-game validation. Do not infer a supported module version solely from a nearby release note.
- `@minecraft/server-ui` documentation shows stable v2.2.0 in Minecraft 1.26.50/1.26.70-era documentation. `ActionFormData`, `MessageFormData`, and `ModalFormData` provide player-facing modal forms.
- `Player.onScreenDisplay.setActionBar()` can display text beneath the title and above the hotbar. This is a plausible first low-risk output channel for BeMod Debug, but it is not a full freely positioned F3 overlay.
- Player/Entity APIs document location, dimension, rotation/view direction, and `getComponent("minecraft:health")` as potential data sources. Validate exact members and behavior against the target stable module version.
- Official docs describe `world.beforeEvents.chatSend` as pre-release/cautionary. Do not use it as the final iOS toggle/menu input until exact-version support and world experiment requirements are checked.
- Data-Driven UI (DDUI) documentation describes dynamic forms but the surfaced latest stable documentation includes later 1.27.0-beta-era API versions. Do not select DDUI for the 1.26.71 target without compatibility proof.

Implementation implication:
- The first debug rendering can likely be prototyped with the documented action bar.
- The in-game ModMenu can likely be represented by a supported modal form once a reliable iOS-compatible trigger is established.
- A permanent top-right native MOD button and persistent, fully custom overlay are not established by these Script API docs. Keep these as separate native-bridge goals, not claims about the pack prototype.
- Next research/implementation task: identify a stable, non-conflicting player input trigger available in the target build (prefer a custom item interaction or supported event over pre-release chat hooks), then implement Debug visibility toggle and ModMenu opening through that trigger. Validate the precise 1.26.71 module dependencies before freezing the pack manifest.

Sources consulted:
- https://learn.microsoft.com/en-us/minecraft/creator/scriptapi/minecraft/server/screendisplay?view=minecraft-bedrock-stable
- https://learn.microsoft.com/en-us/minecraft/creator/scriptapi/minecraft/server/player?view=minecraft-bedrock-stable
- https://learn.microsoft.com/en-us/minecraft/creator/scriptapi/minecraft/server/entity?view=minecraft-bedrock-stable
- https://learn.microsoft.com/en-us/minecraft/creator/scriptapi/minecraft/server-ui/minecraft-server-ui?view=minecraft-bedrock-stable
- https://learn.microsoft.com/en-us/minecraft/creator/scriptapi/minecraft/server/minecraft-server?view=minecraft-bedrock-stable
- https://learn.microsoft.com/en-us/minecraft/creator/documents/scripting/intro-to-ddui?view=minecraft-bedrock-stable

Status: documentation review only. No behavior pack code has been committed; no pack has been imported or tested in the user's Minecraft app.


## Input-trigger research update — 2027-01-01

A targeted official-docs check found a promising stable event for an in-game controller item:
- Stable `world.afterEvents.itemUse` fires when a player successfully uses an item. This is preferable to relying on the pre-release/cautionary chat-send event.
- The first prototype can use a dedicated BeMod controller item and branch on its item type: one interaction toggles Debug visibility, another opens the ModMenu. The exact custom-item definition and event payload must still be checked against the chosen stable API version, and this interaction must be tested on iOS touch controls.
- The current `@minecraft/server` documentation lists stable 2.11.0 as available by Minecraft 1.26.60; 1.26.71 is newer, so 2.11.0 is a reasonable candidate for the prototype, but production iOS acceptance still requires an in-game pack load test.
- The docs also show stable item-use events and item-use-on/place events. We should avoid hijacking ordinary items; use a dedicated controller item for the proof of concept.

Source: https://learn.microsoft.com/minecraft/creator/scriptapi/minecraft/server/worldafterevents?view=minecraft-bedrock-stable and https://learn.microsoft.com/minecraft/creator/scriptapi/minecraft/server/minecraft-server?view=minecraft-bedrock-stable

Status: input route narrowed to a dedicated controller item + stable itemUse event; no code or pack has yet been implemented or tested. Next: inspect the event payload and custom-item requirements, then create the smallest Debug/ModMenu behavior-pack prototype.


## Product-definition correction: true Bedrock-native MODs — 2027-01-01

The user clarified the core product goal. BeMod is NOT intended to be merely a resource-pack / behavior-pack / add-on manager. The target is a genuine MOD framework integrated with the Minecraft Bedrock iOS app, with its own native-style MOD runtime and manager.

Required product direction:
- Build and load **Bedrock-native BeMod MODs** that add or alter game functionality, rather than treating pack registration as the finished MOD system.
- Examples explicitly requested by the user include a Bedrock-native Simple Voice Chat-like MOD (voice chat functionality implemented for Bedrock, not merely loading the Java Simple Voice Chat JAR) and performance/optimization MODs.
- BeMod ModMenu should manage these actual MODs: install/register, configure, enable/disable where runtime lifecycle permits, inspect status, and coordinate dependencies/compatibility.
- Java Edition MOD compatibility remains a separate desired capability. Do not conflate Java JAR execution with Bedrock-native MOD implementation. Aim for both: native Bedrock MODs first, Java compatibility as a distinct runtime/translation effort.
- Resource packs, behavior packs, and Script API are potential prototype/test mechanisms or supported import formats, but they do not satisfy the user's definition of a true Bedrock MOD framework by themselves.

Architecture must be revisited around a real Minecraft↔BeMod integration point, native Bedrock bridge/runtime, MOD ABI/API, lifecycle and permissions, and ModMenu. Investigate feasible iOS integration and signing constraints before claiming this can be injected/loaded. Voice chat needs its own audio, networking, player identity/session and server protocol design. Optimization MODs need access to relevant engine/render/world hooks; Script API-only approximations must not be presented as native optimization mods.

Immediate consequence: pause treating the Behavior Pack Debug/ModMenu prototype as the main implementation path. It may still serve as a limited API experiment, but first produce a feasibility/architecture plan for true Bedrock-native MOD loading and one minimal native MOD proof of concept. Keep all milestones evidence-based; no implementation, IPA patch, signing, install, or in-game success is claimed by this clarification.


## BeMod Voice Chat interoperability requirement — 2027-01-01

User explicitly requires BeMod Voice Chat to communicate bidirectionally with players using the existing Java Edition Simple Voice Chat mod, not merely provide Bedrock-only voice chat.

Required product behavior:
- Bedrock iOS player can transmit voice to Java players using Simple Voice Chat.
- Bedrock iOS player can receive Java Simple Voice Chat players' voice.
- Proximity/spatial audio, mute/deafen, per-player volume, and voice settings remain BeMod features.
- Preserve compatibility with existing Simple Voice Chat server deployments where technically possible; do not require every Java player to install a new client unless unavoidable and clearly disclosed.

Technical constraints discovered in official/community documentation:
- Simple Voice Chat is Java Edition-only; its FAQ explicitly says Bedrock Edition is not supported by the existing mod. Both the Java client and server side need compatible SVC components for normal SVC client features; default voice transport uses a separate UDP port (commonly 24454), not Minecraft's ordinary game connection.
- Therefore BeMod must implement a Bedrock-side client/interoperability adapter, including SVC-compatible handshake/session, packet formats, codec/audio framing, authentication/encryption, and spatial/mute behavior as appropriate to the target SVC version. Do not assume implementing UDP alone gives compatibility.
- Investigate an interoperability gateway approach as an alternative to direct SVC protocol implementation. Sonus is an existing server/proxy-side project advertising Simple Voice Chat protocol support and a WebRTC-based web frontend; evaluate whether a supported WebRTC endpoint could serve BeMod iOS while Java players continue using SVC. This is research only; do not claim Sonus already supports BeMod or Bedrock clients.
- Simple Voice Chat project listing reports ARR licensing. Do not copy or redistribute its implementation code without permission. Implement against documented/legitimately available protocol specifications and respect its license/terms; verify exact source/license before any code reuse.

Research sources:
- Simple Voice Chat FAQ: https://dev.modrepo.de/minecraft/voicechat/faq (states Java-only / not Bedrock)
- Simple Voice Chat server setup: https://dev.modrepo.de/minecraft/voicechat/wiki/server_setup (separate UDP setup)
- Simple Voice Chat project listing: https://modrinth.com/mod/simple-voice-chat (features and licensing metadata)
- Sonus interoperability project: https://github.com/MinceraftMC/Sonus (advertises Simple Voice Chat protocol and WebRTC browser support)

Status: interoperability requirement accepted; no voice capture, codec, networking, SVC protocol adapter, gateway integration, or device test has been implemented. Next research: inspect Sonus/WebRTC integration and official SVC protocol documentation/versioning, then choose a feasible bridge architecture before writing audio code.


## 2027-01-01 — HynisLoader 1.4.3 binary inspection checkpoint

The user downloaded `libhynisloader.dylib` to a-Shell `~/Documents` using Python (curl is unavailable). Size 89,952 bytes; SHA-256 `93cd62db3f9afacbafd276879f8605645ec02eccd64bc237062ae283472f2c73`, matching the official release digest. Read-only Mach-O parse: 64-bit ARM64, MH_DYLIB, 28 load commands; install name `@rpath/libhynisloader.dylib`; iOS min OS 14.0 / SDK 16.5; dependencies are libobjc, Foundation, CoreFoundation, UIKit, libSystem, CoreGraphics, QuartzCore, Security, and libz.1. RPATHs include `/var/jb/Library/Frameworks`, `/var/jb/usr/lib`, `@loader_path/.jbroot/Library/Frameworks`, and `@loader_path/.jbroot/usr/lib`, which are jailbreak/rootless-oriented clues requiring investigation for stock iOS use; they are not conclusive proof of incompatibility. LC_CODE_SIGNATURE references offset 88864, size 1088; signature validity was not checked. No IPA modification/injection/re-sign/install/launch and no runtime test. HynisLoader is only a narrow renderer file hook, not BeMod. BeMod's goal remains a genuine native Bedrock iOS MOD framework with an actual runtime-backed ModMenu; Java SVC interoperability remains a separate later track. Next proof: establish a reliable injection/re-sign workflow, then build an original version-pinned Minecraft-side shim that emits a marker, then prove one harmless game callback. Preserve original IPA; one verified step at a time.


## iOS native integration signing research checkpoint — 2027-01-01

Apple's iOS bundle rules distinguish supported embedded Frameworks from unsupported ordinary standalone third-party `.dylib` files. Frameworks must be embedded at the app's top level and signed as nested code. Linked third-party dynamic code must satisfy iOS signature validation and Team ID rules. The app bundle is read-only after installation, so MOD data must be stored outside it.

SideStore re-signs sideloaded apps with a development certificate; SideSign documents recursive signing of embedded frameworks and nested code. This is a possible pre-install packaging route, not proof that modified Minecraft IPA injection works. A framework must also be referenced/loaded by a real executable dependency or explicit call site; copying it into Frameworks is not enough.

OWASP guidance identifies FairPlay decryption as a separate prerequisite for patching App Store-derived binaries for non-jailbroken runtime instrumentation. The user's Minecraft IPA encryption state is unknown: earlier inspection did not read `LC_ENCRYPTION_INFO_64.cryptid`.

Next: perform a read-only cryptid and Mach-O header-padding inspection on the user's original IPA. Then test an original tiny framework in a controlled app before touching a duplicate Minecraft IPA. No IPA mutation or runtime test has occurred.

References: Apple bundle placement https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle ; Apple Platform Security https://support.apple.com/guide/security-pdf/app-code-signing-process-sec7c917bf14/web ; SideStore https://git.sidestore.io/SideStore/SideStore ; SideSign https://github.com/SideStore/SideSign ; OWASP https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0146/ .


## 2027-01-01 — Latest a-Shell reverse-engineering handoff: Objective-C and chained fixups

All findings below are read-only observations from the user's original Minecraft 1.26.71 IPA. They are leads, not proof of a supported MOD API.

- `__objc_classname` yielded 246 strings. Relevant names include `BedrockExtensions`, `ApplicationInit_Apple`, `minecraftpeViewControllerImpl`, `minecraftpeAppDelegate`, `GameControllerHandler_apple`, and `KeyboardAndMouseHandler_apple`.
- `BedrockExtensions` occurs once in the executable at file offset `0x10e662c5`.
- A broad scan of `__objc_methname` returned 297 matches; interesting names include `getMinecraftGame`, `mCreateGame`, `onAppInit`, `mApplicationInit`, `customExtensions`, `getCustomExtensions`, and `hasCustomExtensions`. The scan mixes selectors, ivars/properties, and unrelated SDK strings; no API/callability conclusion is established.
- `__DATA_CONST,__objc_classlist`: VM address `0x112116918`, size `0x570`, file offset `0x12116918`, i.e. 174 64-bit entries. Raw entries have not yet been resolved to Objective-C class structures.
- Main executable `LC_DYLD_CHAINED_FIXUPS`: file offset `0x122c4000`, size 699,328. Segment 2 uses pointer format 2 (`DYLD_CHAINED_PTR_64`), page size 16,384, segment offset `0x11994000`, page count 481. Segment 3 also uses format 2, page size 16,384, segment offset `0x12118000`, page count 107.
- Segment 2's first 40 raw page-start entries were: `[0,0,0,0,0,0,0,0,0,8,0,8,0,8,16,0,0,16,0,0,0,16,0,0,0,16,8,0,0,65535,65535,65535,65535,65535,65535,15320,0,0,280,0]`. These remain raw, not fully decoded. Correction: the diagnostic value 481 printed as "page extras count" was actually the `page_count` field at offset +20; page starts begin at +22.
- Do not treat raw chained-fixup words as direct pointers/file offsets. Correctly decode page starts, multi-start entries, chain links, and pointer targets before resolving classlist entries.
- Neither `c++filt` nor `llvm-cxxfilt` is available in a-Shell; Python `cxxfilt` and `itanium_demangler` modules are absent. No installation attempted.
- A previous export-trie parser returned 3,689 unique names, equal to the reported defined-symbol count; exact one-to-one equivalence has not been proven.
- A prior keyword scan returned 1,889 text/code candidates and 488 data candidates, but its broad data address interval was incorrect. Do not rely on the data classification or its count.
- Next: parse the segment-2 page-start and multi-start encoding correctly for `DYLD_CHAINED_PTR_64`; then resolve `__objc_classlist`, identify the class structure for `BedrockExtensions`, and inspect its method list. Keep this read-only.
- State remains static analysis only: no BeMod loader/runtime build, no IPA modification/re-sign/install/launch, no verified game callback, no MOD load, and no in-game test.

## 2027-01-01 — Latest Objective-C category finding

The first category in `__DATA_CONST,__objc_catlist` was resolved read-only from the original Minecraft 1.26.71 IPA:

- Category name: `BedrockExtensions`.
- Category structure file offset: `0x12118318`.
- Its `class` field is a chained bind pointer with import ordinal 5339 (`0x14db)); chained-fixups import resolution identifies `_OBJC_CLASS_$_NSData`.
- Thus `BedrockExtensions` is an Objective-C category on Foundation `NSData`, not a standalone Minecraft class or registered protocol.
- Instance method list at file offset `0xfbd7b18`: `entsizeAndFlags=0x8000000c`, count 1, relative 12-byte entry.
- Type encoding: `@16@0:8`; selector: `toHexadecimalUTF8String`; relative IMP file offset: `0x157b0`.
- Bytes at the IMP location look like ARM64 instructions, but no disassembly/behavior proof has been performed.
- Treat this as a utility category, not a discovered MOD API. It does not exclude other Minecraft-specific extension points.
- Next investigation: resolve remaining categories and inspect concrete references/call sites for `ApplicationInit_Apple`, `getMinecraftGame`, `mCreateGame`, `onAppInit`, and `customExtensions`.
- Overall state is unchanged: read-only static IPA analysis only; no BeMod loader/runtime build, IPA modification/sign/install/launch, confirmed callback, or MOD runtime test.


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
