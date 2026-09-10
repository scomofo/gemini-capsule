# Quest 3 standalone export (v1.5)

The project remains pinned to **Godot 4.4.1**. PC VR keeps the existing
Forward+ renderer; Android/mobile uses the `gl_compatibility` feature override,
which is the Godot 4.4 recommendation for standalone headsets.

## Export preset

`Quest 3 Standalone` in `export_presets.cfg` is deliberately narrow:

- Android, Gradle build, APK output;
- ARM64 only;
- OpenXR XR mode;
- Meta OpenXR Vendors plugin only (do not enable multiple vendor loaders in
  this preset);
- Quest 3 supported; Quest 1/2/Pro disabled for this target;
- core and Meta hand tracking enabled;
- Meta passthrough support enabled for the museum-mode work planned for v1.5;
- package version `1.5` / code `15`.

Enabling passthrough in the export preset makes the capability available; it
does not force the normal spacecraft experience into passthrough. Runtime code
must still request an appropriate OpenXR environment blend mode when museum
mode is implemented.

## Local prerequisites

Install JDK 17 and the Android SDK components appropriate to Godot 4.4:

```text
platform-tools
build-tools;34.0.0
platforms;android-34
cmdline-tools;latest
cmake;3.10.2.4988404
ndk;23.2.8568313
```

Install **Godot OpenXR Vendors 4.3.1-stable** under
`addons/godotopenxrvendors`. The v4 plugin line supports Godot 4.4; v5 requires
Godot 4.6 or newer.

The release asset can be installed manually by copying
`asset/addons/godotopenxrvendors` from `godotopenxrvendorsaddon.zip` into the
project's `addons/` directory. The addon and generated `android/` directory are
build-time dependencies and are intentionally not committed.

## Command-line export

With the prerequisites installed, let the export invocation install the
project-local Gradle template and build the debug APK in one operation:

```bash
godot --headless --path . \
  --install-android-build-template \
  --export-debug "Quest 3 Standalone" build/android-quest/GeminiVR.apk
```

This matches Godot's documented CLI contract for
`--install-android-build-template` and the GodotXR project's Android CI pattern.
Use the editor/normal signing workflow for a release APK; the CI job only
builds a debug APK as a compile/link/package gate.

## CI gate versus hardware gate

The `quest-export` CI job installs the pinned toolchain and vendor plugin, then
builds and verifies a non-empty APK. It catches:

- stale or malformed export preset options;
- missing Gradle integration;
- incompatible OpenXR Vendors plugin changes;
- Android compile/link/package regressions.

It **does not** claim Quest runtime acceptance. Before v1.5 standalone is
accepted on hardware, check at minimum:

- OpenXR session starts on a Quest 3 without Link/Air Link;
- both eyes render correctly and head pose is stable;
- controller and optical-hand paths still map correctly;
- the wrist-menu palm gesture works on-device;
- recenter/design-eye calibration is usable while seated;
- frame pacing and thermals are acceptable for a representative cabin session;
- museum-mode passthrough can be entered and exited without breaking the
  opaque VR experience.

Keep those results with the existing headset acceptance evidence rather than
folding them into the compile-only CI status.
