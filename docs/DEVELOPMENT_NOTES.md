# Development notes

Internal notes for people working on the template itself: status, decisions, the task list and open questions. The [README](../README.md) is for people using and learning from the template, and describes only what exists.

Last updated 2026-12-03.

## Status

| Step | Content | State |
|---|---|---|
| 1 | Skeleton: passthrough, Mobile renderer, logging, Quest export | Done. Passed on a Quest 3 on 2026-12-03. |
| 2 | Input rig: controllers and tracked hands, both able to pick up a ball | Done. Passed on a Quest 3 on 2026-12-03. |
| 3 | Room: scanned surfaces with physics, captured-mesh wireframe, rescan | Not started |
| 4 | Anchors: persistent spatial anchors placed with a pointer | Not started |
| 5 | Toggles for passthrough, edit mode, wireframe and depth occlusion | Not started |
| 6 | Finish: help panel, second prop | Not started |

Steps 1 and 2 are merged into `main`.

### Headset result for steps 1 and 2

Tested by hand on a Quest 3 on 2026-12-03.

| Check | Result |
|---|---|
| Opens into passthrough | Yes |
| Controllers: grip grabs, release throws, ball lands at real floor height | Yes |
| Hands: meshes appear, pinch grabs, release drops | Yes |
| Switching between hands and controllers mid-session | Yes |
| A hand mesh is drawn around a held controller | Yes, and it looks right |
| Ranged grab | Works; acceptable for now |
| Ball and panel return after the system menu | Yes |
| Left-hand menu gesture produces `menu_button` | No. Hands cannot trigger anything bound to Menu. |
| Errors in the log | None |

Open from this test:

- The log panel fills up with button and gesture entries, so the start-up lines could not be read back. Fixed in step 3 by keeping that stream off the panel.
- The exact action and interaction-profile names for tracked hands still have to be read from the log file. `grip_click` was seen on the panel, but it is not yet known whether with hands or with controllers.

## Working rules

- One branch per build step or pair of steps. It is merged into `main` after its headset check passes.
- The APK is built from the command line. Installing and testing on the headset is done by hand.
- The README describes only what exists and is written for someone new to mixed reality. Status, decisions and plans go in this file.
- Code logs through the `Log` autoload, never with bare `print()`.
- Prefer nodes and editor wiring over code. Reach for a stock XR Tools or Vendors node first. Custom scripts have one job each and stay short.
- Before handing over a build, run `tools/check_project.gd` and `tools/smoke_test.gd`. Extend the smoke test when a step adds behaviour that can be checked on desktop.

## Where the template comes from

It merges three starter projects.

| Project | Carried forward | Left behind |
|---|---|---|
| Meta Scene Sample (Godot OpenXR Vendors) | The anchor-editing workflow: surface placement, floating placement, selection and removal, passthrough switching, depth toggle. The controller models (`OpenXRFbRenderModel`), the button labels attached to the controllers, and the controller layout. | `main.gd` as a single script; its hand-written ray pointer; the cone anchor; its own StartXR in `addons/common`. |
| EHU AR demo, the workshop project by Bastiaan Olij | `openxr_action_map.tres`, the hand and controller project settings, the hand meshes (`OpenXRFbHandTrackingMesh` + `XRHandModifier3D`), two XR Tools pickup nodes, the pickable ball, the captured-room wireframe, the hole-punch occlusion shader, and the rule that the ball stays frozen until the room has colliders. | `start_xr.gd` (XR Tools has its own); the plushie assets, which no scene used. |
| Quest Room Lab | The orb-and-ring anchor token (already an editable scene), the grid shader, the colour palette per surface type, the cube, and the Mobile renderer settings. Also three small rules: door, window and invisible-wall entities get no collider; an anchor that is not localized is hidden and cannot be hit by the pointer; hiding overlays never removes colliders. | Its code. About 2,000 lines built the room visuals, HUD, pointer and toys at runtime. See "Deferred" for the parts worth revisiting. |

