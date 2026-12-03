# MR Starter for Godot and Meta Quest

A small, readable mixed reality project for Godot 4.7 and Meta Quest 3 (it also runs on Quest 2). It is a starting point for your own projects and something to study: if you have never built for a headset, this document explains what mixed reality needs, how this project provides it, and what every node in the scene is for.

The project is built from nodes and short single-purpose scripts on top of two addons, [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) and [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors).

## Contents

1. [Mixed reality in a few ideas](#1-mixed-reality-in-a-few-ideas)
2. [What the app does](#2-what-the-app-does)
3. [Run it on a headset](#3-run-it-on-a-headset)
4. [Project layout](#4-project-layout)
5. [How the scene is built](#5-how-the-scene-is-built)
6. [What happens when the app runs](#6-what-happens-when-the-app-runs)
7. [Hands and controllers](#7-hands-and-controllers)
8. [The Meta API in this project](#8-the-meta-api-in-this-project)
9. [Physics layers](#9-physics-layers)
10. [Logging and debugging](#10-logging-and-debugging)
11. [Testing without a headset](#11-testing-without-a-headset)
12. [Extending the template](#12-extending-the-template)
13. [Further reading](#13-further-reading)
14. [Credits and licenses](#14-credits-and-licenses)

## 1. Mixed reality in a few ideas

In **virtual reality** the headset replaces everything you see. In **mixed reality** you keep seeing your real room and the app adds virtual objects to it. A Quest does this with **passthrough**: cameras on the headset film the room, and the headset shows that video behind whatever the app draws.

For a virtual object to feel as if it were in your room, several things have to work together:

| What mixed reality needs | How a Quest provides it | Where it is in this project |
|---|---|---|
| You see the real room | Passthrough | `StartXR` and `PassthroughSwitch` in `stages/mr_room.tscn` |
| Virtual things stay put while you move | Head tracking in a coordinate system fixed to the room | `XROrigin3D` and `XRCamera3D` in `scenes/xr/xr_rig.tscn` |
| You can reach out and handle things | Controller tracking and hand tracking | The controllers, hands and pickup nodes in `scenes/xr/xr_rig.tscn` |
| Virtual things rest on real furniture | Scene understanding: the headset's scan of your room | Enabled in the project settings; no scene uses it yet |
| Virtual things are still there tomorrow | Spatial anchors | Enabled in the project settings; no scene uses it yet |
| Real things hide virtual things behind them | Depth sensing | Enabled in the project settings; no scene uses it yet |

### The software between your scene and the headset

```
Your scenes and scripts
Godot XR Tools           ready-made XR behaviour: start-up, grabbing, throwing
Godot OpenXR Vendors     Meta-only features, offered as Godot nodes
Godot engine             XR nodes (XROrigin3D, XRCamera3D, XRController3D), the action map
OpenXR runtime           the headset's own software
Headset                  cameras, displays, tracking
```

**OpenXR** is the open standard that apps use to talk to headsets. Godot has it built in. The software on the headset that answers those calls is called the **runtime**.

The standard covers what all headsets share: head pose, controllers, rendering. Everything beyond that comes as an **extension**, and many extensions belong to one manufacturer. Meta's are named `XR_FB_…` and `XR_META_…`, for example `XR_FB_passthrough` or `XR_META_environment_depth`. The Godot OpenXR Vendors plugin turns them into nodes and settings, and its node names keep the prefix: `OpenXRFbRenderModel`, `OpenXRFbHandTrackingMesh`, `OpenXRMetaEnvironmentDepth`.

### Coordinates

One unit in Godot is one metre in your room. The `XROrigin3D` node is the point on your real floor that the headset calls the centre of your play space, so `y = 0` is the floor. This project uses the **Stage** reference space, which keeps that origin fixed to the room. You never move the camera from code: the headset moves `XRCamera3D` every frame to match your head.

## 2. What the app does

- It starts straight into passthrough.
- It shows controller models while you hold the controllers, and hand meshes while your hands are tracked. You can switch between the two at any time.
- A ball hovers in front of you. Pick it up with a controller grip or with a hand pinch, then drop or throw it. It falls and lands on the floor.
- A panel in the room shows the most recent log entries, including every button and gesture the headset reports.
- Each time the app regains focus, for example after you close the system menu, the ball and the panel return in front of you.

| Input | Action |
|---|---|
| Either controller, grip | Pick up; release to drop or throw |
| Either hand, pinch | Pick up; release to drop |

## 3. Run it on a headset

You need:

- Godot **4.7** with the matching Android export templates.
- The Android SDK and JDK 17, set in **Editor Settings > Export > Android**.
- A Meta Quest 3 or Quest 2 in developer mode, connected by USB.

Both addons are included in `addons/`. Nothing else has to be installed.

From the editor:

1. Open the project and let it import.
2. Choose **Project > Install Android Build Template**.
3. Choose **Project > Export**, select the **Quest** preset and export a debug APK, or use one-click deploy with the headset connected.

From a terminal:

```bash
godot --headless --path . --install-android-build-template --export-debug "Quest" builds/mr_starter.apk
adb install -r builds/mr_starter.apk
```

On the headset the app appears under **Unknown Sources** in the library. It is installed as `eus.ehu.murgildu.mrstarter`. If you base your own project on this one, give it its own package name in the export preset and then keep it: the headset ties saved room data and anchors to that name.

Without a headset the project still runs from the editor as a flat desktop preview. See [Testing without a headset](#11-testing-without-a-headset).

## 4. Project layout

| Folder | Content |
|---|---|
| `stages/` | Playable scenes. `mr_room.tscn` is the main scene and the one to open first. |
| `scenes/xr/` | `xr_rig.tscn`, the player: head, controllers, hands. |
| `scenes/ui/` | Panels shown in the room. `log_panel.tscn` so far. |
| `blueprints/` | Reusable scenes that get instanced into a stage: `props/`, `room/`, `anchors/`. |
| `scripts/` | All GDScript. Each script has one job. |
| `assets/` | Materials, shaders, textures, models. |
| `art_source/blender/` | Editable Blender sources. |
| `tools/` | Developer scripts for checking and debugging. They are not exported with the app. |
| `addons/` | Godot XR Tools and Godot OpenXR Vendors, unmodified. |
| `docs/` | Internal development notes. |
| `openxr_action_map.tres` | The action map: which button or gesture triggers which action. |

## 5. How the scene is built

Open `stages/mr_room.tscn`. Everything the app does is visible in its node tree.

```
MRRoom                       Node3D
├── SessionLog               Node                  scripts/xr_session_log.gd
├── StartXR                  XRToolsStartXR        addons/godot-xr-tools/xr/start_xr.tscn
├── WorldEnvironment         WorldEnvironment
├── PassthroughSwitch        Node                  scripts/passthrough_switch.gd
├── DirectionalLight3D       DirectionalLight3D
├── XRRig                    XROrigin3D            scenes/xr/xr_rig.tscn
├── FallbackFloor            StaticBody3D
│   └── CollisionShape3D                           WorldBoundaryShape3D
└── StartArea                Node3D                scripts/start_area.gd
    ├── Ball                 XRToolsPickable       blueprints/props/ball.tscn
    └── LogPanel             Node3D                scenes/ui/log_panel.tscn
```

| Node | What it does |
|---|---|
| `StartXR` | The XR Tools start node. It switches the viewport to XR, turns off v-sync (the headset paces the frames), asks for a 90 Hz refresh rate, sets the physics rate to match, and enables passthrough. It emits `xr_started` when the app gains focus and `xr_ended` when it loses it. |
| `WorldEnvironment` | The background is a fully transparent colour. Wherever the app draws nothing, the headset shows the camera image. A transparent background cannot light the scene, so the environment sets a fixed ambient colour. |
| `DirectionalLight3D` | One light, so virtual objects have shading. |
| `PassthroughSwitch` | Turns passthrough on or off through `StartXR` and swaps the background between transparent and an opaque colour. It applies the wanted state again every time the app gains focus. Call `toggle()` or `set_enabled()` on it. |
| `XRRig` | The player. Described below. |
| `FallbackFloor` | An invisible, infinite floor at `y = 0`, so dropped objects land somewhere. |
| `StartArea` | Whatever should appear in front of the user. Its children are laid out in the editor as if the node's origin were the floor under the user's feet and -Z the direction they face. When the app gains focus, `place()` moves the node under the user's head and puts every child back at its authored spot. Physics bodies are held still there until something moves them. |
| `SessionLog` | Writes the XR session's life cycle to the log. |

The `xr_started` signal of `StartXR` is connected to `StartArea.place()` in the editor's Node dock. That connection is the reason the ball appears in front of you.

### The player rig

`scenes/xr/xr_rig.tscn` holds everything that follows your body.

```
XRRig                          XROrigin3D
├── XRCamera3D                 XRCamera3D
├── LeftController             XRController3D        tracker left_hand, default pose
│   ├── FunctionPickup         XRToolsFunctionPickup with scripts/select_button_pickup.gd
│   └── InputLog               Node                  scripts/xr_input_log.gd
├── RightController            (same, tracker right_hand)
├── LeftControllerVisuals      XRController3D        tracker left_hand, grip pose
│   │                                                scripts/controller_visuals.gd
│   ├── Model                  OpenXRFbRenderModel
│   └── Hints                  Label3D
├── RightControllerVisuals     (same, tracker right_hand)
├── LeftHand                   XRNode3D              tracker /user/hand_tracker/left
│   ├── OpenXRFbHandTrackingMesh
│   │   └── XRHandModifier3D
│   └── InputLog               Node                  scripts/xr_input_log.gd
└── RightHand                  (same, tracker /user/hand_tracker/right)
```

| Node | Comes from | What it does |
|---|---|---|
| `XROrigin3D` | Godot | The point on the real floor that all tracked positions are measured from. |
| `XRCamera3D` | Godot | Your head. The headset moves it every frame. Its position in the editor only matters for the desktop preview. |
| `XRController3D` | Godot | Follows one tracker (`left_hand` or `right_hand`) at one pose, and reports the actions of that hand through the signals `button_pressed`, `button_released` and `input_float_changed`. |
| `XRToolsFunctionPickup` | XR Tools | Lets the hand it belongs to grab, hold and throw objects. |
| `OpenXRFbRenderModel` | Vendors plugin, Meta | Asks the headset for the 3D model of the controller you are actually holding and shows it. |
| `XRNode3D` | Godot | Follows a tracker without reading any buttons. Here it follows a hand tracker. `show_when_tracked` hides it while the hand is not seen. |
| `OpenXRFbHandTrackingMesh` | Vendors plugin, Meta | A hand mesh and skeleton supplied by the headset. |
| `XRHandModifier3D` | Godot | Poses that skeleton every frame from the tracked joints of your hand. |

### The ball

`blueprints/props/ball.tscn` is an inherited scene of the XR Tools `objects/pickable.tscn`. It adds a sphere mesh and a sphere collision shape, a bouncy physics material, and sets **Release Mode** to *Unfrozen* so the ball always falls when you let go.

### The scripts

| Script | Attached to | Job |
|---|---|---|
| `log.gd` | Autoload `Log` | The application log. See [Logging and debugging](#10-logging-and-debugging). |
| `xr_session_log.gd` | `SessionLog` | Logs when XR starts, fails, gains or loses focus, and what the headset supports. |
| `xr_input_log.gd` | `InputLog` under each controller and hand | Logs every button, gesture, interaction-profile change, tracking change and pickup. |
| `select_button_pickup.gd` | Both `FunctionPickup` nodes | Makes a hand pinch grab. See the next section. |
| `controller_visuals.gd` | Both `…ControllerVisuals` nodes | Hides the controller model and hints while a tracked hand, not a controller, drives the tracker. |
| `passthrough_switch.gd` | `PassthroughSwitch` | Passthrough on or off. |
| `start_area.gd` | `StartArea` | Brings its children in front of the user. |
| `log_panel.gd` | `LogPanel` | Shows the latest log entries on a panel. |

Two more autoloads, `XRToolsUserSettings` and `XRToolsRumbleManager`, are registered by the XR Tools plugin for its own nodes.

## 6. What happens when the app runs

1. Godot starts. Because OpenXR is enabled in the project settings, the engine connects to the headset's runtime before any scene is loaded.
2. The `Log` autoload writes its first entry with the renderer, the device and the Godot version.
3. The main scene loads. `StartXR` switches the viewport to XR and requests passthrough.
4. The headset reports that the session has begun. `StartXR` sets the refresh rate and the physics rate.
5. The headset gives the app **focus**, which means it is visible and receives input. `StartXR` emits `xr_started`. In response `SessionLog` writes what the headset supports, `PassthroughSwitch` applies passthrough again, and half a second later `StartArea` brings the ball and the log panel in front of you.
6. From then on the headset updates the camera, the controller nodes and the hand nodes every frame. Your scripts react to their signals.
7. When you open the system menu or take the headset off, the app loses focus and `StartXR` emits `xr_ended`. When you come back, step 5 runs again.

## 7. Hands and controllers

### Trackers, poses and actions

The runtime describes each hand through a **tracker**, and a tracker offers several **poses**, which are positions with an orientation:

- the **aim** pose points the way you would point a laser. In the action map it is also bound to the pose named `default`;
- the **grip** pose sits where your palm closes around the controller handle.

Buttons and gestures do not reach your scripts under their hardware names. The **action map** (`openxr_action_map.tres`, edited in the **OpenXR Action Map** panel at the bottom of the editor) defines named **actions** such as `grip`, `trigger_click`, `ax_button` or `select_button`, and binds them to the inputs of each kind of device. A set of bindings for one kind of device is an **interaction profile**. For the Quest Touch controller, for example, `grip` is bound to the squeeze value and `ax_button` to the A and X buttons.

### Two ways the app sees a tracked hand

When you put the controllers down, the headset tracks your bare hands, and each hand reaches the app in two ways at once:

1. As a **hand tracker**, `/user/hand_tracker/left` or `/user/hand_tracker/right`, with the position of 26 joints. This is what poses the hand mesh.
2. As the usual `left_hand` or `right_hand` **controller tracker**, now driven by a different interaction profile. The same `XRController3D` nodes keep working: their pose follows the hand, and gestures arrive as actions.

Because of the second way, code written for controllers can keep working with hands. The catch is that hands produce fewer actions than a controller does.

### Why there are two controller nodes per hand

`LeftController` follows the default (aim) pose and carries the pickup. `LeftControllerVisuals` follows the grip pose and carries the controller model, because the model supplied by the headset is built around the grip pose.

### How grabbing works

`XRToolsFunctionPickup` creates an invisible sphere of 30 cm radius around the hand. Any object on the *Pickable Objects* physics layer inside that sphere can be grabbed. It also offers objects up to 5 m away that lie within 5 degrees of where the hand points, which is called a ranged grab.

Every frame the pickup reads the analog `grip` action of its controller. When the value passes the grip threshold (0.7 by default) it picks up the closest candidate. While held, the object is frozen, follows the hand, and sits on the *Held Objects* layer. On release the pickup hands the object the average velocity of the last few frames, which is what makes a throw.

### Why a pinch needs an adapter

A tracked hand has no grip value. On a Quest a pinch arrives as a press and release of the `select_button` action instead. `scripts/select_button_pickup.gd` extends `XRToolsFunctionPickup` and forwards those two events to the same grab and release code. The action it listens to is the exported property `select_pickup_button`.

To see which actions your headset really sends, pinch and watch the log panel. `xr_input_log.gd` writes a line such as `Pressed select_button` for each of them, and `Interaction profile is now …` whenever the headset switches between controller and hand.

## 8. The Meta API in this project

A Meta feature has to be switched on in up to three places.

**1. Project settings.** Under **Project Settings > XR > OpenXR**, with *Advanced Settings* switched on. They tell Godot which OpenXR extensions to request when the app starts.

| Setting (`xr/openxr/…`) | What it enables | Used here by |
|---|---|---|
| `environment_blend_mode` = Alpha | Start-up in passthrough | The whole app |
| `reference_space` = Stage | An origin fixed to the room | `XROrigin3D` |
| `extensions/hand_tracking` | The hand trackers with their 26 joints | `LeftHand`, `RightHand` |
| `extensions/hand_tracking_unobstructed_data_source` | Hand joints measured by the headset cameras | `LeftHand`, `RightHand` |
| `extensions/hand_tracking_controller_data_source` | Hand joints estimated from a held controller | `LeftHand`, `RightHand` |
| `extensions/hand_interaction_profile` | The hand interaction profile, one of the ways a tracked hand can drive the `left_hand` and `right_hand` trackers | `LeftController`, `RightController` |
| `extensions/meta/passthrough` | Passthrough | `StartXR`, `PassthroughSwitch` |
| `extensions/meta/render_model` | Controller models from the headset | `OpenXRFbRenderModel` |
| `extensions/meta/hand_tracking_mesh` | Hand meshes from the headset | `OpenXRFbHandTrackingMesh` |
| `extensions/meta/simultaneous_hands_and_controllers` | Hands and controllers tracked at the same time | The rig as a whole |
| `extensions/meta/scene_api` | The room scan: floor, walls, furniture | No scene yet |
| `extensions/meta/anchor_api` | Spatial anchors | No scene yet |
| `extensions/meta/environment_depth` | Live depth for occlusion | No scene yet |

**2. The export preset.** Under **Project > Export > Quest**. These options end up in the Android manifest, which is where the headset reads what an app is allowed to use.

| Export option | Value | Result in the manifest |
|---|---|---|
| `xr_features/xr_mode` | OpenXR | The app starts as an immersive app |
| `xr_features/enable_meta_plugin` | On | The Meta loader is included |
| `meta_xr_features/passthrough` | Required | Feature `com.oculus.feature.PASSTHROUGH` |
| `meta_xr_features/hand_tracking` | Optional | Permission `com.oculus.permission.HAND_TRACKING`, feature `oculus.software.handtracking` |
| `meta_xr_features/hand_tracking_frequency` | High | `com.oculus.handtracking.frequency` = `HIGH` |
| `meta_xr_features/render_model` | Required | Permission and feature `RENDER_MODEL` |
| `meta_xr_features/quest_2_support`, `quest_3_support` | On | `com.oculus.supportedDevices` = `quest2\|quest3\|quest3s` |

The plugin also adds the permissions `com.oculus.permission.USE_SCENE` and `com.oculus.permission.USE_ANCHOR_API` on its own, because the scene and anchor APIs are enabled in the project settings.

**3. Nodes.** The feature only does something once a node from the plugin is in the scene: `OpenXRFbRenderModel` under a controller, `OpenXRFbHandTrackingMesh` under a hand. Passthrough is the exception. It needs no node, only the blend mode and a transparent background.

## 9. Physics layers

The project uses the layer numbers of XR Tools, so its ready-made nodes work with their default settings.

| Layer | Name | Used here for |
|---|---|---|
| 1 | Static World | `FallbackFloor` |
| 3 | Pickable Objects | The ball while it is free |
| 17 | Held Objects | The ball while it is held |
| 21 | Pointable Objects | Reserved for things a pointer can hit |
| 23 | UI Objects | Reserved for interactive panels |

A pickable object collides with layers 1, 2 and 3, and with held objects and hands (17 and 18). Layer 1 is why the ball lands on the floor.

## 10. Logging and debugging

On a headset you cannot see the editor's output, so the app keeps its own log.

### Writing to the log

Use the `Log` autoload instead of `print()`:

```gdscript
Log.debug("input", "Released grip")
Log.info("anchors", "Anchor saved", {"uuid": uuid})
Log.warn("room", "No scene data on this headset")
Log.error("anchors", "Could not write the anchor file")
```

The first argument is a tag that says which part of the app is speaking. The optional dictionary is appended as JSON. Every entry carries the time and the level:

```
14:53:12.377 INFO  [app] TEMPLATE-TUTORIAL_Scheleton_KISA_MR_Starter 0.1.0 started {"debug_build":true,"device":"GenericDevice","driver":"vulkan","godot":"4.7-stable (official)","renderer":"mobile"}
```

### Reading the log

| Where | How |
|---|---|
| In the headset | The log panel in the room shows the latest entries. |
| Live, over USB | `adb logcat -s godot` |
| Afterwards, as files | The engine writes everything, including engine and script errors, to `user://logs/mr_starter.log` and keeps the files of the last few sessions. With the headset connected, `tools/pull_logs.sh` copies them into `logs_from_headset/`. This only works for debug builds. |

File logging is a Godot feature, switched on under **Project Settings > Debug > File Logging**.

### What to look for

| Entry | Meaning |
|---|---|
| `[app] … started {"renderer":"mobile", …}` | The app started. `device` names the headset. |
| `[xr] Session has focus {…}` | XR is running. `blend_mode` should be `alpha_blend` and `transparent_background` should be `true`. `refresh_hz` is the display rate. |
| `[passthrough] Passthrough is on` | The passthrough request was accepted. |
| `[input:left_hand] Interaction profile is now …` | Which kind of device drives that hand: a controller profile or a hand profile. |
| `[input:left_hand] Pressed …` | An action fired. This is how you find the name of a gesture. |
| `[input:hand_tracker/left] Tracking found` | The headset sees that hand. |
| `[start_area] Placed in front of the user` | The ball and the panel were brought to you. |

### Common problems

| Symptom | What to check |
|---|---|
| The background is black instead of your room | The `[xr] Session has focus` entry. If `blend_mode` is not `alpha_blend`, or the log warns that the headset did not accept passthrough, check `extensions/meta/passthrough` in the project settings and `meta_xr_features/passthrough` in the export preset. |
| The log says `XR did not start` | OpenXR could not be initialised. Check that the export preset uses XR mode OpenXR with the Meta plugin enabled. On a computer without a headset this message is expected. |
| No hand meshes | Hand tracking must be switched on in the headset's own settings. Look for `Tracking found` entries from `hand_tracker`. Hand tracking needs reasonable light. |
| A pinch does not grab | Pinch and read which `Pressed …` entry appears. If it is not `select_button`, set that name in the `select_pickup_button` property of both `FunctionPickup` nodes. |
| The ball is not where you are | Open and close the system menu. Regaining focus places the start area again. |
| No controller models | Check `extensions/meta/render_model` in the project settings and `meta_xr_features/render_model` in the export preset. |

## 11. Testing without a headset

Two scripts check the project from a terminal:

```bash
# Load every scene, script and resource
godot --headless --xr-mode off --path . -s tools/check_project.gd

# Run the main stage and test physics, grabbing, the start area and logging
godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd
```

Both print one Jolt warning that comes from XR Tools, and the smoke test reports that OpenXR failed to initialise. Both are expected: without a headset the app runs as a flat desktop preview.

What these checks cannot tell you is how the app behaves on a headset. Passthrough, tracking and gestures have to be tried on the device.

## 12. Extending the template

**Add an object you can pick up.**

1. Choose **Scene > New Inherited Scene** and pick `addons/godot-xr-tools/objects/pickable.tscn`.
2. Add a `MeshInstance3D` with your mesh, and give the existing `CollisionShape3D` a shape.
3. Set **Release Mode** to *Unfrozen*. Otherwise an object that starts in the start area freezes in mid-air again when you let go.
4. Save it in `blueprints/props/` and instance it under `StartArea` in `stages/mr_room.tscn`, at the spot where it should appear.

**Change what appears in front of the user.** Move, add or remove children of `StartArea`. Remember that its origin stands for the floor under the user's feet.

**React to a button.** Connect the `button_pressed` signal of a controller node to a method. The argument is the action name from the action map.

**Switch passthrough from your own code.** Call `toggle()` on the `PassthroughSwitch` node, or connect a signal to it.

**Log what your code does.** Call `Log.info("your_tag", "what happened")`.

## 13. Further reading

- Godot XR documentation: [setting up XR](https://docs.godotengine.org/en/stable/tutorials/xr/setting_up_xr.html), [AR and passthrough](https://docs.godotengine.org/en/stable/tutorials/xr/ar_passthrough.html), [hand tracking](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_hand_tracking.html), [OpenXR settings](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_settings.html), [deploying to Android](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html)
- Godot OpenXR Vendors manual: [passthrough](https://godotvr.github.io/godot_openxr_vendors/manual/meta/passthrough.html), [hand tracking](https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html), [scene manager](https://godotvr.github.io/godot_openxr_vendors/manual/meta/scene_manager.html), [spatial anchors](https://godotvr.github.io/godot_openxr_vendors/manual/meta/spatial_anchors.html), [environment depth](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)
- Godot XR Tools: [documentation](https://godotvr.github.io/godot-xr-tools/), in particular the [pickup function](https://godotvr.github.io/godot-xr-tools/docs/pickup/)
- The workshop session on AR in Godot by Bastiaan Olij, from which the hand and passthrough setup of this template comes: [recording](https://www.youtube.com/watch?v=Abb5pyP1r3w)

## 14. Credits and licenses

This template brings together parts and ideas from three starter projects: the Meta Scene Sample of Godot OpenXR Vendors, the EHU AR demo by Bastiaan Olij, and Quest Room Lab. It is published under the MIT License, see [LICENSE](LICENSE). The bundled addons and reused parts keep their own licenses, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Notes for people working on the template itself, with its status, decisions and task list, are in [docs/DEVELOPMENT_NOTES.md](docs/DEVELOPMENT_NOTES.md).
