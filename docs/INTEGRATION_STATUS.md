# Direct Minecraft integration status

Date: 2027-01-02
Branch: `work/overlay-layout-hardening`

## Goal

The primary path is direct integration into the user's Minecraft Bedrock iOS app.
A separate test app is not the product target. The first acceptance milestone is
a BeMod image-load marker inside the Minecraft process; the next is one verified,
harmless Minecraft callback. No Minecraft API or MOD runtime is claimed yet.

## Read-only observations from the user's local IPA

Target archive:
`Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa`

- App executable: `Payload/minecraftpe.app/minecraftpe`
- Bundle ID: `com.mojang.minecraftpe`; version 1.26.71; minimum iOS 14.0.
- Main executable is ARM64 Mach-O, with 52 load commands.
- Existing rpath: `@executable_path/Frameworks`.
- Existing embedded frameworks: HttpClient, MinecraftSwift,
  PlayFabMultiplayerFramework_iOS, Xal, and xsapi-c.
- The load-command area ends at file offset `0x18f0`. The user verified that
  bytes through `0xbfff` are zero; the first `__TEXT,__text` section begins at
  `0xc000`. This suggests header padding may be sufficient for an additional
  load command, but it is not yet a proof that patching is safe.
- The executable's CodeDirectory reports version `0x20400`, SHA-256 hashes,
  4-KiB code pages, and a code limit of 309,586,368 bytes.
- The archive contains outer and nested-framework CodeResources files but no
  `embedded.mobileprovision` member.

These are user-run, read-only inspections. The assistant has not received the IPA
bytes. No binary has been patched, signed, repackaged, installed, or launched.

## Platform constraints

Apple documents that iOS supports embedded third-party framework bundles, but
not ordinary standalone third-party dylibs. Dynamically linked third-party code
must satisfy iOS code-signing policy, including Team ID compatibility with the
main executable. See:

- https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle
- https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/Procedures/Procedures.html
- https://support.apple.com/guide/security/app-code-signing-process-sec7c917bf14/web

Therefore, do not treat a loose `.dylib` copied into the app as a supported
solution. The intended packaging target is an embedded `.framework`, signed
consistently with the re-signed Minecraft app. SideStore capability and this
specific app's install/launch success remain unverified.

## Bootstrap source added

- `Sources/BeModBootstrapEntry/BeModBootstrapEntry.c`: C image constructor
  emits `[BeMod] native image constructor executed` using Apple's unified log
  on Apple platforms. It also sets a process-local atomic load marker.
- `Sources/BeModBootstrapEntry/include/BeModBootstrapEntry.h`: C interface
  exposing the marker as a link anchor.
- `Sources/BeModBootstrap/Bootstrap.swift`: Swift explicit initializer checks
  the C marker before reporting initialization.
- `Package.swift`: the dynamic bootstrap product includes both Swift and C
  targets so the constructor object is referenced by the Swift target.

GitHub writes were fetched back and verified. This is source-level verification
only. No Apple-platform build has been run. The Swift Package dynamic product
has not yet been proven to produce the exact iOS `.framework` bundle required
for embedding; framework packaging, install name, exported symbols, and signing
are still open work.

## Next actions

1. Build the C/Swift bootstrap for iOS ARM64 with an Apple toolchain.
2. Package it as a proper `BeMod.framework` (not a loose dylib); inspect its
   Mach-O file type, `LC_ID_DYLIB`, dependencies, exported symbols, and minimum OS.
3. Verify the framework's signature can be aligned with the main app's signing
   identity through the actual SideStore signing path.
4. Only then prepare a copy of the IPA and test the main executable dependency
   patch. Preserve the original archive.
5. Verify installation and launch before claiming the constructor ran in Minecraft.

## Explicitly not done

- No `LC_LOAD_DYLIB` command has been inserted.
- No IPA or executable has been modified.
- At the time of this initial status entry, no BeMod iOS framework had been built. A later CI build and user-side structural inspection are recorded below.
- No code signing or SideStore install has been attempted.
- No Minecraft process marker, callback, MOD lifecycle, or ModMenu has been
  verified.


## 2027-01-01 — User-side inspection of the packaged iOS framework

The Xcode-built artifact from the successful iOS validation workflow was downloaded
and extracted by the user on iPhone, then copied to a-Shell. The following
read-only checks were run by the user against
`~/Documents/BeModBootstrap.framework`:

