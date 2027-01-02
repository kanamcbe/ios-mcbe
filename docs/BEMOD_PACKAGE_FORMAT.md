# BeMod package format (.bemod) — layout baseline

Status: implementation in progress. This document defines the package container and validation boundary; it does not claim that archive installation or every payload runtime is implemented.

## 1. Container

A `.bemod` file is a ZIP archive. ZIP methods supported by the current metadata inspector are Store (0) and Deflate (8). ZIP64, multi-disk archives, encrypted entries, symbolic links, unsafe paths, duplicate paths, excessive entry sizes, excessive total expansion, and suspicious compression ratios are rejected.

The archive has one root-level `manifest.json`. Paths are UTF-8, relative, slash-separated, and case-sensitive. No absolute paths, drive prefixes, backslashes, NULs, empty path components, `.`, or `..` components are permitted.

## 2. Script MOD layout

The initial executable payload is JavaScriptCore:

```text
ExampleMod.bemod
├── manifest.json
├── main.js
├── config/
│   └── schema.json
└── assets/
    └── icon.png
```

The manifest's `entrypoint` must resolve to a regular file inside the archive. The root manifest must also be a regular file. Optional directories may be omitted.

## 3. Manifest v1

The existing script-runtime manifest fields are the compatibility baseline:

```json
{
  "formatVersion": 1,
  "identifier": "example.hello",
  "name": "Example Hello",
  "version": "1.0.0",
  "apiVersion": "1",
  "runtime": "javascriptcore",
  "entrypoint": "main.js",
  "hooks": []
}
```

Identifiers use lowercase ASCII letters and digits separated by dots or hyphens. Entrypoints must be safe relative paths. Hook declarations are names only: declaring a hook does not prove that a Minecraft adapter implements it.

A unified Core manifest is still required. The current repository has a Core metadata model and a separate script-runtime manifest model; these must be consolidated before the package format is frozen. Permission requests, dependencies, publisher identity, signatures, and per-MOD settings are planned fields, but are not yet accepted as enforceable v1 features. Unknown fields must not be treated as granted permissions.

## 4. Validation and installation pipeline

The intended pipeline is:

1. Enforce archive byte limit.
2. Inspect ZIP central-directory metadata and reject unsafe entries.
3. Read and decode the root `manifest.json`.
4. Validate manifest schema, identifier, format version, runtime, and entrypoint.
5. Validate that the declared entrypoint exists as a regular archive file.
6. Extract into a temporary, MOD-scoped staging directory with path containment checks.
7. Verify extracted sizes and file hashes; reject symlink and special-file semantics.
8. Atomically move the validated package into the managed MOD directory.
9. Register it with BeMod Core; keep it disabled until the user enables it and approves required permissions.

The current implementation covers ZIP metadata inspection, Core manifest validation, and layout validation when supplied with an already-decoded manifest. It does not yet read manifest bytes from ZIP, extract files, install packages, or grant permissions.

## 5. Runtime compatibility

A package's declared runtime is not proof of runtime availability. JavaScriptCore is the first planned executable runtime. WASM, native iOS modules, Bedrock add-ons, and Java compatibility require separate verified loaders/adapters. Java Edition Fabric/Forge binaries are not directly executable through this format.

## 6. Security model

- A package cannot grant permissions to itself.
- Default permission state is denied.
- Scripts execute in-process; JavaScriptCore is not a security sandbox.
- No public MOD API exposes raw Minecraft pointers.
- File extraction must remain within a per-MOD staging root.
- Package updates must preserve user settings stored outside the package.
- A failed package must not partially replace a previously installed working version.