The gesture workaround: in the action map, the simple-controller profile binds only `select_button` and `menu_button`. XR Tools pickup reads the analog `grip` action, which tracked hands do not produce. `select_button_pickup.gd` forwards `select_button` press and release into XR Tools' grab and release. It was added to the workshop project for the pickable ball and is carried over unchanged, together with the action map, the hand settings and the export settings.

## Decisions

| Topic | Decision |
|---|---|
| Renderer | Mobile. Quest Room Lab is the only source project already set up for it; the other two have only run on Compatibility. |
| Scope of the first version | Simple versions only. Room Lab's larger systems are deferred. |
| Staging | Not now. `stages/mr_room.tscn` is the main scene and stays self-contained, so it can later be moved under XR Tools staging using a working staging project as the reference. |
| Hands | Basic only: tracked hands pick up and drop objects. Anchor editing and the toggles are controller-only. |
| Versions | Godot 4.7, OpenXR Vendors 5.2.0, XR Tools 4.5.2. |
| Reference space | Stage, as in the Meta sample and Room Lab. |
| Physics engine | Jolt, as in the workshop project and Room Lab. |
| Project name | Same as the repository. |
| Android package | `eus.ehu.murgildu.mrstarter`. It must not change once installed, because the headset ties saved room data and anchors to it. |
| Headsets | Quest 3 is the target. Quest 2 is allowed in the export preset. |
| Logging | A `Log` autoload with levels and tags. Entries go to the engine output, to rotating files in `user://logs` written by the engine's own file logging, and to a log panel in the room. |
| Physics layers | The XR Tools numbering, so stock nodes work with their default masks. The Meta sample and Room Lab both put anchor tokens on layer 3, which XR Tools uses for pickables; tokens go on layer 21 instead. |

Notes on these:

- The XR Tools copy is the one bundled with the Meta Scene Sample. Its `plugin.cfg` says 4.5.1, but its changelog is at 4.5.2 and it contains a Godot 4.7 fix that the workshop project's copy lacks.
- Foveation is set through the VRS mode project setting, as Room Lab does. The foveation-level settings used by the workshop project apply to the Compatibility renderer only and are left out.
- The rig uses two controller nodes per hand. One follows the default pose and carries the pickup, exactly as in the workshop project. The other follows the grip pose and carries the controller model and hints, exactly as in the Meta sample. Both configurations are unchanged from sources that work.
- `passthrough_switch.gd` was built in step 1 instead of step 5, so that passthrough is also applied when the session gains focus. That is the timing the two working source projects use; XR Tools alone applies it only at start-up.
- `start_area.gd` replaces the freeze-until-room-ready logic of the workshop project. Props hover in front of the user until grabbed. Step 3 changes its trigger from session focus to room ready.
- The fallback floor is an invisible plane at ground level, so objects land somewhere before the room is scanned. Step 3 decides whether it stays once real room surfaces exist.
- `controller_visuals.gd` hides the controller model when the tracker's interaction profile looks like a hand profile. The rule is a guess until the headset log shows the real profile names.

## What XR Tools owns

| Job | Stock node | Replaces |
|---|---|---|
| XR start-up, refresh rate, physics rate | `xr/start_xr.tscn` (`XRToolsStartXR`) | three different start scripts |
| Pointing, laser, hover and press events | `functions/function_pointer.tscn` | the Meta sample's ray code and Room Lab's `_update_ray` |
| Grab, release, throw | `functions/function_pickup.tscn` + `objects/pickable.tscn` | Room Lab's `physics_toy.gd` grab code |
| Hover highlight on tokens | `XRToolsInteractableArea` and its `pointer_event` signal | collision-layer checks in the Meta sample's `main.gd` |
| Help panel | `XRToolsViewport2DIn3D` showing a normal 2D scene | Room Lab's code-built HUD |

One pointer serves both anchor editing and the help panel.