- Bundle executable: `BeModBootstrap`; size 87,328 bytes.
- Info.plist size: 758 bytes; bundle identifier
  `ios-mcbe.BeModBootstrap`; minimum OS `16.0`.
- Mach-O magic `0xfeedfacf` (64-bit little-endian Mach-O).
- CPU type `0x0100000c` (ARM64); file type `6` (`MH_DYLIB`); 24 load commands.
- `LC_ID_DYLIB`: `@rpath/BeModBootstrap.framework/BeModBootstrap`.
- No `LC_RPATH` or `LC_CODE_SIGNATURE` command was printed by the user's
  parser. The artifact was built with code signing disabled, so it is expected
  to require signing as part of a legitimate host-app signing workflow.
- Dylib dependencies observed: Foundation, libobjc.A.dylib, libSystem.B.dylib,
  and libswiftCore.dylib.

Evidence boundary: these are user-run structural inspections, not cryptographic
signature validation or an iPhone runtime load test. The artifact's format and
install name are consistent with an embedded framework, but the framework has
not been embedded in Minecraft, signed with the host app, installed, or loaded
in the Minecraft process.

The active working branch remains `work/overlay-layout-hardening`; the
successful CI framework build is commit `689e2e5d213881f61630acec8779a062005ede0d`.
The original Minecraft IPA remains untouched.

### Next gate

Before changing any IPA bytes, build a **read-only integration preflight** that
checks the exact target IPA identity, executable hash, existing framework
layout/rpath, and the candidate framework metadata. It must reject mismatches
and produce a report only. No Mach-O load-command patching or re-signing should
be attempted until the SideStore signing/entitlement path and a recoverable
working-copy workflow are established.


## 2027-01-01 — Read-only IPA integration preflight implementation

Added `scripts/ipa-integration-preflight.py`. It reads the IPA directly as a ZIP
without extracting or modifying members and validates the exact expected
Minecraft bundle ID, app version, executable name, executable SHA-256, Mach-O
ARM64/execute type, UUID, iOS build platform, and existing
`@executable_path/Frameworks` rpath. It also validates the candidate framework
bundle ID, executable, ARM64/dylib type, iOS build platform, and exact install
name. Any mismatch fails closed.

Added `tests/test_ipa_integration_preflight.py` with synthetic Mach-O fixtures
covering valid metadata, wrong architecture, truncated headers, and invalid
load-command sizes. CI runs Python syntax validation and these unit tests.

This preflight is deliberately read-only. It does not patch load commands,
extract the IPA, change entitlements, sign, repackage, install, or launch
anything. The user's IPA bytes are not available in the GitHub runner, so a
real-archive preflight has not yet been run. A passing synthetic parser test
does not prove the actual IPA will pass; the next step requires the user's
local IPA and framework paths in a-Shell.


## 2027-01-01 — GitHub Actions runner dispatch investigation and CI consolidation

The validation workflow was reviewed after repeated jobs were cancelled before
any step ran. The run history distinguishes two behaviours:

- Several runs were cancelled within seconds while commits were pushed rapidly.
  The workflow's per-ref concurrency group permits one running and one pending
  run; a newer pending run can replace an older pending run even when
  `cancel-in-progress: false`. This explains rapid pending-run cancellations,
  not the longer failures below.
- Runs #25, #30, and #31 had macOS jobs wait approximately 15 minutes and then
  cancel with runner ID `0` (or no runner ID) and zero executed steps. By
  contrast, run #19 completed both macOS jobs successfully, including the
  framework build and artifact upload. The failure pattern points to hosted
  runner acquisition/dispatch before checkout, rather than a compiler or
  project test failure. The available job records do not expose a definitive
  cancellation reason, so runner-capacity/dispatch remains the leading
  explanation, not a proven root cause.

The account usage figures inspected during this investigation showed no billed
Actions usage or exhausted macOS minutes. Public GitHub community reports from
late December 2026 describe similar macOS hosted-runner queue/acquisition
problems, including jobs cancelled before their first step. This is supporting
context only; it does not establish that those reports and these specific runs
share one incident.

### Workflow adjustment

Commit `fdfc8bd0eedc64e30d631666918cb07bb12cd2ba` changes
`.github/workflows/ios-validation.yml` as follows:

