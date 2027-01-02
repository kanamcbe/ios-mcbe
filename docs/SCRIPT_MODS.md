# BeMod script MOD format (v1)

The first file-based executable MOD runtime is JavaScriptCore, available on iOS and macOS. A MOD is an installed directory under the host's `Mods/` folder:

```text
Mods/
└── example.culling/
    ├── manifest.json
    └── main.js
```

Example `manifest.json`:

```json
{
  "formatVersion": 1,
  "identifier": "example.culling",
  "name": "Example Culling",
  "version": "1.0.0",
  "apiVersion": "1",
  "runtime": "javascriptcore",
  "entrypoint": "main.js",
  "hooks": [
    "minecraft.entity.should_render"
  ]
}
```

Example `main.js`:

```javascript
BeMod.on("minecraft.entity.should_render", function (entity) {
  // This callback is illustrative until the Minecraft render adapter
  // supplies a verified entity snapshot and invokes this hook.
  return entity.visible === true;
});

BeMod.log("Example Culling loaded");
```

## Current runtime contract

- `BeMod.on(name, callback)` registers a callback only for a hook declared in the manifest.
- `BeMod.log(message)` writes to the host log.
- Modules are loaded from directories and require explicit enable before callbacks are dispatched.
- The Minecraft adapter is responsible for invoking hooks on the correct thread with documented payloads.
- Hook names are contracts, not proof that the corresponding Minecraft hook exists yet.
- The current runtime does not expose raw pointers, arbitrary memory access, UIKit, sockets, or unrestricted native calls to scripts.
- JavaScriptCore is an interpreted script runtime, not Java bytecode or Fabric/Forge compatibility. Existing Java MODs must be reimplemented against BeMod's Bedrock host API.
- Script MODs execute in-process and are not a security sandbox. Only install trusted MODs; a non-terminating or expensive callback can stall the game.
- High-frequency render hooks must be profiled. A native host-side fast path may be needed for Entity Culling; user-provided native dylibs are not assumed loadable from the Documents directory on stock iOS.

## Not yet implemented

This format/runtime currently provides directory discovery, manifest validation, JavaScript execution, declared-hook registration, event dispatch and enable/disable state. It is not yet connected to Minecraft's live entity/render/network/audio systems, and it does not yet install ZIP archives or create the `Mods/` directory in Minecraft's container. Those are separate integration milestones.