XR Tools has nothing for room capture, spatial anchors, live depth or passthrough switching. Those stay on the Vendors nodes: `OpenXRFbSceneManager`, `OpenXRFbSpatialAnchorManager` and `OpenXRMetaEnvironmentDepth`. Neither the XR Tools documentation nor the Vendors manual covers tracked-hand grabbing, so that part rests on the adapter.

## Scripts

| Script | State | Job |
|---|---|---|
| `log.gd` | Done | The `Log` autoload. |
| `log_panel.gd` | Done | Shows the latest log entries on a panel in the room. |
| `xr_session_log.gd`, `xr_input_log.gd` | Done | Log the XR session life cycle, and every button, gesture, interaction profile and tracking change. |
| `select_button_pickup.gd` | Done | The pinch-to-grab adapter. |
| `controller_visuals.gd` | Done | Hides the controller model and hints while a tracked hand drives the tracker. |
| `start_area.gd` | Done | Brings its children in front of the user and holds physics bodies still until they are grabbed. |
| `passthrough_switch.gd` | Done | Passthrough on or off, with the environment background kept in step. |
| `xr_button.gd` | Step 3 | Turns one controller button into a signal, so "X toggles edit mode" is a connection made in the editor. |
| `scene_capture.gd` | Step 3 | Requests a capture when room data is missing, rebuilds the room after a capture, exposes `rescan()`. |
| `room_surface.gd`, `room_mesh.gd` | Step 3 | The `setup_scene()` method the Vendors plugin calls on each room blueprint. |
| `anchor_token.gd` | Step 4 | `setup_scene()` for the anchor token, plus its hover highlight. |
| `anchor_placer.gd` | Step 4 | A pointer press on a surface creates an anchor oriented to the hit normal; a press on a token removes it; one method places a floating anchor at the hand. |
| `anchor_persistence.gd` | Step 4 | Saves anchor UUIDs and their colour to a JSON file in `user://`. |
| `depth_switch.gd` | Step 5 | Live depth occlusion on or off. |

## Planned controls

| Input | Action | Step |
|---|---|---|
| Either grip | Pick up, release to drop or throw | Done |
| Either hand, pinch | Pick up, release to drop | Done |
| Left Menu | Capture or rescan the room | 3 |
| Left trigger | Captured-mesh wireframe on or off | 3 |
| Right trigger | Place a token on the pointed surface, or remove the pointed token | 4 |
| Right A | Place a floating token at the hand | 4 |
| Left X | Anchor edit mode on or off: surface overlays, tokens and the pointer | 5 |
| Left Y | Passthrough on or off | 5 |
| Right B | Live depth occlusion on or off | 5 |

The overlays, the wireframe and live depth have separate controls. Hiding a table's overlay must leave the ball resting on the table.

## Planned blueprints

| Scene | Content |
|---|---|
| `blueprints/room/room_surface.tscn` | One detected surface: collider, grid overlay, label. Variants (floor, wall, opening, furniture, other) are inherited scenes that differ only in an exported colour and in whether they have a collider. Each variant is assigned to a label slot of the Scene Manager in the Inspector. |
| `blueprints/room/room_mesh.tscn` | The captured triangle mesh as a wireframe. Visual only. |
| `blueprints/anchors/anchor_token.tscn` | Room Lab's orb-and-ring token as an `XRToolsInteractableArea`. |
| `blueprints/props/cube.tscn` | A second pickable. |

## Remaining steps

**3. Room.** Add the Scene Manager, the `room_surface` blueprint and its variants, the wireframe blueprint and `scene_capture.gd`, and have the start area place its props once the room is ready instead of at session focus. The surfaces use Room Lab's grid shader and palette over the workshop project's hole-punch occluder. Room physics comes from the semantic surfaces only; the captured mesh is visual, so showing the wireframe cannot add a second overlapping collider.

Headset check, which is the first milestone: put the controllers down, pick up the ball by hand, drop it on a real table. Repeat after a completed rescan and after a cancelled one.

**4. Anchors.** Add the Spatial Anchor Manager with the token blueprint, the pointer on the right controller, `anchor_placer.gd` and `anchor_persistence.gd`. Persistence keeps its own record of saved anchors and changes it only when an anchor is created or deliberately removed. The Meta sample instead rewrites its file from the anchors currently loaded, so a saved anchor that did not load in one session is dropped at the next save.