- Python syntax validation and the read-only Mach-O parser unit tests now run
  on `ubuntu-latest`.
- Swift package tests and the iOS ARM64 framework build/package run sequentially
  in one `macos-15` job, reducing the workflow from two simultaneous macOS
  runner requests to one.
- Framework archive and artifact upload remain in the same macOS job.
- The existing per-ref concurrency policy is retained. It avoids cancelling an
  already-running job, but GitHub may still replace an older pending run when
  a newer run enters the same group.

No application source, IPA, executable, signing configuration, or device state
was changed as part of this CI adjustment. The workflow change itself has not
yet been validated by a completed run; do not infer that runner availability
has been fixed until the new run executes its steps and finishes successfully.


## 2027-01-01 — UIKit menu shell and explicit host-view attachment seam

The working branch now includes:
- `BeModMenuPanelView` with a Mods status page that explicitly reports the
  runtime is not connected, and a Settings page backed by
  `BeModSettingsStore`.
- Floating overlay shortcuts that open those pages, and a close action.
- A settings-change callback that applies the saved menu scale to the floating
  controls immediately.
- `BeModOverlayInstaller.install(in:)` / `uninstall(_:)` as an explicit
  main-actor API for attaching the overlay to a UIView already obtained by a
  host integration.

This is a UI shell and attachment seam only. The installer does not discover
Minecraft's private controller, and no verified code currently obtains the
correct Minecraft-owned UIView or calls the installer from the Minecraft
process. The previously identified Objective-C controller class names and
method addresses do not by themselves establish a safe UIKit lifecycle hook.
Do not add a guessed method swizzle or call stripped native helpers to bridge
this gap.

The panel and settings code have been source-reviewed after the first pass.
The settings scale propagation issue was corrected. However, no successful
CI compile/test has yet validated these UIKit changes, and no iPhone UI,
touch pass-through, controller lifecycle, IPA packaging, signing, installation,
or in-game behavior has been tested. Recent Actions runs were repeatedly
cancelled while newer commits replaced pending runs; the newest run must finish
before treating these changes as compiled or tested.

### Remaining integration gate

Before implementing automatic attachment, establish from the exact Minecraft
1.26.71 binary and runtime evidence:
1. the concrete UIView owned by the active game controller;
2. a safe, repeatable point on the main thread after that view exists;
3. a teardown path before controller/view destruction and game shutdown;
4. proof that UIKit overlay hit-testing preserves Minecraft's underlying
   touch path, including gesture recognizers and Metal input forwarding.

Until these are proven, the explicit installer must remain caller-driven and
must not be described as an in-game integration.


## 2027-01-02 — Bootstrap now links the UIKit overlay integration API

After the successful Run #57 validation and structural inspection of its ARM64
Bootstrap framework, the package graph was updated so the dynamic
`BeModBootstrap` target depends on `BeModCore`. This makes the UIKit overlay
implementation part of the bootstrap target's link graph instead of leaving it
as an unrelated SwiftPM library product.

The bootstrap module now exposes `BeModHostIntegration.installOverlay(in:scale:settingsStore:)`
and `uninstallOverlay(_:)` on UIKit platforms. These are explicit main-actor
entry points for a host integration that has already obtained the correct live
Minecraft-owned UIView. `BeModOverlayInstaller.install` also accepts an
injected `BeModSettingsStore`, so the host can select its authorized
UserDefaults domain/key rather than being forced to use the default store.

This change does **not** discover Minecraft's UIView, install a controller
lifecycle hook, or call the API automatically. The runtime attachment gate
remains open. The updated package and framework must pass a new iOS build before
the resulting artifact can be considered verified. The earlier Run #57
artifact does not contain these new changes.


## 2027-01-02 — Run #61: BeModCore linked into the iOS Bootstrap framework

GitHub Actions run #61 (commit `3ec68bac759a85f6a150c260a4d52f95daf66124e`)
completed successfully. Both the Ubuntu read-only IPA preflight tests and the
macOS Swift package tests / iOS ARM64 framework build / archive / artifact
upload steps passed.

The resulting artifact `bemod-ios-arm64-framework` (artifact ID
`18439883857`) was downloaded and inspected in the build environment:

