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
8. [The room](#8-the-room)
9. [Anchors](#9-anchors)
10. [Passthrough, overlays and depth](#10-passthrough-overlays-and-depth)
11. [The Meta API in this project](#11-the-meta-api-in-this-project)
12. [Physics layers](#12-physics-layers)
13. [Logging and debugging](#13-logging-and-debugging)
14. [Testing without a headset](#14-testing-without-a-headset)
15. [Extending the template](#15-extending-the-template)
16. [Further reading](#16-further-reading)
17. [Credits and licenses](#17-credits-and-licenses)

## 1. Mixed reality in a few ideas

In **virtual reality** the headset replaces everything you see. In **mixed reality** you keep seeing your real room and the app adds virtual objects to it. A Quest does this with **passthrough**: cameras on the headset film the room, and the headset shows that video behind whatever the app draws.

For a virtual object to feel as if it were in your room, several things have to work together:

| What mixed reality needs | How a Quest provides it | Where it is in this project |
|---|---|---|
| You see the real room | Passthrough | `StartXR` and `PassthroughSwitch` in `stages/mr_room.tscn` |
| Virtual things stay put while you move | Head tracking in a coordinate system fixed to the room | `XROrigin3D` and `XRCamera3D` in `scenes/xr/xr_rig.tscn` |
| You can reach out and handle things | Controller tracking and hand tracking | The controllers, hands and pickup nodes in `scenes/xr/xr_rig.tscn` |
| Virtual things rest on real furniture | Scene understanding: the headset's scan of your room | `SceneManager`, `SceneCapture` and the scenes in `blueprints/room/` |
| Virtual things are still there tomorrow | Spatial anchors | `AnchorManager`, `AnchorPlacer` and `AnchorPersistence` in `stages/mr_room.tscn`, and `blueprints/anchors/anchor_token.tscn` |
| Real things hide virtual things behind them | Depth sensing | `EnvironmentDepth` under the camera in `scenes/xr/xr_rig.tscn`, switched by `DepthVisibility` in the stage |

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

The standard covers what all headsets share: head pose, controllers, rendering. Everything beyond that comes as an **extension**, and many extensions belong to one manufacturer. Meta's are named `XR_FB_…` and `XR_META_…`, for example `XR_FB_passthrough` or `XR_META_environment_depth`. The Godot OpenXR Vendors plugin turns them into nodes and settings, and its node names keep the prefix: `OpenXRFbSceneManager`, `OpenXRFbRenderModel`, `OpenXRMetaEnvironmentDepth`.

### Coordinates

One unit in Godot is one metre in your room. The `XROrigin3D` node is the point on your real floor that the headset calls the centre of your play space, so `y = 0` is the floor. This project uses the **Stage** reference space, which keeps that origin fixed to the room. You never move the camera from code: the headset moves `XRCamera3D` every frame to match your head.

## 2. What the app does

- It starts straight into passthrough.
- It shows controller models while you hold the controllers, and hand meshes while your hands are tracked. You can switch between the two at any time.
- It loads the headset's scan of your room. Every floor, wall and piece of furniture the headset knows gets a tinted grid and a label, and becomes solid for virtual objects.
- A ball and a cube hover in front of you. Pick one up with a controller or with your hand, then drop or throw it. It lands on your real floor and furniture.
- A small plushie hovers next to them. Take it and put it down: on the floor it walks about and turns away from your walls and furniture, and on a table it walks about without falling off.
- The right controller has a pointer. Point at a wall, the floor or a table and press the trigger to leave a small marker there: a **spatial anchor**. Markers stay where you put them and are still there the next time you start the app.
- Three buttons change what you see: one hides the grids, markers and pointer, so only the ball and your room are left; one switches passthrough off, which leaves the grids as a drawing of your room in the dark; one switches on **depth occlusion**, so real things hide the virtual things behind them.
- Three panels stand in a row two and a half metres ahead. The middle one shows the most recent log entries, and its bottom lines always say what room is loaded and how many anchors there are. The ones to its left and right list what hands and controllers can do. Those two are ordinary 2D interface pages shown in the room.
- Each time the app regains focus, for example after you close the system menu or finish a room scan, the ball, the cube and the panels return in front of you.

| Input | Action |
|---|---|
| Either controller, grip | Pick up; release to drop or throw |
| Either hand, close it around the object | Pick up; open the hand to drop |
| Left controller, Menu | Scan the room again |
| Left controller, trigger | Show or hide the captured room mesh as a wireframe |
| Left controller, X | Show or hide the room overlays, the anchors and the pointer |
| Left controller, Y | Passthrough on or off |
| Right controller, trigger while pointing at a surface | Place an anchor there |
| Right controller, trigger while pointing at an anchor | Remove that anchor |
| Right controller, A | Place an anchor in mid-air, where the controller is |
| Right controller, B | Depth occlusion on or off. It starts off. |

A tracked hand has no buttons, so every row after the first two needs a controller.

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

On the headset the app appears under **Unknown Sources** in the library. The first time, the headset asks whether the app may use spatial data. Allow it, or the room cannot be loaded.

The app is installed as `eus.ehu.murgildu.mrstarter`. If you base your own project on this one, give it its own package name in the export preset and then keep it: the headset ties permissions and saved data to that name.

Without a headset the project still runs from the editor as a flat desktop preview. See [Testing without a headset](#14-testing-without-a-headset).

## 4. Project layout

| Folder | Content |
|---|---|
| `stages/` | Playable scenes. `mr_room.tscn` is the main scene and the one to open first. |
| `scenes/xr/` | `xr_rig.tscn`, the player: head, controllers, hands. |
| `scenes/ui/` | Panels shown in the room: `log_panel.tscn`, and `help_panel.tscn` with the two 2D pages it shows, `help_hands.tscn` and `help_controllers.tscn`. |
| `blueprints/` | Reusable scenes that get instanced, by hand or at run time: `props/` for things you handle (the ball, the cube and the plushie), `room/` for the pieces of the real room, `anchors/` for the marker shown at a spatial anchor. |
| `scripts/` | All GDScript. Each script has one job. |
| `assets/` | `materials/` and `shaders/` for the room overlays, and `models/` for imported 3D models with their textures. |
| `art_source/blender/` | Editable Blender sources. |
| `tools/` | Developer scripts for checking and debugging. They are not exported with the app. |
| `addons/` | Godot XR Tools and Godot OpenXR Vendors, unmodified. |
| `docs/` | Internal development notes. |
| `openxr_action_map.tres` | The action map: which button or gesture triggers which action. |

## 5. How the scene is built

Open `stages/mr_room.tscn`. Everything the app does is visible in its node tree.

```
MRRoom                       Node3D
├── SessionLog               Node                   scripts/xr_session_log.gd
├── StartXR                  XRToolsStartXR         addons/godot-xr-tools/xr/start_xr.tscn
├── WorldEnvironment         WorldEnvironment
├── PassthroughSwitch        Node                   scripts/passthrough_switch.gd
├── DirectionalLight3D       DirectionalLight3D
├── XRRig                    XROrigin3D             scenes/xr/xr_rig.tscn
│   ├── SceneManager         OpenXRFbSceneManager
│   ├── AnchorManager        OpenXRFbSpatialAnchorManager
│   └── RightPointer         XRController3D         tracker right_hand, aim pose
│       │                                           scripts/controller_visuals.gd
│       └── FunctionPointer  XRToolsFunctionPointer addons/godot-xr-tools/functions/function_pointer.tscn
├── SceneCapture             Node                   scripts/scene_capture.gd
├── AnchorPlacer             Node                   scripts/anchor_placer.gd
├── AnchorPersistence        Node                   scripts/anchor_persistence.gd
├── RoomMeshVisibility       Node                   scripts/group_visibility.gd
├── RoomOverlayVisibility    Node                   scripts/group_visibility.gd
├── DepthVisibility          Node                   scripts/group_visibility.gd
├── Controls                 Node
│   ├── ScanRoom             Node                   scripts/xr_button.gd
│   ├── ToggleRoomMesh       Node                   scripts/xr_button.gd
│   ├── ToggleOverlays       Node                   scripts/xr_button.gd
│   ├── TogglePassthrough    Node                   scripts/xr_button.gd
│   ├── PlaceAnchorAtHand    Node                   scripts/xr_button.gd
│   └── ToggleDepth          Node                   scripts/xr_button.gd
├── FallbackFloor            StaticBody3D
│   └── CollisionShape3D                            WorldBoundaryShape3D
└── StartArea                Node3D                 scripts/start_area.gd
    ├── Ball                 XRToolsPickable        blueprints/props/ball.tscn
    ├── Cube                 XRToolsPickable        blueprints/props/cube.tscn
    ├── Plushie              XRToolsPickable        blueprints/props/plushie.tscn
    ├── HelpHands            XRToolsViewport2DIn3D  scenes/ui/help_panel.tscn
    ├── LogPanel             Node3D                 scenes/ui/log_panel.tscn
    └── HelpControllers      XRToolsViewport2DIn3D  scenes/ui/help_panel.tscn
```

| Node | What it does |
|---|---|
| `StartXR` | The XR Tools start node. It switches the viewport to XR, turns off v-sync (the headset paces the frames), asks for a 90 Hz refresh rate, sets the physics rate to match, and enables passthrough. It emits `xr_started` when the app gains focus and `xr_ended` when it loses it. |
| `WorldEnvironment` | The background is a fully transparent colour. Wherever the app draws nothing, the headset shows the camera image. A transparent background cannot light the scene, so the environment sets a fixed ambient colour. |
| `DirectionalLight3D` | One light, so virtual objects have shading. |
| `PassthroughSwitch` | Turns passthrough on or off through `StartXR` and swaps the background between transparent and an opaque colour. It applies the wanted state again every time the app gains focus. Call `toggle()` or `set_enabled()` on it. |
| `XRRig` | The player. Described below. |
| `SceneManager` | The Meta node that turns the headset's room scan into Godot nodes. It has to be a child of the `XROrigin3D`. Described in [The room](#8-the-room). |
| `SceneCapture` | Handles everything around the room scan: none exists yet, the user asks for a new one, one was just finished or cancelled, or permission is missing. |
| `AnchorManager` | The Meta node that creates, loads and removes spatial anchors, and puts a token scene at each one. It has to be a child of the `XROrigin3D`. Described in [Anchors](#9-anchors). |
| `RightPointer` and `FunctionPointer` | The XR Tools pointer: a ray from the right controller that reports what it points at and when the trigger is pressed. |
| `AnchorPlacer` | Turns a pointer press into a request: a new anchor on the surface, or the removal of the anchor pointed at. |
| `AnchorPersistence` | Keeps the list of anchors in a file, and asks for them again when the app starts. |
| `RoomMeshVisibility` | Shows or hides every node in the group `room_mesh`. The room wireframe starts hidden. |
| `RoomOverlayVisibility` | The same for the group `room_overlays`: the grid and label of every piece of the room. Its `visibility_changed` signal also switches the anchor tokens and the pointer. |
| `DepthVisibility` | The same for the group `depth_occlusion`, which holds the depth node of the rig. Depth occlusion starts off. |
| `Controls` | The button mapping. Each child turns one button of one hand into a `pressed` signal, and that signal is connected to a method in the Node dock. |
| `FallbackFloor` | An invisible, infinite floor at `y = 0`, so dropped objects land somewhere even where the room scan has gaps. |
| `StartArea` | Whatever should appear in front of the user. Its children are laid out in the editor as if the node's origin were the floor under the user's feet and -Z the direction they face. When the app gains focus, `place()` moves the node under the user's head and puts every child back at its authored spot. Physics bodies are held still there until something moves them. |
| `SessionLog` | Writes the XR session's life cycle to the log. |

The wiring between nodes is done with signal connections that you can see in the editor's Node dock:

| Signal | Connected to | Effect |
|---|---|---|
| `StartXR.xr_started` | `StartArea.place()` | The ball, the cube and the panels appear in front of you. |
| `Controls/ScanRoom.pressed` | `SceneCapture.rescan()` | The left Menu button starts a room scan. |
| `Controls/ToggleRoomMesh.pressed` | `RoomMeshVisibility.toggle()` | The left trigger shows or hides the wireframe. |
| `Controls/ToggleOverlays.pressed` | `RoomOverlayVisibility.toggle()` | The left X button shows or hides the room overlays. |
| `RoomOverlayVisibility.visibility_changed` | `AnchorManager.set_visible()` and `FunctionPointer.set_enabled()` | The anchor tokens and the pointer follow the overlays. |
| `Controls/TogglePassthrough.pressed` | `PassthroughSwitch.toggle()` | The left Y button switches passthrough. |
| `Controls/ToggleDepth.pressed` | `DepthVisibility.toggle()` | The right B button switches depth occlusion. |
| `FunctionPointer.pointing_event` | `AnchorPlacer._on_pointing_event()` | A trigger press on a surface places an anchor; on a token it removes the anchor. |
| `Controls/PlaceAnchorAtHand.pressed` | `AnchorPlacer.place_at_pointer()` | The right A button places an anchor in mid-air. |
| `StartXR.xr_started` | `AnchorPersistence.load_saved()` | Saved anchors are asked for when the app gains focus. |

### The player rig

`scenes/xr/xr_rig.tscn` holds everything that follows your body.

```
XRRig                          XROrigin3D
├── XRCamera3D                 XRCamera3D
│   └── EnvironmentDepth       OpenXRMetaEnvironmentDepth   scripts/environment_depth.gd
├── LeftController             XRController3D        tracker left_hand, default pose
│   ├── FunctionPickup         XRToolsFunctionPickup with scripts/select_button_pickup.gd
│   └── InputLog               Node                  scripts/xr_input_log.gd
├── RightController            (same, tracker right_hand)
├── LeftControllerVisuals      XRController3D        tracker left_hand, grip pose
│   │                                                scripts/controller_visuals.gd
│   ├── Model                  OpenXRFbRenderModel   scripts/controller_model.gd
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
| `OpenXRMetaEnvironmentDepth` | Vendors plugin, Meta | While visible, lets real things hide virtual things behind them. Hidden at start. See [Passthrough, overlays and depth](#10-passthrough-overlays-and-depth). |

### The ball and the cube

`blueprints/props/ball.tscn` is an inherited scene of the XR Tools `objects/pickable.tscn`. It adds a sphere mesh and a sphere collision shape, a bouncy physics material, and sets **Release Mode** to *Unfrozen* so the ball always falls when you let go.

`blueprints/props/cube.tscn` is made the same way with a box. It hardly bounces and does not roll, which makes it the better object for checking that something stays on a table.

### The plushie

`blueprints/props/plushie.tscn` is a creature that lives in your room. It shows how little it takes to make a virtual thing behave as if the real room were there for it: the room scan already gave every floor, wall and table a collision shape, so ordinary physics queries are enough.

```
Plushie              XRToolsPickable (a RigidBody3D)    scripts/wanderer.gd
├── CollisionShape3D                                    a capsule
├── Model            the imported model                 assets/models/plushie/GodotPlushie.glb
│   └── AnimationPlayer                                 Walk, Idle, PickedUp and 16 more
├── GroundRay        RayCast3D, down from its middle    is it standing on something?
├── FrontRay         RayCast3D, ahead                   is something in the way?
└── EdgeRay          RayCast3D, down a step ahead       does the ground go on?
```

- **It is a pickable**, like the ball: an inherited scene of the XR Tools `pickable.tscn`. Hands and controllers grab it with no extra work.
- **Its senses are three `RayCast3D` nodes.** They look at physics layer 1, *Static World*, where the solid pieces of the room are. You can see and move them in the editor.
- **`wanderer.gd` decides what to do** from those three answers, every physics step. In a hand or in the air it plays the held animation and does nothing else. On the ground it alternates between walking and resting. While walking it turns away when `FrontRay` hits something or `EdgeRay` hits nothing, which is how it avoids walls and stays on a table.
- **It moves by setting its own velocity** along the ground and leaving the vertical part to gravity. Rotation around the two horizontal axes is locked (**Axis Lock** in the Inspector), so it cannot fall over. The lock is lifted while it is held, and when you let go it is set back on its feet.
- **The model brings its own animations.** A `.glb` file is imported as a scene with an `AnimationPlayer`. The script only names which clip belongs to which state. The walking speed is chosen to match the walk clip, so the feet do not slide.

It starts hovering next to the ball and the cube, held still by `StartArea` like them, and it starts walking once you have put it down somewhere. If it is ever held still while it stands on something, it lets itself go as soon as `GroundRay` finds the ground.

### The panels

Three panels stand in a row, 2.5 metres from the user, each turned to face them, with about 40 centimetres between one and the next. They only show information, so they can stand far away and out of the way of your hands.

`LogPanel` in the middle is built from 3D nodes: a quad and `Label3D` text. It is 0.96 metres wide as a scene, and the stage scales it by 1.8 so the text is as readable at 2.5 metres as it would be close by.

The two help pages are something else: ordinary **2D interface** shown in the room. A headset app often needs that for a menu, a settings page or a score. You build it as a normal 2D scene with `Control` nodes, and XR Tools shows it.

`scenes/ui/help_panel.tscn` is an inherited scene of the XR Tools `objects/viewport_2d_in_3d.tscn`. That scene has three parts:

| Part | What it does |
|---|---|
| A `SubViewport` | Renders the 2D scene into a texture instead of onto the screen. |
| A quad | Shows that texture in the room. |
| A `StaticBody3D` | Gives the pointer something to hit, and turns its events into mouse events inside the 2D scene: a trigger press becomes a click at the spot the laser points at. |

The stage instances it twice, as `HelpHands` and `HelpControllers`, and gives each one its own 2D scene in the **Scene** property: `help_hands.tscn` and `help_controllers.tscn`. Each of those is a `PanelContainer` with a title and a `RichTextLabel`, and has no script.

The properties set in `help_panel.tscn`:

| Property | Value | Why |
|---|---|---|
| **Viewport Size** | 640 x 480 | The size of the 2D scene in pixels. |
| **Screen Size** | 1.14 x 0.855 | The size of the quad in metres. At 2.5 metres that makes the text about as large as on the log panel. |
| **Enabled** | Off | Switches the collision off. The pages only show text, so the pointer should pass through them to whatever is behind. |
| **Collision Layer** | 23 only | For when you switch the collision on. The default also includes layers 1 and 21: with layer 1 the ball would bounce off the panel, and with layer 21 a trigger press on it would place an anchor. |
| **Update Mode** | Throttled, 2 a second | The pages do not change, so they need no redrawing every frame. |
| **Unshaded** | On | The page is not darkened by the scene's light. |

**A panel with buttons** needs two more things. Switch **Enabled** on, so the pointer can hit it. And put it where nothing of the room is in the way: the pointer stops at the first thing it hits, and every wall and piece of furniture of the room scan is such a thing. A panel behind a real wall is drawn all the same, as if you saw it through the wall, but the laser ends at the wall and you cannot click it. Keep such a panel within about a metre of the user.

### The scripts

| Script | Attached to | Job |
|---|---|---|
| `log.gd` | Autoload `Log` | The application log. See [Logging and debugging](#13-logging-and-debugging). |
| `xr_session_log.gd` | `SessionLog` | Logs when XR starts, fails, gains or loses focus, and what the headset supports. |
| `xr_input_log.gd` | `InputLog` under each controller and hand | Logs every button, gesture, interaction-profile change, tracking change and pickup. |
| `select_button_pickup.gd` | Both `FunctionPickup` nodes | Lets a pinch grab on runtimes that report hands as a simple controller. See [Hands and controllers](#7-hands-and-controllers). |
| `controller_visuals.gd` | Both `…ControllerVisuals` nodes, and `RightPointer` | Hides its node, and so the controller model, the hints or the pointer's laser, while a tracked hand, not a controller, drives the tracker. |
| `passthrough_switch.gd` | `PassthroughSwitch` | Passthrough on or off. |
| `start_area.gd` | `StartArea` | Brings its children in front of the user. |
| `scene_capture.gd` | `SceneCapture` | The room scan: missing, requested, finished, cancelled, not permitted. |
| `room_surface.gd` | `blueprints/room/room_surface.tscn` and its variants | Builds one piece of the room from an entity of the scan. |
| `room_mesh.gd` | `blueprints/room/room_mesh.tscn` | Builds the wireframe of the captured room mesh. |
| `group_visibility.gd` | `RoomMeshVisibility`, `RoomOverlayVisibility`, `DepthVisibility` | Shows or hides a whole group of nodes. |
| `environment_depth.gd` | `EnvironmentDepth` in the rig | Asks the headset to measure depth while the node is visible, and to stop when it is hidden. |
| `controller_model.gd` | Both `Model` nodes in the rig | Makes the controller model draw before the depth is written, so depth occlusion does not hide it. |
| `xr_button.gd` | The children of `Controls` | Turns one button of one hand into a signal. |
| `wanderer.gd` | `blueprints/props/plushie.tscn` | Makes a pickable walk about on whatever it stands on. |
| `anchor_token.gd` | `blueprints/anchors/anchor_token.tscn` | Colours and labels the marker of one anchor, hides it until the headset has located the anchor, and highlights it while pointed at. |
| `anchor_placer.gd` | `AnchorPlacer` | Asks for a new anchor or for the removal of one. |
| `anchor_persistence.gd` | `AnchorPersistence` | The record of saved anchors. |
| `log_panel.gd` | `LogPanel` | Shows the latest log entries on a panel, and keeps the newest entry of chosen tags pinned below them. |

Two more autoloads, `XRToolsUserSettings` and `XRToolsRumbleManager`, are registered by the XR Tools plugin for its own nodes.

## 6. What happens when the app runs

1. Godot starts. Because OpenXR is enabled in the project settings, the engine connects to the headset's runtime before any scene is loaded.
2. The `Log` autoload writes its first entry with the renderer, the device and the Godot version.
3. The main scene loads. `StartXR` switches the viewport to XR and requests passthrough.
4. The headset reports that the session has begun. `StartXR` sets the refresh rate and the physics rate. `SceneManager` asks the headset for the saved room scan and creates one scene per entity as they arrive.
5. The headset gives the app **focus**, which means it is visible and receives input. `StartXR` emits `xr_started`. In response `SessionLog` writes what the headset supports, `PassthroughSwitch` applies passthrough again, `AnchorPersistence` asks the headset for the anchors saved in earlier sessions, and half a second later `StartArea` brings the ball, the cube and the panels in front of you.
6. From then on the headset updates the camera, the controller nodes, the hand nodes and the room anchors every frame. Your scripts react to their signals.
7. When you open the system menu, start a room scan or take the headset off, the app loses focus and `StartXR` emits `xr_ended`. When you come back, step 5 runs again.

## 7. Hands and controllers

### Trackers, poses and actions

The runtime describes each hand through a **tracker**, and a tracker offers several **poses**, which are positions with an orientation:

- the **aim** pose points the way you would point a laser. In the action map it is also bound to the pose named `default`;
- the **grip** pose sits where your palm closes around the controller handle.

Buttons and gestures do not reach your scripts under their hardware names. The **action map** (`openxr_action_map.tres`, edited in the **OpenXR Action Map** panel at the bottom of the editor) defines named **actions** such as `grip`, `trigger_click`, `ax_button` or `menu_button`, and binds them to the inputs of each kind of device. A set of bindings for one kind of device is an **interaction profile**. For the Quest Touch controller, for example, `grip` is bound to the squeeze value and `ax_button` to the A and X buttons.

### Two ways the app sees a tracked hand

When you put the controllers down, the headset tracks your bare hands, and each hand reaches the app in two ways at once:

1. As a **hand tracker**, `/user/hand_tracker/left` or `/user/hand_tracker/right`, with the position of 26 joints. This is what poses the hand mesh.
2. As the usual `left_hand` or `right_hand` **controller tracker**, now driven by a different interaction profile. The same `XRController3D` nodes keep working: their pose follows the hand, and gestures arrive as actions.

You can watch the switch in the log. On a Quest 3 the profile of each hand changes from the controller's to the hand's:

```
[input:left_hand] Interaction profile is now /interaction_profiles/oculus/touch_controller
[input:left_hand] Interaction profile is now /interaction_profiles/none
[input:left_hand] Interaction profile is now /interaction_profiles/ext/hand_interaction_ext
```

The hand tracker also says where its joints come from. While you hold a controller, the headset estimates your fingers from it and the log says `inferred from controller`. With bare hands it says `optical`, meaning the cameras see them.

### What a hand can do

The **hand interaction profile** offers three gestures, each as a value from 0 to 1. The action map binds them like this:

| Gesture | Action | Used here for |
|---|---|---|
| Grasp: closing the hand | `grip` | Picking things up |
| Pinch: thumb and index finger touching | `primary` | Nothing yet |
| Aim activate: pointing at something | `secondary` | Nothing yet |

Each gesture also has a "ready" flag, bound to `grip_click`, `primary_click` and `secondary_click`. A ready flag says that the hand is in a position where the gesture could happen, not that it happened, so these three switch on and off all the time while hands are tracked.

A tracked hand has no buttons. `menu_button`, `trigger_click`, `ax_button` and the others never fire, so anything mapped under `Controls` needs a controller.

### Why there are two controller nodes per hand

`LeftController` follows the default (aim) pose and carries the pickup. `LeftControllerVisuals` follows the grip pose and carries the controller model, because the model supplied by the headset is built around the grip pose.

The stage adds a third node for the right hand, `RightPointer`, for the pointer described in [Anchors](#9-anchors). Any number of `XRController3D` nodes can follow the same tracker. Each one picks the pose it needs.

### How grabbing works

`XRToolsFunctionPickup` creates an invisible sphere of 30 cm radius around the hand. Any object on the *Pickable Objects* physics layer inside that sphere can be grabbed. It also offers objects up to 5 m away that lie within 5 degrees of where the hand points, which is called a ranged grab.

Every frame the pickup reads the analog `grip` action of its controller. When the value passes the grip threshold (0.7 by default) it picks up the closest candidate. While held, the object is frozen, follows the hand, and sits on the *Held Objects* layer. On release the pickup hands the object the average velocity of the last few frames, which is what makes a throw.

Because closing a tracked hand also produces `grip`, the same pickup node serves controllers and hands.

### The pinch adapter

Some runtimes do not offer the hand interaction profile and report tracked hands as a *simple controller* instead. There is no grip value there, and a pinch arrives as a press of the `select_button` action. `scripts/select_button_pickup.gd` extends `XRToolsFunctionPickup` and forwards that press and release to the same grab and release code, so hands can grab on those runtimes too. The action it listens to is the exported property `select_pickup_button`. On a Quest 3 with current software the adapter stays idle.

To see what your headset sends, set the log panel's **Lowest Level** to *Debug* and use your hands. `xr_input_log.gd` writes a line such as `Pressed grip_click` for every action.

## 8. The room

### What the headset knows about your room

A Quest can scan the room you are in. The system feature is called **Space Setup**, and the result is stored on the headset, not in the app. It consists of **entities**. Each entity has:

- one or more **semantic labels** saying what it is: `floor`, `ceiling`, `wall_face`, `invisible_wall_face`, `door_frame`, `window_frame`, `wall_art`, `table`, `couch`, `bed`, `storage`, `screen`, `lamp`, `plant`, `other`, and `global_mesh`;
- a shape: a flat rectangle for a wall or floor, a box for furniture, or, for `global_mesh`, a triangle mesh of everything the headset saw;
- a position that the headset keeps tracking, so the entity stays aligned with the real thing.

An app needs the user's permission to read this. The Vendors plugin asks for it when the app starts.

### From entities to nodes

`OpenXRFbSceneManager` does the conversion. For every entity it:

1. creates an `XRAnchor3D` under the `XROrigin3D` and lets the headset keep it in place;
2. instances a scene as a child of that anchor. You choose the scene per label in the Inspector, with **Default Scene** for labels you leave empty;
3. calls `setup_scene(entity)` on the new scene, handing it the entity as an `OpenXRFbSpatialEntity`.

The scene then builds itself from the entity. This project uses three of the entity's methods:

| Method | Returns |
|---|---|
| `get_semantic_labels()` | The labels, as text |
| `create_collision_shape()` | A collision shape in the entity's shape |
| `create_mesh_instance()` | A mesh in the entity's shape |
| `get_triangle_mesh()` | The raw triangles, for the global mesh |

### The room blueprints

`blueprints/room/room_surface.tscn` is the scene for one piece of the room:

```
RoomSurface        StaticBody3D      scripts/room_surface.gd
└── Overlay        Node3D            in the group room_overlays
    └── Label      Label3D
```

`setup_scene()` puts the collision shape directly under the body, which makes the real surface solid for virtual objects. It puts the mesh under `Overlay`, drawn with the scene's exported **Material**, and writes the labels into `Label`. Keeping everything visible under `Overlay` means the overlay can be hidden without removing the collision.

The other scenes in the folder are inherited from it and change one or two properties:

| Scene | Assigned to the labels | Material | Solid |
|---|---|---|---|
| `room_surface.tscn` | Default Scene: everything not listed below | `room_other.tres` | Yes |
| `surface_floor.tscn` | `floor` | `room_floor.tres` | Yes |
| `surface_ceiling.tscn` | `ceiling` | `room_ceiling.tres` | Yes |
| `surface_wall.tscn` | `wall_face` | `room_wall.tres` | Yes |
| `surface_wall_invisible.tscn` | `invisible_wall_face` | `room_wall.tres` | No |
| `surface_door.tscn` | `door_frame` | `room_door.tres` | No |
| `surface_window.tscn` | `window_frame` | `room_window.tres` | No |
| `surface_furniture.tscn` | `table`, `couch`, `bed`, `storage` | `room_furniture.tres` | Yes |

A door frame, a window frame and an invisible wall mark a place in the room, not an obstacle. Their scenes leave the *Static World* physics layer, so objects pass through them.

The materials are in `assets/materials/`. They all use `assets/shaders/room_grid.gdshader` and differ in colour.

`blueprints/room/room_mesh.tscn` is assigned to `global_mesh`. It draws the captured triangles as a wireframe, with the material `room_wireframe.tres`, and has no collision. It is in the group `room_mesh`, which starts hidden.

### Scanning

`SceneManager` loads the saved scan by itself when the session starts. `SceneCapture` covers the rest:

| Situation | What happens |
|---|---|
| The headset has no scan of this room | `SceneCapture` asks the headset to start Space Setup. |
| You press the left Menu button | The same. Your app loses focus while you scan. |
| You finish the scan | All room nodes are removed and created again from the new scan. |
| You cancel the scan | Nothing changes. |
| The app may not read spatial data | `SceneCapture` asks for the permission and loads the room once it is granted. |

Entities arrive one by one, and the headset does not say when the last one has come. `SceneCapture` waits for half a second of silence and then writes one summary to the log, for example `Room loaded: 9 pieces {"floor":1,"wall_face":4,"table":1,…}`. The log panel keeps that entry on its bottom line until the room changes.

## 9. Anchors

### What a spatial anchor is

A **spatial anchor** is a point in the real room that the headset keeps track of. The app asks for one at some position. The headset remembers what its cameras see around that spot, gives the anchor an id (a UUID), and from then on reports where the point is, every frame. It can do so again after the headset was switched off, as long as it recognises the place.

Why not just store a position? Because coordinates are not stable between sessions. The origin of the play space can move, for example when the user sets up the boundary again, and the headset keeps refining its map of the room. A position saved today can point somewhere else tomorrow. An anchor is tied to the room itself.

The pieces of the room scan are anchors too. The headset creates those. The ones in this section are created by the app.

The headset stores two things about an anchor: its id and where it is. Anything else, such as what the anchor stands for or what colour its marker has, is the app's to keep. That is why this feature takes three nodes: one that talks to the headset, one that decides when to ask, and one that keeps the app's own record.

### The nodes

| Node | Type | Job |
|---|---|---|
| `XRRig/AnchorManager` | `OpenXRFbSpatialAnchorManager`, from the Vendors plugin | Talks to the headset. Its **Scene** property is `blueprints/anchors/anchor_token.tscn`. For every anchor it adds an `XRAnchor3D` under the `XROrigin3D`, named after the anchor's id, instances the scene under it and calls the scene's `setup_scene(entity)` method. The headset then moves that `XRAnchor3D`. |
| `XRRig/RightPointer/FunctionPointer` | `XRToolsFunctionPointer`, from XR Tools | A ray along the right controller's aim pose, with a laser and a dot where it hits. |
| `AnchorPlacer` | `scripts/anchor_placer.gd` | Listens to the pointer and asks the manager to create or remove an anchor. |
| `AnchorPersistence` | `scripts/anchor_persistence.gd` | Listens to the manager and keeps the record of anchors in `user://anchors.json`. |

Like the Scene Manager, the anchor manager and the pointer are added in the stage, as children of the rig instance. The rig itself knows nothing about anchors.

### The life of an anchor

**Placing.**

1. You point at a wall and press the right trigger. The pointer emits `pointing_event` with a *pressed* event that says what was hit and where.
2. `AnchorPlacer` sees that the target is not a token. It builds a transform at the hit point whose Z axis points away from the surface, picks a colour, and calls `create_anchor(transform, {"color": …})` on the manager. The transform is in global coordinates.
3. The manager asks the headset to create the anchor and to store it. This takes a moment.
4. When the headset confirms, the manager adds the `XRAnchor3D` and the token, and emits `openxr_fb_spatial_anchor_tracked` with `is_new` set.
5. `AnchorPersistence` adds the id and the colour to its record and writes the file.

**Removing.**

1. You point at a token and press the trigger. `AnchorPlacer` sees that the target is in the group `anchor_tokens` and calls `untrack_anchor(id)` on the manager. The id is the tracker name of the token's parent `XRAnchor3D`.
2. The manager removes the node, tells the headset to erase the anchor, and emits `openxr_fb_spatial_anchor_untracked`.
3. `AnchorPersistence` removes the id from its record and writes the file.

**Coming back.**

1. The app starts and `AnchorPersistence` reads its file.
2. When the app gains focus, `StartXR.xr_started` calls `load_saved()`. It hands the manager every id that is in the record and not in the scene, with `load_anchors()`.
3. The headset looks the ids up. For each one it finds, the manager adds the `XRAnchor3D` and the token and emits `openxr_fb_spatial_anchor_tracked`, this time without `is_new`.
4. Each token appears once the headset has recognised its surroundings.

`load_saved()` also runs when you come back from a room scan. A scan ends the XR session, and the manager drops all its anchors when a session ends. They are still stored on the headset, so asking again brings them back.

The manager's signals, and what they tell the app:

| Signal | When | `AnchorPersistence` |
|---|---|---|
| `openxr_fb_spatial_anchor_tracked(node, entity, is_new)` | An anchor is stored on the headset and its token is in the scene. `is_new` is true for one just created and false for one loaded. | Records a new anchor. |
| `openxr_fb_spatial_anchor_untracked(node, entity)` | An anchor was removed with `untrack_anchor()`. Not emitted when a session ends. | Deletes the record. |
| `openxr_fb_spatial_anchor_create_failed(transform, custom_data)` | The headset refused to create an anchor. | Logs a warning. |
| `openxr_fb_spatial_anchor_load_failed(uuid, custom_data, location)` | A saved anchor could not be loaded. | Logs a warning and keeps the record. |

### The token

`blueprints/anchors/anchor_token.tscn` is what you see at an anchor: a dark base, a glowing orb, a ring, and a label with the first six characters of the anchor's id.

```
AnchorToken          Area3D, extends XRToolsInteractableArea     scripts/anchor_token.gd
├── Pedestal         MeshInstance3D
├── Orb              MeshInstance3D
├── Ring             MeshInstance3D
├── Highlight        MeshInstance3D     a white ring, hidden until the pointer is on the token
├── CollisionShape3D                    a sphere, so the pointer has something to hit
└── Label            Label3D
```

- **It stands on its Z axis.** The base is at the origin and the orb is above it along +Z, so whoever places an anchor points Z away from the surface.
- **It is an area on layer 21**, *Pointable Objects*, and in the group `anchor_tokens`. The ball passes through it.
- **Its colour comes from the anchor.** `setup_scene(entity)` reads `entity.custom_data`, the dictionary given to `create_anchor()`. The orb and ring materials are marked *Local to Scene*, so every token has its own copy.
- **It hides until the headset has located the anchor.** A loaded anchor has no position at first, and the headset can lose one again. The parent `XRAnchor3D` emits `tracking_changed`; the token shows itself and switches its collision shape on only while tracking is true.
- **It lights up when pointed at.** XR Tools' pointer emits a `pointer_event` signal on whatever it hits, if the target has one. `XRToolsInteractableArea` is an `Area3D` with that signal. The token connects it to itself and shows the `Highlight` ring between the *entered* and *exited* events.

### The pointer

`XRToolsFunctionPointer` casts a ray from its parent controller, draws a laser along it, and reports what happens as `XRToolsPointerEvent` objects: *entered*, *moved*, *exited*, and, for the button named in **Active Button Action** (here `trigger_click`), *pressed* and *released*. Each event carries the pointer, the target and the hit position. It goes out twice: on the pointer's own `pointing_event` signal, and on the target's `pointer_event` signal.

The settings changed from their defaults are **Collide With Areas**, on because tokens are areas, **Laser Length**, set to end at the hit point, and **Show Target**, on.

The pointer's parent is a third controller node for the right hand, `RightPointer`, which follows the **aim** pose: the pose that points where the controller points. It carries `controller_visuals.gd`, so the laser disappears while a tracked hand drives the tracker. A hand cannot press the trigger, so it cannot place anchors.

The same pointer can operate 2D panels, as described under [The panels](#the-panels). `AnchorPlacer` only acts on bodies in physics layer 21, which such a panel is not in, so a click on a panel places nothing.

### The record

`user://anchors.json` maps each anchor's id to the data saved with it:

```json
{
	"3fa2c1d04b5e4c0e9a7f1d2c3b4a5968": {
		"color": "#8daeff"
	}
}
```

The record changes in two cases only: the headset confirms a new anchor, or you remove one. An anchor that could not be loaded keeps its record, because the usual reason is that the headset did not recognise the room, and it may the next time.

On a headset the file is in the app's private storage. `tools/pull_logs.sh` copies it next to the log files.

### Good to know

- Anchors belong to the app and the headset they were made on. Another headset, or the same project under another package name, does not see them.
- A token placed on a surface is not attached to the room scan. If you scan the room again and the wall ends up a centimetre away, the token stays where the anchor is.

## 10. Passthrough, overlays and depth

Three switches change what you see. None of them changes what is solid: the ball lands on your table whatever is shown.

### The room overlays, the anchors and the pointer (X)

Every room blueprint keeps its visible parts under a node called `Overlay`, which is in the group `room_overlays`. `RoomOverlayVisibility` shows or hides that group. The collision shapes are not under `Overlay`, so they stay.

The anchor tokens and the pointer belong to the same view, and they follow without any extra script. `RoomOverlayVisibility` emits `visibility_changed(shown)`, and that signal is connected to two methods that already exist: `set_visible()` on the `AnchorManager`, which shows or hides every anchor node, and `set_enabled()` on the `FunctionPointer`. With the pointer off, the trigger and the A button place nothing.

### Passthrough (Y)

`PassthroughSwitch` asks `StartXR` to change the blend mode and swaps the background between transparent and a dark colour. With passthrough off the app is plain virtual reality: you see the grids of your room, the tokens and the ball against a dark background.

### Depth occlusion (B)

Without it, virtual objects are always drawn on top of the camera image. Hold your hand in front of the ball and the ball is drawn over your hand, which looks wrong. This is the **occlusion** problem.

A Quest 3 can measure, many times a second, how far away the real world is in every direction: a **depth map**. `OpenXRMetaEnvironmentDepth` writes that map into the renderer's depth buffer before the scene is drawn. The renderer then treats the real world as if it were geometry: a virtual object behind your hand, your table or a door frame is not drawn there, and the camera image shows through.

| Part | What it does |
|---|---|
| `EnvironmentDepth`, a child of `XRCamera3D` in the rig | The plugin's node. It only works while it is visible, the session runs, and the headset is measuring. It is in the group `depth_occlusion` and starts hidden. |
| `scripts/environment_depth.gd`, on that node | Measuring costs performance, so the headset does it only while asked. The script asks when the node becomes visible and stops asking when it is hidden. It also asks the headset to leave your own hands out of the measurement, so the hand meshes drawn over them stay visible. |
| `DepthVisibility` in the stage | Shows or hides the group, which is how the B button switches the feature. |
| `scripts/controller_model.gd`, on the controller models | The controller model sits exactly where the real controller is, so the depth map would hide it. The depth node draws at **Render Priority** -50. The script gives the model's materials priority -100, so they are drawn first. |

What to expect:

- **Not every headset can do it.** A Quest 2 cannot measure depth. The script then logs a warning and nothing changes.
- **The depth map is coarse.** Edges of real objects look soft or jagged, and things far away are less exact.
- **Whatever lies on a real surface competes with it.** The grids and the anchor tokens sit exactly on your walls and furniture, so with depth occlusion on they can flicker or disappear. Hide them with X.
- **Transparent things are always tested.** A material with transparency is drawn after everything opaque, so a render priority cannot keep it in front of the depth map. This includes all text labels.
- **It is made for passthrough.** With passthrough off there is no camera image to show through.

## 11. The Meta API in this project

A Meta feature has to be switched on in up to three places.

**1. Project settings.** Under **Project Settings > XR > OpenXR**, with *Advanced Settings* switched on. They tell Godot which OpenXR extensions to request when the app starts.

| Setting (`xr/openxr/…`) | What it enables | Used here by |
|---|---|---|
| `environment_blend_mode` = Alpha | Start-up in passthrough | The whole app |
| `reference_space` = Stage | An origin fixed to the room | `XROrigin3D` |
| `extensions/hand_tracking` | The hand trackers with their 26 joints | `LeftHand`, `RightHand` |
| `extensions/hand_tracking_unobstructed_data_source` | Hand joints measured by the headset cameras | `LeftHand`, `RightHand` |
| `extensions/hand_tracking_controller_data_source` | Hand joints estimated from a held controller | `LeftHand`, `RightHand` |
| `extensions/hand_interaction_profile` | The hand interaction profile, which lets a tracked hand drive the `left_hand` and `right_hand` trackers | `LeftController`, `RightController` |
| `extensions/meta/passthrough` | Passthrough | `StartXR`, `PassthroughSwitch` |
| `extensions/meta/render_model` | Controller models from the headset | `OpenXRFbRenderModel` |
| `extensions/meta/hand_tracking_mesh` | Hand meshes from the headset | `OpenXRFbHandTrackingMesh` |
| `extensions/meta/simultaneous_hands_and_controllers` | Hands and controllers tracked at the same time | The rig as a whole |
| `extensions/meta/scene_api` | The room scan: floor, walls, furniture | `SceneManager` |
| `extensions/meta/anchor_api` | Spatial anchors, which the room scan is also built on | `SceneManager`, `AnchorManager` |
| `extensions/meta/environment_depth` | Live depth for occlusion | `EnvironmentDepth` |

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

The plugin also adds the permissions `com.oculus.permission.USE_SCENE` and `com.oculus.permission.USE_ANCHOR_API` on its own, because the scene and anchor APIs are enabled in the project settings. `USE_SCENE` is the one the user has to grant on the headset.

**3. Nodes.** The feature only does something once a node from the plugin is in the scene: `OpenXRFbRenderModel` under a controller, `OpenXRFbHandTrackingMesh` under a hand, `OpenXRFbSceneManager` and `OpenXRFbSpatialAnchorManager` under the origin, `OpenXRMetaEnvironmentDepth` under the camera. Passthrough is the exception. It needs no node, only the blend mode and a transparent background.

## 12. Physics layers

The project uses the layer numbers of XR Tools, so its ready-made nodes work with their default settings.

| Layer | Name | Used here for |
|---|---|---|
| 1 | Static World | The solid pieces of the room, and `FallbackFloor` |
| 3 | Pickable Objects | The ball, the cube and the plushie while they are free |
| 17 | Held Objects | Whichever of them is held |
| 21 | Pointable Objects | Every piece of the room, solid or not, and every anchor token, so the pointer can hit them |
| 23 | UI Objects | 2D panels that take pointer input. The two help pages only show text and have their collision switched off. |

A pickable object collides with layers 1, 2 and 3, and with held objects and hands (17 and 18). Layer 1 is why the ball lands on the floor and on your table. The pointer looks at layers 21 and 23 only, so its ray passes through the ball.

## 13. Logging and debugging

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
15:27:48.738 INFO  [app] TEMPLATE-TUTORIAL_Scheleton_KISA_MR_Starter 0.1.0 started {"date":"2026-12-03","debug_build":true,"device":"Quest 3","driver":"vulkan","godot":"4.7-stable (official)","renderer":"mobile"}
```

Use `debug` for things that happen many times a second or that only matter while hunting a problem, and `info` for things worth knowing about.

### Reading the log

| Where | How |
|---|---|
| In the headset | The log panel in the room. See below. |
| Live, over USB | `adb logcat -s godot` |
| Afterwards, as files | The engine writes everything, at every level and including engine and script errors, to `user://logs/`. See below. |

**The log panel** has two parts:

- The upper part rolls. It shows the 12 latest entries at level *Info* and above, and each new entry pushes the oldest one out. To also see every button, gesture and tracking change, select the `LogPanel` node and set **Lowest Level** to *Debug*.
- The bottom part is pinned. It shows the newest entry of each tag listed in the panel's **Pinned Tags**, in full, and nothing pushes it out. The template pins `room` and `anchors`, so you can always read what room is loaded and how many anchors there are. Add a tag there when something of your own must stay in view.

**The log files** are a Godot feature, switched on under **Project Settings > Debug > File Logging**. One file holds one session, from starting the app to closing it:

- `mr_starter.log` is always the latest session.
- When the app starts again, the engine renames that file to `mr_starter<date>T<time>.log` and begins a new one. The time in a file name is therefore the moment the *next* session started, not the moment its own session began. The file with the newest time in its name is the session before the latest.
- The files of the last few sessions are kept.

With the headset connected, `tools/pull_logs.sh` copies the files into `logs_from_headset/` and lists when each session began. It also copies `anchors.json`, the record of saved anchors. This only works for debug builds. Button and tracking entries make up most of a file. To read it without them:

```
grep -v ' DEBUG ' logs_from_headset/mr_starter.log
```

### What to look for

| Entry | Meaning |
|---|---|
| `Vulkan … - Forward Mobile - Using Device …` | Written by the engine: the renderer and the graphics chip. |
| `[app] … started {"device":"Quest 3", …}` | The app started. |
| `[xr] Session has focus {…}` | XR is running. `blend_mode` should be `alpha_blend` and `transparent_background` should be `true`. `refresh_hz` is the display rate. |
| `[passthrough] Passthrough is on` | The passthrough request was accepted. |
| `[depth] Depth occlusion is on {"hands_left_out":true}` | The headset is measuring depth. `hands_left_out` says whether your own hands are kept out of the measurement. |
| `[input:left_hand] Interaction profile is now …` | Which kind of device drives that hand: a controller or a tracked hand. |
| `[input:left_hand] Picked up Ball` | A pickup. |
| `[room] Room loaded: 9 pieces {…}` | The room scan was turned into nodes, with the number of pieces per label. Pinned on the panel. |
| `[room] The headset has no scan of this room` | There is nothing to load. The app asks for a scan next. |
| `[scan] Asking the headset for a room scan` | A scan was requested. It is followed by `Room scan finished` or by a warning that it was cancelled. |
| `[view] RoomMeshVisibility is shown` | A group of nodes was shown or hidden. |
| `[anchors] Anchor 3FA2C1 saved {"in_room":3,"saved":3}` | The headset stored a new anchor and the app recorded it. `in_room` counts the anchors in the scene, `saved` the ones in the record. Pinned on the panel. |
| `[anchors] Anchor 3FA2C1 removed {…}` | An anchor was removed from the headset and from the record. |
| `[anchors] Saved anchors loaded {"in_room":3,"saved":3}` | The headset has answered for every saved anchor. If `in_room` is lower than `saved`, some could not be loaded; a warning names each. |
| `[controls] ScanRoom: menu_button on left_hand` | A mapped button was pressed. Written at level *Debug*, so it is in the files but not on the panel. |
| `[start_area] Placed in front of the user` | The ball, the cube and the panels were brought to you. |

### Common problems

| Symptom | What to check |
|---|---|
| The background is black instead of your room | The `[xr] Session has focus` entry. If `blend_mode` is not `alpha_blend`, or the log warns that the headset did not accept passthrough, check `extensions/meta/passthrough` in the project settings and `meta_xr_features/passthrough` in the export preset. |
| The log says `XR did not start` | OpenXR could not be initialised. Check that the export preset uses XR mode OpenXR with the Meta plugin enabled. On a computer without a headset this message is expected. |
| No hand meshes | Hand tracking must be switched on in the headset's own settings. Hand tracking needs reasonable light. |
| A hand does not grab | Close the whole hand around the object; a pinch is not enough. If that does not work, set the panel to *Debug* and check which interaction profile and which actions your headset reports for hands. |
| No grids on your floor and walls | Read the pinned line at the bottom of the panel. An empty line, or `The headset has no scan of this room`, means there is nothing to load: press the left Menu button. A warning about permission means the app was not allowed to use spatial data: allow it in the headset's app permissions. |
| The grids do not line up with the room | The scan is out of date or was made carelessly. Scan again. |
| The trigger places nothing | The pointer only reacts to room surfaces and tokens. Without a room scan there is nothing to point at: scan the room, or use the A button. If the log warns that the headset could not create the anchor, check `extensions/meta/anchor_api` in the project settings. |
| An anchor is in the record but its token does not show | The headset has not recognised the place yet. Look around the spot where you left it, in good light. A warning that it could not be loaded means the headset no longer has it. |
| The ball is not where you are | Open and close the system menu. Regaining focus places the start area again. |
| A panel shows through a wall | The panels stand 2.5 metres ahead of where you were when the app gained focus. In a smaller room that is behind the wall, and without depth occlusion virtual things are drawn over everything real. Step back and open and close the system menu, or move the panels in `StartArea`. |
| A panel disappears when depth occlusion is on | It stands behind a real wall, and depth occlusion hides what is behind real things. |
| No controller models | Check `extensions/meta/render_model` in the project settings and `meta_xr_features/render_model` in the export preset. |
| The B button changes nothing | Look for a `[depth]` entry. A warning that the headset cannot measure depth is normal on a Quest 2. |
| With depth occlusion on, grids and tokens flicker or vanish | They lie exactly on real surfaces, and the depth measurement is coarse. Hide them with X, or switch depth off while you edit. |
| Nothing happens when you press the trigger or A | The pointer is off because the overlays are hidden. Press X. |
| A value set in the Inspector works on the computer but not on the headset | Run `tools/check_export.gd` after exporting. See [Testing without a headset](#14-testing-without-a-headset). |

## 14. Testing without a headset

Two scripts check the project from a terminal:

```bash
# Load every scene, script and resource
godot --headless --xr-mode off --path . -s tools/check_project.gd

# Run the main stage and test physics, grabbing, the room blueprints, the controls, anchors and logging
godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd

# After an export: check that the exported scenes kept every property
godot --headless --xr-mode off --path . -s tools/check_export.gd
```

The smoke test replaces the headset's room scan with a stand-in entity, so it can check that a ball dropped over a table comes to rest on it. For anchors it creates a tracker by hand, as the plugin does for each anchor, and checks that a token appears where the tracker says, can be hit by the real pointer, and hides again when tracking is lost. It also writes, reloads and empties an anchor record in a file of its own.

Both scripts print one Jolt warning that comes from XR Tools. The smoke test also reports that OpenXR failed to initialise, prints OpenXR errors where it asks for an anchor that no computer can create, and reports one unreadable anchor record that it wrote on purpose. All of these are expected: without a headset the app runs as a flat desktop preview.

The third script exists because a headset does not run your scene files. When Godot exports, it builds every scene and saves it again in a compact form, and that form is what goes into the app. A property can get lost on the way, and then the app behaves differently on the headset than on your computer. `tools/check_export.gd` compares each scene with its exported form and lists what is missing.

One way to lose a property is worth knowing. An exported array needs a default of its declared type:

```gdscript
@export var colors: PackedColorArray = PackedColorArray([Color.WHITE])   # kept
@export var colors: PackedColorArray = [Color.WHITE]                     # lost in the export
```

With the second form, whatever you set in the Inspector is dropped when the project is exported, and the app runs with the default.

What these checks cannot tell you is how the app behaves on a headset. Passthrough, tracking, gestures and the real room have to be tried on the device.

## 15. Extending the template

**Make something else wander.** Make a new inherited scene of `blueprints/props/plushie.tscn` and replace the `Model` child with your own model, or copy the scene and keep the three rays. Set the animation names in the Inspector, and adjust **Walk Speed** until the feet stop sliding. To let it walk on other things, or be stopped by other things, change the **Collision Mask** of the rays.

**Add an object you can pick up.**

1. Choose **Scene > New Inherited Scene** and pick `addons/godot-xr-tools/objects/pickable.tscn`.
2. Add a `MeshInstance3D` with your mesh, and give the existing `CollisionShape3D` a shape.
3. Set **Release Mode** to *Unfrozen*. Otherwise an object that starts in the start area freezes in mid-air again when you let go.
4. Save it in `blueprints/props/` and instance it under `StartArea` in `stages/mr_room.tscn`, at the spot where it should appear.

**Change what appears in front of the user.** Move, add or remove children of `StartArea`. Remember that its origin stands for the floor under the user's feet.

**Give one kind of surface its own look.** To change a colour, edit the material in `assets/materials/`. To change more, make a new inherited scene of `blueprints/room/room_surface.tscn`, give it another material, and assign it to the label's slot on the `SceneManager` node.

**Do something with every table.** Write a scene with a `setup_scene(entity)` method and assign it to the `table` slot of the `SceneManager`. The scene is created on each table of the room, already in the right place.

**Attach your own object to an anchor.** Make a scene with a `setup_scene(entity)` method and assign it to **Scene** on the `AnchorManager` node. Whatever you put in the dictionary passed to `create_anchor()` comes back as `entity.custom_data`, also after a restart, so that is where to keep what the object needs to rebuild itself.

**Show your own 2D interface in the room.** Build it as a 2D scene with `Control` nodes. Instance `scenes/ui/help_panel.tscn` under `StartArea` and assign your scene to **Scene**. If it has buttons, switch **Enabled** on and keep it close enough that no wall is in the way. To react to one of its buttons from the stage, call `connect_scene_signal()` on the panel, or connect inside your 2D scene.

**Show or hide a set of nodes with a button.** Put the nodes in a group. Add a `Node` with `scripts/group_visibility.gd` to the stage and set its **Group**. Then connect a button's `pressed` signal to its `toggle()` method. It also works for nodes that are created later.

**Keep something visible while depth occlusion is on.** Give its material a **Render Priority** below -50, the priority of the `EnvironmentDepth` node. It is then drawn before the depth of the room is written. This works for opaque materials only.

**React to a button.** Add a `Node` under `Controls`, attach `scripts/xr_button.gd`, choose the hand and the action, and connect its `pressed` signal to a method.

**Switch passthrough from your own code.** Call `toggle()` on the `PassthroughSwitch` node, or connect a signal to it.

**Log what your code does.** Call `Log.info("your_tag", "what happened")`.

## 16. Further reading

- Godot XR documentation: [setting up XR](https://docs.godotengine.org/en/stable/tutorials/xr/setting_up_xr.html), [AR and passthrough](https://docs.godotengine.org/en/stable/tutorials/xr/ar_passthrough.html), [hand tracking](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_hand_tracking.html), [OpenXR settings](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_settings.html), [deploying to Android](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html)
- Godot OpenXR Vendors manual: [passthrough](https://godotvr.github.io/godot_openxr_vendors/manual/meta/passthrough.html), [hand tracking](https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html), [scene manager](https://godotvr.github.io/godot_openxr_vendors/manual/meta/scene_manager.html), [spatial anchors](https://godotvr.github.io/godot_openxr_vendors/manual/meta/spatial_anchors.html), [environment depth](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)
- Godot XR Tools: [documentation](https://godotvr.github.io/godot-xr-tools/), in particular the [pickup function](https://godotvr.github.io/godot-xr-tools/docs/pickup/)
- The workshop session on AR in Godot by Bastiaan Olij, from which the hand and passthrough setup of this template comes: [recording](https://www.youtube.com/watch?v=Abb5pyP1r3w)

## 17. Credits and licenses

This template brings together parts and ideas from three starter projects: the Meta Scene Sample of Godot OpenXR Vendors, the EHU AR demo by Bastiaan Olij, and Quest Room Lab. The plushie character comes from Bastiaan Olij's demo. It is published under the MIT License, see [LICENSE](LICENSE). The bundled addons and reused parts keep their own licenses, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Notes for people working on the template itself, with its status, decisions and task list, are in [docs/DEVELOPMENT_NOTES.md](docs/DEVELOPMENT_NOTES.md).