Headset check: place tokens on a wall, a table and the floor, place a floating one, remove one, restart the app, and confirm the rest are in the same physical spots and the removed one stays gone.

**5. Toggles and depth.** Wire the remaining buttons with `xr_button.gd` nodes, add the depth node under the camera and `depth_switch.gd`, and update the controller hint labels. The controller models need a lower render priority than the depth node so they are not occluded.

Headset check: every row of the controls table, including that hiding overlays leaves the colliders in place.

**6. Finish.** Add the cube as a second pickable and the help panel, and extend the README with the room, anchor and depth sections.

Headset check: the end-to-end test below.

## Done when

The template is ready when it passes one end-to-end Quest test: grab the ball with either input, drop it on a scanned table, hide the overlays, place a token, restart and find it in the same physical spot, then remove it and verify it stays gone. Repeat the room part after both a completed and a cancelled rescan.

## Deferred

None of these are in the first version. Each can be added later without restructuring.

| Item | Source | Why it might be wanted |
|---|---|---|
| XR Tools staging: fade, loading screen, scene switching | A working staging project, to be supplied | Multi-scene apps |
| Hands beyond grabbing: pinch-pointing to edit anchors, a pointer-operated tools panel so hands reach every command, and the rule that a nearby ball takes a pinch before anchor editing does | Earlier plan | Controller-free use |
| Removing the adapter by binding `grip` and `trigger` in the action map for the Microsoft hand-interaction profile, which Godot 4.7 includes | XR Tools review | No custom pickup script; a pinch could also drive the pointer |
| Hardened anchor store: pending and timed-out requests, backup catalog, deletion confirmed by the headset before the record is removed, plus its tests | Room Lab `anchor_store.gd` | Reliability across rooms and failed requests |
| True-polygon room outlines and size badges | Room Lab `room_surface.gd` | Floors drawn to their real outline instead of a bounding rectangle |
| Diagnostics HUD, anchor-restore retry, cube spawning | Room Lab | Debugging on the headset |
| Desktop preview stage | Room Lab; XR Tools also ships desktop-support nodes | Working without a headset |
| Per-material depth occlusion demo | Meta sample `environment_depth.gdshader` | Soft occlusion edges on chosen objects |
| Godot's own render-model and spatial-entity nodes in place of the Meta-specific ones | Godot 4.7 docs | Headsets other than Quest. The docs do not say whether Quest supports them. |

## To watch on the headset

- The Meta sample's and the workshop project's shaders and materials have only run on the Compatibility renderer. The hole-punch occluder and the wireframe are the ones to look at first under Mobile.
- Room Lab's own notes say live depth under the Mobile renderer was never checked on a headset.
- Tracked hands also emit `menu_button`. Once the Menu button triggers a rescan in step 3, that gesture will trigger it too. It is useful if intended and a nuisance if it fires by accident.
- The pointer's laser sits on the right-hand tracker, so it may show on a tracked hand even though hands cannot click it. If so, it gets hidden while hands are tracked.
- Whether the Vendors plugin reports an anchor as untracked only on deliberate removal or also when a session ends decides how `anchor_persistence.gd` treats that signal. This is checked in step 4 before relying on it.

## Known noise

- Importing, exporting and the two tool scripts print a Jolt warning about a custom solver bias. It comes from XR Tools' `pickable.tscn`.
- The export log shows a script-type error, a deprecated `graph_offset` warning and "Viewport Texture must be set" errors. They come from XR Tools' own scenes: `examples/fall_damage.tscn`, `misc/hold_button.tscn`, `objects/viewport_2d_in_3d.tscn` and `objects/virtual_keyboard.tscn`.
- The manifest declares an optional eye-tracking permission. The Meta export plugin adds it even with the eye-tracking option off.
- `tools/pull_logs.sh` has not been run against a headset yet.