- Framework executable is an ARM64 Mach-O dynamic library for iOS.
- Framework bundle ID: `ios-mcbe.BeModBootstrap`.
- Minimum OS: iOS 16.0.
- Install name: `@rpath/BeModBootstrap.framework/BeModBootstrap`.
- UIKit and CoreGraphics are linked.
- Export trie includes the Swift `BeModHostIntegration.installOverlay` and
  `uninstallOverlay` entry points.
- The binary symbol table contains BeModCore overlay panel and layout code,
  confirming BeModCore is linked into this framework rather than merely built
  as an unrelated package product.
- Framework executable SHA-256:
  `3f5010eaec74a92b387402a0dfe0e50c5b5779ec59491f9b60d4f246fa5ec8f2`.

This verifies the new framework build and static contents only. It does not
prove that the framework has been embedded or signed inside Minecraft, nor that
the explicit host-view attachment API has been called in the Minecraft process.
Automatic Minecraft UIView discovery, lifecycle hookup, runtime callback,
IPA modification, signing, installation, and in-game behaviour remain
unverified.


## 2027-01-02 — Idempotent overlay attachment

A source review found that repeated calls to the explicit installer would
previously add multiple overlay instances to the same host view. The installer
now associates one overlay with each host UIView using Objective-C associated
objects. Repeated installation returns and re-fronts the existing instance;
uninstallation clears the association only when it refers to the overlay being
removed. If an associated overlay was externally detached, a subsequent
install reattaches that same instance rather than creating a duplicate.

This is a defensive improvement to the explicit attachment seam. It does not
identify the correct Minecraft UIView, establish a UIKit lifecycle callback,
or make attachment automatic. The change is awaiting CI compilation and tests.


## 2027-01-02 — Keep the floating menu entry point reachable

A UI review found a dead-end setting: disabling "Show menu shortcut" hid the
only control that can expand the collapsed overlay. After closing the panel,
the user could no longer reopen Settings or Mods. The setting row and the
visibility binding were removed. The floating Be toggle now remains visible,
consistent with `BeModOverlayModel.toggleIsVisible`, and the Settings page
explains why it stays available. The legacy Codable preference field remains
in the settings model for compatibility with previously stored preferences,
but no longer hides the only menu entry point.

This is a UI reachability fix; it does not change Minecraft view discovery or
the explicit host attachment boundary. CI validation is pending for this
source revision.


## 2027-01-02 — Read-only Objective-C metadata decoder added

The earlier class-list extraction identified the following class VM addresses
for this exact IPA, but the prior relative-method-list decoding attempt did
not produce trustworthy selector names or IMPs:

- `minecraftpeViewControllerImpl`: `0x1000011212e3e0`
- `minecraftpeViewController`: `0x1000011212e750`
- `EAGLView`: `0x1000011212e840`

Added `scripts/inspect_objc_class_metadata.py`. It accepts the IPA directly,
maps VM addresses through ARM64 `LC_SEGMENT_64` file-backed ranges, follows
class data to `class_ro_t`, and reports instance methods, class methods,
ivar names/types/offsets, and superclass/metaclass addresses. It handles both
absolute and relative method-list entries, including direct and indirect
relative selector references. It only reads the IPA and prints metadata.

Added synthetic tests for direct relative selectors, indirect selector
references, method IMP decoding, and ivar type/offset decoding. CI now
compiles both inspection scripts and discovers all Python tests. These tests
validate the decoder against synthetic structures only; they do not establish
that the target IPA's pointer fixups or metadata layout are fully supported.

The decoder deliberately requires known class VM addresses rather than
guessing class-list pointer fixups. Its first target is to resolve the three
previously identified classes and then inspect the superclass address printed
for `minecraftpeViewController`. No decoded method or IMP should be used as a
hook until the output is cross-checked against independent metadata evidence.


The class-address parser was additionally hardened for the high pointer bits
present in the previously recorded addresses (for example,
`0x1000011212e3e0`). It strips the high authentication/tag bits before
mapping the address into the Mach-O's 48-bit VM range, and a synthetic test
covers this normalization. This is a decoding accommodation, not proof that
every pointer in the target binary is already fixed up or safely dereferenceable.

## 2027-01-02 — User-side Objective-C metadata confirmed for Minecraft 1.26.71

The user reran the corrected read-only inspector against the exact IPA and
confirmed that the three previously known class addresses now resolve to
coherent Objective-C metadata:

