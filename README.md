# MR Starter for Godot and Meta Quest

A mixed reality starter template for Godot 4.7 and Meta Quest 3 (Quest 2 also allowed). It is built from nodes and small single-purpose scripts on top of [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) and the [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors) plugin, so it stays easy to read and to extend.

## Status

The template is being built in six steps. Steps 1 and 2 are in place:

| Step | Content | State |
|---|---|---|
| 1 | Project skeleton: passthrough, Mobile renderer, logging, Quest export | Built, checked on desktop, **not yet verified on a headset** |
| 2 | Input rig: controllers and tracked hands, both able to pick up a ball | Built, checked on desktop, **not yet verified on a headset** |
| 3 | Room: scanned surfaces with physics, captured-mesh wireframe, rescan | Not started |
| 4 | Persistent spatial anchors placed with a pointer | Not started |
| 5 | Toggles for passthrough, edit mode, wireframe and depth occlusion | Not started |
| 6 | Help panel, second prop, full documentation | Not started |

## What it does today

- Starts straight into passthrough.
- Shows the controller models while you hold the controllers, and hand meshes while your hands are tracked. You can switch between them at any time.
- A ball hovers in front of you. Pick it up with a controller grip or with a hand pinch, then drop or throw it. It lands on the floor.
- A panel in the room shows the most recent log entries, including every button and gesture the headset reports.
- Each time the app regains focus (for example after the system menu), the ball and the panel return in front of you.

## Requirements

- Godot **4.7** with the matching Android export templates.
- Android SDK and JDK 17 configured in the Godot editor settings.
- A Meta Quest 3 or Quest 2 in developer mode.

Both addons are included in `addons/`, nothing else needs to be installed.

## Build and install

1. Open the project in Godot and let it import.
2. Choose **Project > Install Android Build Template**.
3. Choose **Project > Export**, select the **Quest** preset and export a debug APK, or use one-click deploy with the headset connected.

From a terminal:

```bash
godot --headless --path . --install-android-build-template --export-debug "Quest" builds/mr_starter.apk
adb install -r builds/mr_starter.apk
```

The app is installed as `eus.ehu.murgildu.mrstarter`. Keep that package name: the headset ties saved room data and anchors to it.

## Controls

| Input | Action |
|---|---|
| Either controller grip | Pick up; release to drop or throw |
| Either hand, pinch | Pick up; release to drop |

More controls arrive with steps 3 to 5.

## Project layout

| Folder | Content |
|---|---|
| `stages/` | Playable scenes. `mr_room.tscn` is the main scene and the one to open first. |
| `scenes/xr/` | `xr_rig.tscn`: origin, camera, controllers, hand meshes, pickup. |
| `scenes/ui/` | `log_panel.tscn` and, later, the help panel. |
| `blueprints/` | Reusable scenes that get instanced: `props/`, `room/`, `anchors/`. |
| `scripts/` | All GDScript. One job per script. |
| `assets/` | Materials, shaders, textures, models. |
| `art_source/blender/` | Editable Blender sources. |
| `tools/` | Developer scripts. Not exported with the app. |
| `addons/` | Godot XR Tools and Godot OpenXR Vendors, unmodified. |

How `stages/mr_room.tscn` is put together:

| Node | Job |
|---|---|
| `SessionLog` | Logs the XR session life cycle. |
| `StartXR` | XR Tools node that starts OpenXR, sets the refresh rate and enables passthrough. |
| `WorldEnvironment`, `DirectionalLight3D` | Transparent background and lighting for virtual objects. |
| `PassthroughSwitch` | Turns passthrough on or off and keeps the background in step. |
| `XRRig` | The player: head, controllers, hands. |
| `FallbackFloor` | An invisible floor at ground level, so objects land somewhere before the room is scanned. |
| `StartArea` | Whatever should appear in front of the user: its children are laid out in the editor and brought to the user when the session starts. |

## Logging

Use the `Log` autoload instead of `print()`:

```gdscript
Log.info("anchors", "Anchor saved", {"uuid": uuid})
Log.warn("room", "No scene data on this headset")
```

There are four levels: `debug`, `info`, `warn` and `error`. Every entry carries a time, a level and a tag, and reaches three places:

- **In the headset:** the log panel in the room shows the latest entries.
- **Live over USB:** `adb logcat -s godot`.
- **On file:** the engine writes everything, including engine and script errors, to `user://logs/mr_starter.log` and keeps the files of the last few sessions. Copy them from a connected headset with `tools/pull_logs.sh`, which saves them to `logs_from_headset/`.

`scripts/xr_input_log.gd` is attached to each controller and hand. It logs every button, gesture, interaction-profile change and tracking change, which is the quickest way to learn what a headset emits for hands compared with controllers.

## Checking without a headset

```bash
# Load every scene, script and resource
godot --headless --xr-mode off --path . -s tools/check_project.gd

# Run the main stage and test physics, grabbing, the start area and logging
godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd
```

Both print one Jolt warning that comes from XR Tools, and the smoke test reports that OpenXR failed to initialize. Both are expected: without a headset the app runs as a flat desktop preview.

## Credits and licenses

This template merges ideas and parts from three starter projects: the Meta Scene Sample from Godot OpenXR Vendors, the EHU AR demo by Bastiaan Olij, and Quest Room Lab. It is published under the MIT License, see [LICENSE](LICENSE). The bundled addons and reused parts keep their own licenses, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
