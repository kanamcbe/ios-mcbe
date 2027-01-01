# Mac-free iPhone development path

Date: 2027-01-01
Branch: `work/overlay-layout-hardening`

## Product decision

LiveContainer is a temporary development and validation environment only.
The product target remains a Minecraft IPA that installs and launches directly
from the iPhone home screen. BeMod must not depend on LiveContainer at runtime.

## Available user-side tools

- iPhone 16e / iOS 27.2.1
- a-Shell for local inspection, scripting, and file management
- SideStore for sideloading/signing experiments
- LiveContainer for temporary loader experiments and diagnostics

These tools do not provide Apple's iOS SDK or a supported Xcode build environment
on the phone. The plan therefore uses GitHub Actions on a macOS runner for
Apple-platform compilation, with a-Shell for local inspection and SideStore for
later installation tests.

## CI added

`.github/workflows/ios-validation.yml` performs two independent checks:

1. Runs the complete Swift Package test suite on macOS.
2. Cross-compiles the current `BeModBootstrap` dynamic product for
   `arm64-apple-ios16.0` using the iPhoneOS SDK, then uploads the resulting
   dynamic library as a short-lived diagnostic artifact.

The second output is deliberately labelled a compile-check artifact. SwiftPM's
dynamic library output is not yet accepted as the final embedded iOS
`.framework`. A proper framework bundle still needs to be packaged and
inspected for its Mach-O file type, install name, dependencies, exported C
symbols, minimum OS, and signing compatibility.

## Required next milestones

1. Obtain an actual successful Actions run and inspect its logs/artifact.
2. Create a proper iOS framework packaging target (not just a loose dylib).
3. Inspect the framework binary and verify `BeModInitialize` and
   `BeModGetStatus` exports.
4. Validate a harmless load marker in a controlled host before any Minecraft
   integration attempt.
5. Test the final direct-install IPA signing and launch path separately from
   LiveContainer.
6. Only after those gates pass, connect the evidence-backed Minecraft bridge
   and then the overlay/ModMenu.

## Non-negotiable verification boundaries

- A successful compile is not proof of successful framework loading.
- A successful load in LiveContainer is not proof of direct-install loading.
- A packaged IPA is not proof that iOS accepts its signature or entitlements.
- Do not modify the user's original IPA; all integration work must use a copy.
- No Minecraft private touch helper, C++ object, or guessed function pointer
  may be called merely because static analysis found its address.

At the time this plan was written, the new workflow had been committed but had
not yet been observed completing. No framework artifact, IPA, signature,
installation, or in-game behavior is claimed.