- `minecraftpeViewControllerImpl` at `0x11212e3e0`; its one listed instance
  method is `awakeFromNib` (IMP `0x10000c000`).
- `minecraftpeViewController` at `0x11212e750`; its 20 instance methods
  include `viewDidLoad` (IMP `0x10001b974`), image/document picker methods,
  orientation/pointer-lock methods, and `createPlatform`. Its three ivars are
  `mFilePickerSettings` (offset 824), `_documentPickerVC` (840), and
  `_imagePickerPopoverController` (848).
- `EAGLView` at `0x11212e840`; its 10 instance methods include
  `layoutSubviews`, framebuffer/context methods, and
  `isMultipleTouchEnabled`. Its seven ivars describe framebuffer dimensions,
  renderbuffer IDs, view scale, and an `EAGLContext`.

The user output also reports `minecraftpeViewController`'s superclass address
as `0x11212e7c8`. This is the next class metadata target to inspect. The
`EAGLView` superclass field was reported as `0x1514`, which is not treated
as a resolved Objective-C class pointer without further validation.

This confirms the selector names and metadata layout are now being parsed
coherently for these three supplied class addresses. It does **not** prove that
`viewDidLoad` is safe to swizzle, that the IMP is callable, or that the
controller owns the actual game-rendering view. No method implementation has
been disassembled or executed. No lifecycle hook, automatic UIView discovery,
IPA modification, signing, installation, or in-game overlay has been completed.

### Next inspection

Inspect the reported superclass at `0x11212e7c8`, then trace the controller's
view creation/attachment path and the EAGLView ownership relationship using
read-only binary evidence before choosing any hook point.

## 2027-01-02 — User-side superclass metadata confirms UIKit lifecycle and view fields

The user inspected the superclass address reported by
`minecraftpeViewController`: `0x11212e7c8`. The address resolves to
`minecraftpeViewControllerBase` and exposes 63 instance methods and 19 ivars.

Relevant confirmed method metadata:

- UIKit lifecycle: `viewWillAppear:`, `viewWillDisappear:`,
  `viewDidLoad`, `viewDidUnload`, and `viewDidLayoutSubviews`.
- Game-view lifecycle: `initView`, `releaseView`, `startAnimation`,
  `stopAnimation`, `drawFrame`, and `swapBuffers`.
- Input: `touchesBegan:withEvent:`, `touchesMoved:withEvent:`,
  `touchesEnded:withEvent:`, and `touchesCancelled:withEvent:`.
- Main-thread dispatch: `enqueueForMainThread:` and
  `getMainThreadQueue`.

Relevant ivars and declared Objective-C types:

- `_keyboardView`: `ShowKeyboardView *`, offset 168.
- `_pointerView`: `UIView *`, offset 176 (0xb0).
- `context`: `EAGLContext *`, offset 8.
- `displayLink`: `CADisplayLink *`, offset 120.
- `_minecraftGame`: unique_ptr to `IMinecraftGame`, offset 16.
- `_platform`: unique_ptr to `AppPlatform_apple`, offset 24.

This is stronger static evidence that the base controller participates in
UIKit lifecycle and owns a UIView-typed pointer field. It still does not prove
that `_pointerView` is the main EAGL game-rendering view, that it is safe to
overlay, or that the ivar is populated at a particular lifecycle stage.
The actual EAGLView ownership/attachment relationship must be established
before using this field.

The reported superclass pointer `0x153b` is not a valid file-backed class
address in the current inspection and is not interpreted as a resolved
superclass. No swizzling, pointer dereference in a live process, IPA patch,
signing, install, or runtime test was performed.

### Next evidence-gathering step

Use read-only disassembly/xref analysis of the verified implementations of
`initView`, `releaseView`, `viewDidLoad`, and `viewDidLayoutSubviews`
to identify where the controller creates, stores, adds, and removes its UIKit
views. Cross-check the `_pointerView` ivar references and EAGLView class
references. Do not choose a hook based on method names or IMP addresses alone.


## 2027-01-02 — Dependency-free ARM64 method inspection

The user's a-Shell environment has no `llvm-objdump`, `otool`, or `objdump`.
Added `scripts/inspect_arm64_methods.py`, a read-only Python inspector that
extracts Objective-C method IMPs from the target ARM64 Mach-O inside the IPA
and prints a conservative subset of AArch64 instructions. Unknown instruction
words are retained as raw `.word` values; this is not a complete disassembler.
It does not modify or extract the IPA.

