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
python3 -c "import zipfile,glob; p=glob.glob('*.ipa'); print('\n'.join(p)); z=zipfile.ZipFile(p[0]); print('\n'.join(n for n in z.namelist() if n.startswith('Payload/') and (n.endswith('.app/Info.plist') or '/Frameworks/' in n)))"
```

Do not assume the first glob result is the desired IPA if multiple files are present. If there are multiple IPAs, specify the exact filename in the command.

To inspect the app's Info.plist without modifying the IPA, use Python's zipfile to read the exact `Payload/*.app/Info.plist` member. Do not infer the bundle directory name; list it first.

### Integration constraints

1. Do not overwrite the original IPA. Keep an untouched source copy.
2. Inspect the actual IPA layout before choosing any insertion path. Confirm app bundle name, executable, Frameworks directory, embedded frameworks, architectures, and minimum OS.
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
python3 -c 'import zipfile,plistlib; p="Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"; z=zipfile.ZipFile(p); apps=sorted({n.split("/")[1] for n in z.namelist() if n.startswith("Payload/") and len(n.split("/"))>2 and n.split("/")[1].endswith(".app")}); print("APP BUNDLES:",apps); [(lambda d: print("\nAPP:",a,"\nExecutable:",d.get("CFBundleExecutable"),"\nBundle ID:",d.get("CFBundleIdentifier"),"\nVersion:",d.get("CFBundleShortVersionString"),"\nMinimum OS:",d.get("MinimumOSVersion"),"\nFrameworks:",[n for n in z.namelist() if n.startswith("Payload/"+a+"/Frameworks/") and n.count("/")==4][:40]))(plistlib.loads(z.read("Payload/"+a+"/Info.plist"))) for a in apps]'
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

Next inspection should remain read-only: enumerate all app-bundle paths, inspect framework Info.plists and executable Mach-O architectures/load commands if tooling permits, and inspect existing embedded dynamic libraries. Do not assume a framework can be loaded merely because it is present. Confirm iOS signing and loader constraints before selecting an integration design.


## Verified IPA binary/framework inspection — 2027-01-01

User ran a second read-only inspection in a-Shell using Python `zipfile` and `plistlib`.

Exact command:
```sh
python3 -c 'import zipfile,plistlib; z=zipfile.ZipFile("Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"); names=z.namelist(); print("=== DYNAMIC LIBRARIES ==="); print("\\n".join(n for n in names if n.endswith(".dylib"))); print("\\n=== FRAMEWORK DETAILS ==="); fs=sorted(set(n.split("/")[3] for n in names if n.startswith("Payload/minecraftpe.app/Frameworks/") and len(n.split("/"))>4)); [(lambda p: print(p, plistlib.loads(z.read(p)) if p in names else "NO PLIST"))("Payload/minecraftpe.app/Frameworks/"+f+"/Info.plist") for f in fs]; print("\\n=== MACH-O MAGIC ==="); paths=["Payload/minecraftpe.app/minecraftpe"]+[ "Payload/minecraftpe.app/Frameworks/"+f+"/"+f.removesuffix(".framework") for f in fs]; [(print(p, z.read(p)[:4].hex()) if p in names else print(p,"NOT FOUND")) for p in paths]'
```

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

Next: if a-Shell has a usable Mach-O inspection tool/library, inspect architectures, LC_BUILD_VERSION/LC_VERSION_MIN_IPHONEOS, LC_LOAD_DYLIB, LC_RPATH, and signature presence. Do not infer arm64 from the four-byte magic alone.


## a-Shell tool availability check — 2027-01-01

User checked for Mach-O inspection tools:
- `which otool`, `which llvm-objdump`, and `which file` were attempted, but a-Shell returned `which: command not found` for each. This means the `which` command itself is unavailable; it does not conclusively prove the target tools are absent.
- Python check `importlib.util.find_spec('lief')` returned `False`; Python package `lief` is not installed.
- IPA remains unmodified.
- Next inspection approach: use Python standard library to inspect Mach-O 64-bit headers and load commands directly from ZIP entries, avoiding package installation. If needed, use `shutil.which` in Python to check whether `otool` / `llvm-objdump` / `file` are on PATH.


## Mach-O header quick check — 2027-01-01

User ran this one-line Python command in a-Shell:
```sh
python3 -c 'import zipfile,struct,shutil; z=zipfile.ZipFile("Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"); p="Payload/minecraftpe.app/minecraftpe"; b=z.read(p); h=struct.unpack_from("<IIIIIIII",b); print("=== MINECRAFT MACH-O ==="); print("CPU:",hex(h[1]),"Type:",h[3],"Load commands:",h[4]); print("=== AVAILABLE TOOLS ==="); [print(x,shutil.which(x)) for x in ("otool","llvm-objdump","file")]; print("=== IPA SIZE ===",len(b))'
```

Exact observed output:
- CPU field: `0x100000c` = ARM64 CPU type.
- Mach-O file type: `2` = MH_EXECUTE (main executable).
- Number of load commands: `52`.
- `shutil.which` returned `None` for `otool`, `llvm-objdump`, and `file` (not found on PATH).
- Main executable byte length: `312005344`.
- This header check was for the main app executable only. Framework architectures and dependencies have not yet been parsed.
- The prior four-byte magic for main app and framework executables was `cffaedfe`.
- IPA remains untouched; no extraction, modification, signing, repackaging, install, or launch was performed.

Next: parse the main executable's 52 Mach-O load commands from the ZIP with a compact one-line Python command, then repeat for embedded frameworks if needed.

## Main executable load-command inspection — 2027-01-01

User successfully ran the Python Mach-O load-command parser in a-Shell against `Payload/minecraftpe.app/minecraftpe` inside the untouched IPA.

Observed:
- `LC_BUILD_VERSION`: tuple `(2, 917504, 1704192, 1)`. Platform value 2 is iOS; min OS `0x000e0000` = iOS 14.0; SDK `0x001a0000` = iOS 26.0; tool count 1.
- Strong dylib load commands (`LC_LOAD_DYLIB`, command `0xc`) include:
  - `@rpath/PlayFabMultiplayerFramework_iOS.framework/PlayFabMultiplayerFramework_iOS`
  - `@rpath/HttpClient.framework/HttpClient`
  - `@rpath/xsapi-c.framework/xsapi-c`
  - `@rpath/Xal.framework/Xal`
  - `@rpath/MinecraftSwift.framework/MinecraftSwift`
  - system frameworks/libraries: AudioToolbox, AVFoundation, CoreFoundation, CoreServices, OpenGLES, Photos, Security, StoreKit, CoreHaptics, Metal, Foundation, MetalKit, WebKit, CoreGraphics, CoreTelephony, SystemConfiguration, QuartzCore, UIKit, CoreText, ImageIO, GameController (weak load), UserNotifications (weak load), AppTrackingTransparency (weak load), plus libobjc.A.dylib, libz.1.dylib, libsqlite3.dylib, libc++.1.dylib, libSystem.B.dylib.
- `LC_RPATH`: `@executable_path/Frameworks`.
- `LC_CODE_SIGNATURE`: data offset 309,586,368; size 2,418,976 bytes.
- This confirms the main executable explicitly links the five observed embedded frameworks via @rpath. It does not yet prove signatures are valid, inspect framework imports, or reveal an available public plugin interface.
- The parser printed load command names using a compact command; weak dylib loads were printed under the same "DYLIB" label, but command hex `0x80000018` indicates weak load.
- No IPA modifications, signing, repackaging, SideStore installation, or launch occurred.

Next: inspect each framework executable's CPU type, load commands, dependent dylibs, rpaths, and code-signature range. Then inspect the main app's Objective-C class/selector and exported symbol strings only if useful, without patching the executable.

## Embedded framework Mach-O inspection — 2027-01-01

User successfully ran the Python standard-library parser in a-Shell for all five framework executables in the untouched IPA.

Observed for every framework:
- CPU type `0x100000c` = ARM64.
- File type `6` = MH_DYLIB (dynamic library).
- Each has a code-signature load-command range. This indicates an embedded signature blob is referenced, but does not prove cryptographic validity or compatibility after modification.

Per-framework results:

1. HttpClient
   - 23 load commands.
   - Self-ID load command: `@rpath/HttpClient.framework/HttpClient`.
   - Dependencies: Foundation, Security, CoreFoundation, CFNetwork, libSystem.B, libc++, libobjc.
   - Signature range: offset 5,160,512; size 40,640.

2. MinecraftSwift
   - 38 load commands.
   - Self-ID: `@rpath/MinecraftSwift.framework/MinecraftSwift`.
   - Dependencies include libc++, libSystem.B, CoreFoundation, Foundation, StoreKit, libobjc, Swift runtime libraries; weak links include several Swift libraries; `@rpath/libswift_Concurrency.dylib` is weak-linked.
   - RPATH: `/usr/lib/swift`.
   - Signature range: offset 145,440; size 1,488.

3. PlayFabMultiplayerFramework_iOS
   - 24 load commands.
   - Self-ID: `@rpath/PlayFabMultiplayerFramework_iOS.framework/PlayFabMultiplayerFramework_iOS`.
   - Dependencies: libc++, CFNetwork, UIKit, Security, Foundation, libSystem.B, CoreFoundation, libobjc.
   - RPATHs: `@executable_path/Frameworks`, `@loader_path/Frameworks`.
   - Signature range: offset 4,119,664; size 32,560.

4. Xal
   - 32 load commands.
   - Self-ID: `@rpath/Xal.framework/Xal`.
   - Dependencies include sqlite3, Network (weak), SystemConfiguration, zlib, AuthenticationServices (weak), CoreGraphics, Foundation, HttpClient, libc++, SafariServices (weak), Security, UIKit, WebKit, libSystem.B, CoreFoundation, libobjc.
   - RPATHs: `@executable_path/Frameworks`, `@loader_path/Frameworks`.
   - Signature range: offset 1,775,856; size 14,192.

5. xsapi-c
   - 26 load commands.
   - Self-ID: `@rpath/xsapi-c.framework/xsapi-c`.
   - Dependencies: CFNetwork, UIKit, Foundation, Xal, libc++, HttpClient, Security, libSystem.B, CoreFoundation, libobjc.
   - RPATHs: `@executable_path/Frameworks`, `@loader_path/Frameworks`.
   - Signature range: offset 2,042,864; size 16,288.

Interpretation:
- The five frameworks are ARM64 dynamic libraries, matching the main executable's ARM64 architecture.
- The dependency graph confirms Xal depends on HttpClient and xsapi-c depends on both Xal and HttpClient; MinecraftSwift depends on the bundled Swift concurrency dylib (weak link).
- The main app links the five frameworks by @rpath, but this does not establish a general plugin API or prove a new framework can be loaded without editing the app's load commands / using an existing supported loading mechanism.
- Signature load-command presence is not signature verification.
- No IPA extraction, mutation, binary patch, re-signing, repackaging, SideStore installation, or device launch occurred.

Next: inspect app bundle resources/Info.plist for URL schemes, extensions, embedded provisioning/profile and signing metadata; consider public Objective-C runtime metadata/exported symbols only if a safe read-only route is available. Avoid patching Minecraft binary until a concrete supported hook is identified.

## App Info.plist integration-point inspection — 2027-01-01

User ran a read-only plist/IPA ZIP inspection on the original, untouched Minecraft 1.26.71 IPA.

Observed:
- `CFBundleURLTypes` has two URL registrations:
  - `com.mojang.minecraftpe`: schemes `fb221094574568058` and `minecraft`.
  - `com.mojang.minecraftpe.xal`: scheme `ms-xal-000000004c17c01a`.
- `CFBundleDocumentTypes` registers Minecraft World (`com.mojang.minecraftpe.mcworld`), Resource Pack (`com.mojang.minecraftpe.mcpack`), World Template (`com.mojang.minecraftpe.mctemplate`), and Add-on (`com.mojang.minecraftpe.mcaddon`) as Viewer/Owner handlers.
- No `com.apple.security.application-groups` key was present.
- No Info.plist keys with `Extension` in their names were found.
- No `embedded.mobileprovision` member was found in the IPA ZIP.
- No `.appex/` or `.plugin/` bundle paths were found.

Interpretation:
- The app declares native document-import handling for existing Bedrock world/resource-pack/template/add-on file types. This is a possible route for supported Bedrock content, not evidence of a general BeMod plugin loader.
- No app extension/plugin bundle or app-group entitlement key was found in this plist/ZIP scan.
- Absence of embedded.mobileprovision in this archive does not establish whether the eventual installed/re-signed app will have a valid provisioning profile; SideStore signing behavior is a separate later validation.
- No plugin entry point, code injection mechanism, or BeMod integration point has been established.

No IPA modification, extraction, signing, packaging, installation, or device launch occurred. Next focused read-only check: scan the main executable's printable strings for a small set of dynamic-loading/plugin-related symbols/terms (`dlopen`, `dlsym`, `NSBundle`, `loadAndReturnError`, `plugin`, `mod`) as a clue only; strings are not proof of executable call paths.

## Main executable printable-string clue scan — 2027-01-01

User ran a read-only Python printable-ASCII string scan over the main executable, filtering for `dlopen`, `dlsym`, `NSBundle`, `loadAndReturnError`, `plugin`, and `mod`.

Observed:
- No clear matches for `dlopen`, `dlsym`, `NSBundle`, or `loadAndReturnError` appeared in the output.
- The broad substring `mod` produced many unrelated false positives (e.g. `model`, `module`, `Modulus`, language/Unicode metadata, graphics/game modes, and V8 module internals).
- No clear generic native plugin-loader string was identified.

Interpretation and limits:
- This printable-string scan provides no positive evidence of a generic native plugin loader or a named dynamic-loading API in the main executable.
- It is not proof those APIs are absent: imports may be indirect, stripped, statically linked, or represented without these strings. A string occurrence would not prove a reachable call path either.
- The output includes extensive V8 JavaScript/WebAssembly module runtime strings; these are not evidence that native iOS frameworks or Java JAR mods can be loaded.
- Do not pursue broad `mod` substring scans further. No reason to inspect unrelated engine strings.
- No IPA modification, signing, repackaging, install, or launch occurred.

Current practical conclusion: a generic native MOD-loading hook remains unconfirmed. Prioritize a supported integration route through Bedrock's existing pack/document import mechanisms or a controlled app-code integration strategy; do not patch binaries speculatively.

## Architecture decision discussion — creating our own Minecraft connection point (2027-01-01)

User correctly raised that, if Minecraft has no existing generic MOD/plugin entry point, the project may need to create one itself.

Decision / architecture framing:
- Yes: BeMod needs a defined bridge/connection point between Minecraft and the BeMod manager/runtime if no suitable existing hook exists.
- A bridge is not created merely by placing a framework in `Frameworks/`. Minecraft must actually load/call it, and the bridge must expose game lifecycle, UI, player/world context, events, and permitted capabilities.
- Separate three layers:
  1. **Entry point / loader**: how Minecraft starts BeMod code (existing supported Script API/pack route, or a deliberately engineered native hook).
  2. **Bridge API**: stable interface for lifecycle, UI actions, world/player events, permissions, and file/package management.
  3. **MOD adapters/runtimes**: Bedrock add-on/script support first; later distinct adapters for native iOS extensions or any Java-compatibility layer. Java Simple Voice Chat JAR is not directly executable by Bedrock/iOS and requires a substantial compatibility/protocol/audio bridge.
- Candidate low-risk first experiment: a Bedrock add-on/resource-pack prototype using supported Bedrock Script API and resource-pack UI capabilities, if supported by the exact target Minecraft build. This can validate pack import, script lifecycle/events, and in-game UI feasibility without modifying the main executable. It will not provide arbitrary native code execution or unrestricted filesystem access.
- If the desired always-visible top-left Settings and top-right MOD buttons cannot be implemented with supported pack/UI facilities, a native app-level hook may be required. Since the Minecraft source code is not available in this project, that would require careful binary-level engineering or another legitimate integration route, and may be fragile across updates and signing. Do not claim feasibility until a minimal proof is built and launched.
- Do not jump to binary patching yet. First verify exact-version Bedrock Script API and UI extension capabilities and implement a tiny proof-of-concept pack; keep the bridge API designed so a later native loader can replace the prototype backend.
- Preserve user's staged verification rule: one change at a time, test/import/start Minecraft after each stage, and record evidence. No IPA mutation, signing, installation, or launch has happened yet.