CI Python syntax validation now includes this script. The next local inspection
targets `initView`, `releaseView`, `viewDidLoad`, and
`viewDidLayoutSubviews` in `minecraftpeViewControllerBase`, then checks
whether the resulting instruction evidence identifies the actual game view.
No hook target or view identity is inferred from method names or ivar types
alone.

## 2027-01-02 — First automatic UIKit attachment path (source added; build pending)

Added a version-pinned UIKit lifecycle attachment attempt for the inspected
Minecraft 1.26.71 class metadata:

- BeModBootstrapEntry/MinecraftUIKitHook.c looks up
  minecraftpeViewController at runtime and refuses installation unless
  it is a UIViewController subclass.
- It installs a subclass-local viewDidLayoutSubviews implementation,
  preserving and calling the previous implementation before reading the
  controller's view property.
- The view pointer is passed to the exported Swift bridge, which attaches the
  existing BeMod overlay on the main actor. The installer remains idempotent.
- The C image constructor schedules hook installation on the main queue.
- The framework build script now requires both new C/Swift bridge symbols.

This is the first concrete automatic attachment implementation in the
repository, rather than an explicit-only installer API. It is NOT yet
validated: no CI compile, framework artifact inspection, patched IPA,
signature, SideStore install, or in-game launch has succeeded for this change.
The selected controller class and callback are based on Objective-C metadata;
the runtime subclass check and method-preservation path are fail-closed, but
the actual controller view may still be a wrapper rather than the final render
surface. A successful hook install log and visible in-game overlay are required
before claiming connection.

The hook currently attaches to UIViewController.view, not the private
_pointerView ivar. This avoids assuming that _pointerView is the Metal
render view. If the overlay appears but is obscured or receives no appropriate
touches, the next step is runtime view-hierarchy evidence, not a guessed
pointer offset or another blind hook.

### Immediate verification gates

1. Complete the macOS CI build and Swift tests; resolve compiler/linker issues.
2. Inspect exported symbols and the new framework's Objective-C/runtime
   dependencies.
3. Confirm the C constructor and lifecycle hook logs in a signed Minecraft
   process.
4. Only after a safe test-copy and signing route is confirmed, patch the
   executable's load command, embed the framework, re-sign nested code, and
   install with SideStore.
5. Confirm Minecraft launches and the overlay actually appears in-game.

The original IPA remains untouched. No IPA patch, signing, installation, or
runtime success is claimed.


## 2027-01-02 — Objective-C class_rw_t resolution hardening

The ARM64 method inspector's previous implementation treated
`class_t.data` as a direct `class_ro_t` pointer. That assumption is not
valid for every realized Objective-C class: the data pointer can refer to a
`class_rw_t`, whose `ro` pointer is at offset +24 in the 64-bit objc4
layout. The old parser could therefore interpret unrelated runtime fields as
the class name and method-list pointers, producing unresolved selectors.

Both `inspect_arm64_methods.py` and `inspect_objc_class_metadata.py` now
try the direct `class_ro_t` interpretation and then the realized
`class_rw_t.ro` interpretation. A candidate is accepted only after its
class-name string and method-list header pass bounds/shape checks. The ARM64
inspector also validates the requested class name and rejects unresolved
selectors rather than printing misleading method output.

Synthetic regression tests now cover direct and realized class layouts,
relative selector/IMP decoding, and rejection of a mismatched expected class.
These tests establish parser behaviour on controlled memory fixtures only.
The user's actual IPA has not yet been re-run with this revision, so target
class resolution and any IMP addresses remain unverified. No hook target is
approved by this metadata work.


### Layout-offset correction

A cross-check against Apple's current open-source objc4 header found that the
current `class_rw_t` stores its `ro_or_rw_ext` pointer at offset +8 (after
the flags/witness/index fields), not +24. Older objc4 layouts also place the
`ro` pointer at +8 after flags/version. The earlier +24-only assumption in
the first pass was therefore too narrow. Both inspectors now probe +8 first
and retain +24 as a compatibility candidate, accepting only candidates whose
class name and method-list header validate. Synthetic fixtures were corrected
to model the +8 layout. This is still not proof of the exact pointer encoding
or fixup state in the user's Minecraft executable; the actual IPA run remains
the decisive next check.
