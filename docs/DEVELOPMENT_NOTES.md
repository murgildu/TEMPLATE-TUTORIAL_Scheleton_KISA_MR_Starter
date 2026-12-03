# Development notes

Internal notes for people working on the template itself: status, decisions, the task list and open questions. The [README](../README.md) is for people using and learning from the template, and describes only what exists.

Last updated 2026-12-03.

## Status

| Step | Content | State |
|---|---|---|
| 1 | Skeleton: passthrough, Mobile renderer, logging, Quest export | Done. Passed on a Quest 3 on 2026-12-03. |
| 2 | Input rig: controllers and tracked hands, both able to pick up a ball | Done. Passed on a Quest 3 on 2026-12-03. |
| 3 | Room: scanned surfaces with physics, captured-mesh wireframe, rescan | Done. Passed on a Quest 3 on 2026-12-03. |
| 4 | Anchors: persistent spatial anchors placed with a pointer | Done. Passed on a Quest 3 on 2026-12-03. |
| 5 | Toggles for passthrough, room overlays and anchors, and depth occlusion | Done. Passed on a Quest 3 on 2026-12-03. |
| 6 | Finish: help panels, second prop | Done. Passed on a Quest 3 on 2026-12-03, with the panel layout that followed the test. |

All six steps are merged into `main`. The first version is complete. What comes next is in "Deferred" and "Ideas".

The wandering plushie, the first addition after the first version, is merged into `main` as well.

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

What the headset log files showed (pulled with `tools/pull_logs.sh`, which works):

| Question | Answer |
|---|---|
| Renderer | `Vulkan 1.3.295 - Forward Mobile`, Adreno 740 |
| Runtime | Oculus 207.297.0, OpenXR 1.1.54 |
| Refresh and physics rate | 90 Hz each. Available rates: 72, 80, 90, 120. |
| Blend mode | `alpha_blend`; supported: `opaque`, `alpha_blend`. Transparent background on. |
| Profile with controllers | `/interaction_profiles/oculus/touch_controller` |
| Profile with tracked hands | `/interaction_profiles/ext/hand_interaction_ext`, passing through `/interaction_profiles/none` during the switch |
| What makes a hand grab | The `grip` value from the grasp gesture, read by the stock XR Tools pickup. Both hands picked the ball up and passed it between them. |
| `select_button` and `menu_button` with hands | Never fired, in any session. The pinch adapter is idle on this headset. |
| `grip_click`, `primary_click`, `secondary_click` with hands | Fire constantly. They are bound to the "ready" flags of the three hand gestures. |
| Hand tracker source | `inferred from controller` while holding controllers, `optical` with bare hands |
| Errors and warnings | Only the known Jolt warning |

Consequences:

- The assumption that Quest reports hands through the simple-controller profile was wrong for current Quest software. The README now explains the hand interaction profile and describes the adapter as a fallback.
- The adapter could be removed. It is kept because headsets on older software may still need it, and because it costs 16 lines.
- The log panel filled up with button and tracking entries. Those are now logged at debug level and the panel shows info and above.

### Headset result for step 3

Tested by hand on a Quest 3 on 2026-12-03. The tester reported everything as working, with one exception: the `Room loaded` entry could not be found.

What the log file of that session showed:

| Question | Answer |
|---|---|
| Room at launch | `Room loaded: 14 pieces`: 1 ceiling, 1 floor, 4 wall faces, 2 door frames, 2 tables, 3 storage, 1 global mesh. Loaded 1.3 seconds after the app started. |
| Wireframe toggle | The left trigger switched the room mesh 40 times. |
| Rescan | The left Menu button opened Space Setup. The app lost focus for 59 seconds, then logged `Room scan finished` and rebuilt the room. |
| Room after the rescan | `Room loaded: 19 pieces`, now also 1 window frame, 1 screen and 2 wall art. Screen and wall art have no blueprint of their own and use the default one. |
| Pickups | 44 with controllers and 29 with tracked hands. |
| `select_button` with hands | Still never fired. |
| Errors and warnings | Only the known Jolt warning |

The `Room loaded` entry was written both times. It was hard to find for two reasons:

- On the panel it is one of 12 rolling lines. Every wireframe toggle wrote two entries and every pickup and drop one each, so it was gone a few seconds after it appeared. It was also cut off after 66 characters, before most of the label counts.
- Among the files, the newest session is always `mr_starter.log`. The file whose name carries the newest time holds the session before it, because the engine names a file when it puts it aside.

Changes made in response. They were built after the headset test, so they have only been checked on desktop:

- The log panel has a pinned part at the bottom. It shows the newest entry of each tag in its `pinned_tags` property, in full and wrapped, through the new `Log.latest(tag)`. The template pins `room`.
- Entries that follow a scan request now use the tag `scan`. The tag `room` is left for what is loaded, so a cancelled scan does not replace the room summary on the panel.
- `xr_button.gd` logs a press at debug level. The effect of the press is already logged by the node that reacts to it.
- Rolling entries are cut at 88 characters instead of 66. At 66 the profile name of an `Interaction profile is now …` entry was cut off, and the slate has room for more.
- The app's start entry carries the date. `tools/pull_logs.sh` lists the sessions with the time each one began and marks the latest.
- The smoke test measures the panel: the pinned part must hold a room entry with all 16 labels, stay clear of 12 rolling entries, and fit on the slate.

To look at during the next headset test: the pinned line is readable at the bottom of the panel and does not touch the entries above it.

### Headset result for step 4

Tested by hand on a Quest 3 on 2026-12-03. The tester reported everything as working.

What the log file of that session showed:

| Question | Answer |
|---|---|
| Anchors asked for | 16: 14 with the pointer and 2 with the A button |
| Stored by the headset | All 16, each between 15 and 40 ms after the request |
| Located | All 16, within 5 ms of being stored |
| Removed | All 16. The record pulled from the headset was empty, as it should be. |
| Errors and warnings | Only the known Jolt warning |

What that session did not exercise:

- **A restart with anchors in the record.** The app ran once with this build and every anchor was removed before it closed, so `load_saved()` never had anything to load. Persistence across a restart, the point of the step, is still unverified.
- **A room scan with anchors in the room.**

Both are part of the step 5 check below.

### Headset result for step 5, and the rest of step 4

Tested by hand on a Quest 3 on 2026-12-03, in two sessions. The tester reported everything as working.

What the log files showed:

| Question | Answer |
|---|---|
| Anchors after a restart | The second session found a record of 6 anchors, asked for them 0.3 seconds after start, and had all 6 loaded 140 ms later: `Saved anchors loaded {"in_room":6,"saved":6}`. |
| Anchors after a room scan | The scan stopped the session. When it began again, all 6 were asked for and loaded again. |
| Left X | Pressed 13 times. Overlays hidden and shown each time. |
| Left Y | Passthrough off and on 3 times. |
| Right B | Depth occlusion on 4 times, each time with `hands_left_out` true. It ran for 49 seconds at the end of the first session. The engine printed no depth error. |
| Depth when the session stops | Switched off by `environment_depth.gd`, as intended. |
| Errors and warnings | Only the known Jolt warning |

Depth occlusion therefore works on the Mobile renderer, which no source project had tried.

Not exercised: depth occlusion while using tracked hands.

### A bug the headset log exposed: array properties lost in the export

The anchor record pulled from the headset had the colour `#ffffff` for every anchor. The stage sets a palette of four colours on `AnchorPlacer`, and on a computer the palette is used.

Cause: when Godot exports, it builds each scene and saves it again in a compact form. A property is saved only if it differs from the script's default. Two scripts declared a packed array with an array literal as its default:

```gdscript
@export var colors: PackedColorArray = [Color.WHITE]
```

The default is then a plain `Array`, the value from the scene is a `PackedColorArray`, the comparison between the two types fails, and Godot treats the value as unchanged and drops it. The exported app ran with the defaults: every token white, and the log panel pinning `room` only. The editor builds scenes the same way, so saving the stage from the editor would probably have dropped both properties from the scene file too.

Fix: give the default the declared type.

```gdscript
@export var colors: PackedColorArray = PackedColorArray([Color.WHITE])
```

Consequences:

- `tools/check_export.gd` compares every scene with its exported form and lists properties that went missing. It was tested by putting the faulty default back once: it reported `./StartArea/LogPanel: pinned_tags is missing`.
- The export keeps its converted scenes in `.godot/exported/` and does not notice a change in a script. That folder is now deleted before every export.
- Each anchor request logs its colour, so a wrong colour shows in the log.
- The six anchors placed on the test headset stay white. Their colour was saved with them.
- The fix is verified in the exported scene, not yet seen on the headset.

### Headset result for step 6: the end-to-end test

Tested by hand on a Quest 3 on 2026-12-03, in three sessions. The tester reported everything as working.

What the log files showed:

| Check | Result |
|---|---|
| Cube picked up with a controller and by hand | Yes: 13 pickups, 3 of them with a tracked hand |
| New tokens use the palette | Yes. 49 anchors were asked for, in all four colours, and the record holds the colours. |
| Overlays hidden while handling the cube and the ball | Yes |
| Tokens after a restart | Yes, twice: 8 saved and 8 loaded, then 4 saved and 4 loaded |
| A removed token stays gone | Yes. 4 were removed in the second session and the third found a record of 4. |
| Tokens after a room scan | Yes, after both scans of the third session |
| Errors and warnings | None from the app. The engine printed the known `Viewport Texture` message twice at each start. |

Reported by the tester only, since the log cannot show them: the help panel is readable, and the log panel pins the room and the anchors. The tabs of the help panel could not be clicked; see "After the step 6 test: the panels" below.

Not exercised in this test:

- **Depth occlusion with tracked hands.** The B button was not pressed in these sessions. Depth occlusion itself passed in the step 5 test, with controllers.
- **A cancelled room scan.** Both scans reported success, the first after 3 seconds. The path for a failed or cancelled scan has only run in the desktop test.

### After the step 6 test: the panels

**Report 1.** The tester could not reach the `Hands` tab of the help panel. The panel stood further away than the real wall, and the laser ended at the wall.

Cause: the start area put its children at fixed distances, 1.2 and 1.4 metres for the panels, whatever the room looked like. The pointer stops at the first collider it meets, and every piece of the room scan is one. Without depth occlusion the panel is still drawn, through the wall.

**First fix, rejected.** `start_area.gd` cast a ray from the head to each child and brought a blocked child closer, in front of the wall. The tester's verdict was that the placement got worse: near a wall the panels came close and ended up on top of each other, because each one was moved on its own.

**Report 2, the tester's preference.** The log panel can stand far away, since nothing on it is operated. The help panel should be split into its two pages, also far away, with enough space between the panels.

**What was built.**

- The wall-aware placement is gone. `start_area.gd` and `scene_capture.gd` are as they were at the end of step 6.
- Three panels in a row, 2.5 m ahead at a height of 1.5 m, each facing the user: `HelpHands` at 40 degrees to the left, `LogPanel` straight ahead, `HelpControllers` at 40 degrees to the right. The gaps are 0.38 m, about 8 degrees.
- The panels are larger, so the text keeps the size it had: the log panel is scaled by 1.8, and the help pages are 1.14 x 0.855 m for 640 x 480 pixels.
- The tabs are gone. `help_hands.tscn` and `help_controllers.tscn` are two 2D scenes, shown by two instances of `help_panel.tscn`.
- The help pages have their collision switched off. They only show text, and a collider far away would catch the pointer on its way to a wall.
- The smoke test checks distance, facing, height and the gaps of the three panels, and that the text of each page fits.

**What follows from this layout.**

- In a room smaller than about five metres across, the panels stand behind a wall and are seen through it.
- With depth occlusion on, a panel behind a real wall is hidden.
- Nothing in the app is operated with the pointer except anchors. The README explains what a panel with buttons needs: its collision on, and a place where no room surface is in the way.
- `AnchorPlacer` still acts on layer 21 only, so a clickable panel on layer 23 would not get anchors placed on it.

**Result.** Seen on the Quest 3 on 2026-12-03. The tester's verdict on the layout: "now it's perfect". It is merged into `main`.

### After the first version: the wandering plushie

Asked for on 2026-12-04, as a simple way to show what the room scan makes possible: a creature that walks about on whatever it collides with and can be picked up and moved.

- **The model** is the Godot plushie that came with the EHU AR demo and was never used there. The project owner confirmed that the demo was commissioned as open material and that crediting Bastiaan Olij covers it. Model, textures and animations are in `assets/models/plushie/`. The textures were scaled from 2048 to 1024, and the material lost its rim, subsurface and backlight settings, which the Mobile renderer does not use.
- **No navigation mesh.** The simple version was asked for. `blueprints/props/plushie.tscn` is an XR Tools pickable with three `RayCast3D` children on physics layer 1, and `scripts/wanderer.gd` walks, rests and turns away from walls and edges.
- **Walking speed** is 0.14 m/s. It was measured from the walk clip: the foot travels 0.38 model units during 0.44 seconds of ground contact, and the model is scaled by 0.16.
- **Import settings are kept minimal.** Setting loop modes in the import file makes Godot write about 2,000 lines per animation, so the three clips in use are set to loop in the script instead. `nodes/use_name_suffixes` is off, because with it on the clip `Sit_Loop` is renamed to `Sit` and collides with the existing one.
- **Axis locks also hold a held body.** With rotation locked on two axes, the plushie stayed upright in the hand whatever the hand did. The locks are lifted on pick-up and set again on drop.
- **It starts under `StartArea`**, hovering 42 cm to the right of centre, next to the ball and the cube, facing the user, and is held still like them until it is picked up. Regaining focus brings it back there. Its first start spot was on the floor 90 cm ahead; on the headset that was beyond a wall, the same mistake as with the panels: a spot that far from the user is not reliably inside the room. It still unfreezes itself whenever it is frozen with ground under it.
- The smoke test lets it wander for half a minute, marches it into a wall and around a table top, and picks it up at an angle and drops it. It was run three times, since the walk is random.

Headset check:

1. A plushie hovers to the right of the ball, facing you, and stays there until you take it.
2. Put on the floor, it walks and stops, turns away from walls and furniture, and does not walk through them.
3. Put on a table, it walks about on the table and does not fall off.
4. Held at an angle and let go, it lands on its feet.
5. Its feet do not slide much while it walks, and it is a sensible size.
6. Frame rate is still smooth.

First headset report, 2026-12-04: it moves all right, but it started outside the room. The start spot was changed as described above.

Second headset report, 2026-12-04, with the new start spot: accepted by the tester with enthusiasm. No log files were pulled for either test, so there is no record of how often it turned or why. It is merged into `main`.

Things only the headset can tell: how it looks, whether the scale and speed feel right, and how it behaves at the edges of the real scan, where the floor of the scan ends and only the fallback floor is left.

## Working rules

The same rules, written for an AI agent that works on this repository, are in `.claude/skills/mr-template-workflow/SKILL.md`. Claude Code loads that file by itself; point any other agent at it. Keep the two in step.

- One branch per build step or pair of steps. It is merged into `main` after its headset check passes.
- The APK is built from the command line. Installing and testing on the headset is done by hand.
- The README describes only what exists and is written for someone new to mixed reality. Status, decisions and plans go in this file.
- Code logs through the `Log` autoload, never with bare `print()`.
- Prefer nodes and editor wiring over code. Reach for a stock XR Tools or Vendors node first. Custom scripts have one job each and stay short.
- Before handing over a build, run `tools/check_project.gd` and `tools/smoke_test.gd`. Extend the smoke test when a step adds behaviour that can be checked on desktop.
- Delete `.godot/exported/` before exporting, and run `tools/check_export.gd` after. The desktop checks use the scene files; the headset uses their exported form.
- An exported array property gets a default of its declared type: `PackedStringArray([...])`, not `[...]`.
- After a headset test, read the pulled log files before recording a step as passed. They show which checks were really exercised.

## Where the template comes from

It merges three starter projects.

| Project | Carried forward | Left behind |
|---|---|---|
| Meta Scene Sample (Godot OpenXR Vendors) | The anchor-editing workflow: surface placement, floating placement, selection and removal, passthrough switching, depth toggle. The controller models (`OpenXRFbRenderModel`), the button labels attached to the controllers, and the controller layout. | `main.gd` as a single script; its hand-written ray pointer; the cone anchor; its own StartXR in `addons/common`. |
| EHU AR demo, the workshop project by Bastiaan Olij | `openxr_action_map.tres`, the hand and controller project settings, the hand meshes (`OpenXRFbHandTrackingMesh` + `XRHandModifier3D`), two XR Tools pickup nodes, the pickable ball and the captured-room wireframe shader. | `start_xr.gd` (XR Tools has its own); the plushie assets, which no scene used; the hole-punch occluder (deferred); the freeze-until-room-ready logic, replaced by props that hover until grabbed. |
| Quest Room Lab | The orb-and-ring anchor token (already an editable scene), the grid shader, the colour palette per surface type, the cube, and the Mobile renderer settings. Also three small rules: door, window and invisible-wall entities get no collider; an anchor that is not localized is hidden and cannot be hit by the pointer; hiding overlays never removes colliders. | Its code. About 2,000 lines built the room visuals, HUD, pointer and toys at runtime. See "Deferred" for the parts worth revisiting. |

The pinch adapter: `select_button_pickup.gd` was added to the workshop project so the ball could be picked up by hand. It forwards `select_button` press and release into XR Tools' grab and release, for runtimes that report hands through the simple-controller profile, where the action map binds only `select_button` and `menu_button` and there is no `grip` value. On current Quest software hands use the hand interaction profile instead and the adapter is idle; see the headset result above.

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
- `controller_visuals.gd` hides the controller model when the tracker's interaction profile looks like a hand profile. The headset log confirmed the rule: the hand profile is `ext/hand_interaction_ext`, which contains the marker `hand_interaction`.
- The Scene Manager is a child of the rig instance, added in the stage, not inside `xr_rig.tscn`. The rig stays a plain player rig and the stage owns the room configuration.
- Per-surface looks are separate material files assigned in inherited scenes. No colour is chosen in code.
- Whether a surface is solid is a node property: non-solid variants drop physics layer 1 and keep layer 21.
- `xr_button.gd` listens to the hand's tracker on the XR server instead of to a controller node, so the `Controls` branch can live in the stage without reaching into the rig.
- `group_visibility.gd` switches a whole group because room pieces are created at run time and there is no single node to hide. Step 5 reuses it for the surface overlays and the anchor tokens.
- The start area keeps being placed at session focus. Since props hover until grabbed, they do not need the room to exist first, and regaining focus after a scan places them again.
- The fallback floor stays. It matched the real floor in the headset test and catches objects where the scan has gaps.
- The pointer and the anchor manager are added in the stage, as children of the rig instance, like the Scene Manager. The pointer needs its own `XRController3D` on the aim pose: under a controller on the default pose, XR Tools assumes a palm pose and applies an offset. Adding it in the stage also lets its `pointing_event` be connected in the stage without making the rig's children editable.
- `RightPointer` reuses `controller_visuals.gd`, so the laser is hidden while a hand drives the tracker. The ray itself keeps running.
- The surface normal for a new token comes from the pointer's own `RayCast` child. XR Tools' pointer event carries the hit position but not the normal.
- The token hides itself and switches its shape off while its `XRAnchor3D` reports no tracking. `show_when_tracked` on the `XRAnchor3D` was tried first and dropped: its default is off, and switching it on does not hide a node that has not been tracked yet. The desktop test drives this with a real tracker, so the engine side is verified.
- Anchors are loaded on `StartXR.xr_started`, which fires at every focus gain. `load_saved()` skips ids already in the scene or already asked for, so the repeat is harmless, and it is what brings the tokens back after a room scan.
- `load_anchors()` is called with `erase_unknown_anchors` off. With it on, the plugin erases from the headset every anchor the list does not name, and `load_saved()` may ask for only part of the record.
- `anchor_persistence.gd` connects to the manager's signals in code, from its exported manager, as `scene_capture.gd` does. The connections a user would want to change (buttons, pointer, start-up) are in the scene file.
- There is no `depth_switch.gd` and no edit-mode script. Both switches are `group_visibility.gd` nodes: `DepthVisibility` shows or hides the depth node through the group `depth_occlusion`, and `RoomOverlayVisibility` hides the overlays and passes its `visibility_changed` signal straight to `AnchorManager.set_visible()` and `FunctionPointer.set_enabled()`. The group is what lets the stage reach a node inside the rig without making the rig's children editable.
- The depth node is part of the rig, under the camera, where the plugin wants it. `environment_depth.gd` on it starts the headset's depth provider when the node is visible and a session runs, and stops it otherwise, including when a session stops.
- Depth occlusion starts off. It costs performance, and it is the least tested part.
- Tokens are hidden through the manager's own `visible` property, which acts on the `XRAnchor3D` nodes. The token's own `visible` stays reserved for "located or not", so the two do not fight.
- The pointer's laser is set to show only while it hits something. That also hides it when the pointer is switched off.
- Hand removal is switched on with depth, so the hand meshes are not hidden by the real hands under them. Controller models get render priority -100 instead, below the depth node's -50.
- The help pages are set to physics layer 23 only, for when their collision is switched on. XR Tools' default for a 2D panel also includes layers 1 and 21, which would make the ball bounce off it and let a trigger press place an anchor on it. `AnchorPlacer` acts on layer 21 only.
- Buttons that drive the stage were left out of the help pages: a page is instanced at run time, so their signals could not be wired in the editor.
- The hole-punch occluder of the workshop project is not in step 3. It has only ever run on the Compatibility renderer, and a wrong result would cover the room in opaque surfaces. It is listed under "Deferred" as the way to get occlusion on a Quest 2, which has no depth sensor.

## What the Vendors plugin does with anchors

Read from the source of `OpenXRFbSpatialAnchorManager` at tag `5.2.0-stable`, because the manual does not say:

| Question | Answer |
|---|---|
| Does `create_anchor()` store the anchor on the headset? | Yes, in local storage. `openxr_fb_spatial_anchor_tracked` is emitted only after that succeeded. If storing fails the plugin logs an error and emits nothing. |
| What does `untrack_anchor()` do? | Removes the node, erases the anchor from local storage, and emits `openxr_fb_spatial_anchor_untracked` before the erase has finished. |
| Is `untracked` emitted when a session ends? | No. On `session_stopping`, and when the manager leaves the tree, it frees its nodes and forgets its anchors without a signal and without erasing anything. |
| Are anchors reloaded when a session begins again? | No. The app has to ask. |
| What does `erase_unknown_anchors` do in `load_anchors()`? | It queries every stored anchor of the app and erases those the given list does not name, silently. |
| Coordinates of `create_anchor()` | Global. The manager converts to the origin's space. |
| Where do the nodes go? | An `XRAnchor3D` named after the id is added under the `XROrigin3D`, as a sibling of the manager. The scene is instanced under it and its setup method is called after it is in the tree. |

So `untracked` always means a deliberate removal, and the record can be deleted on it. The Meta sample's own persistence relies on the same thing.

On the Quest 3 a room scan stops the session and begins a new one: the step 3 log shows `Session begun` a second time when Space Setup closes. Anchors therefore have to be asked for again after a scan.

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
| `xr_button.gd` | Done | Turns one button of one hand into a signal, so the mapping is a connection made in the editor. |
| `group_visibility.gd` | Done | Shows or hides every node of one group, including nodes that join later. |
| `scene_capture.gd` | Done | Requests a capture when room data is missing, rebuilds the room after a capture, handles the spatial-data permission, exposes `rescan()`. |
| `room_surface.gd`, `room_mesh.gd` | Done | The `setup_scene()` method the Vendors plugin calls on each room blueprint. |
| `anchor_token.gd` | Done | `setup_scene()` for the anchor token, its hover highlight, and hiding while the anchor is not located. |
| `anchor_placer.gd` | Done | A pointer press on a surface creates an anchor oriented to the hit normal; a press on a token removes it; one method places a floating anchor at the hand. |
| `anchor_persistence.gd` | Done | Saves anchor UUIDs and their colour to a JSON file in `user://`, and asks for them again at start-up. |
| `environment_depth.gd` | Done | Starts and stops the headset's depth measurement with the visibility of the depth node. Replaces the planned `depth_switch.gd`. |
| `controller_model.gd` | Done | Gives the controller model's materials a render priority below the depth node's. |
| `wanderer.gd` | Done | Makes a pickable walk about on whatever it stands on. |

## Planned controls

| Input | Action | Step |
|---|---|---|
| Either grip | Pick up, release to drop or throw | Done |
| Either hand, grasp | Pick up, open the hand to drop | Done |
| Left Menu | Capture or rescan the room | Done |
| Left trigger | Captured-mesh wireframe on or off | Done |
| Right trigger | Place a token on the pointed surface, or remove the pointed token | Done |
| Right A | Place a floating token at the hand | Done |
| Left X | Surface overlays, tokens and the pointer on or off | Done |
| Left Y | Passthrough on or off | Done |
| Right B | Live depth occlusion on or off | Done |

The overlays, the wireframe and live depth have separate controls. Hiding a table's overlay must leave the ball resting on the table.

## Blueprints

All planned blueprints exist.

| Scene | Content |
|---|---|
| `blueprints/room/room_surface.tscn` | One detected surface: collider, grid overlay, label. Variants (floor, wall, opening, furniture, other) are inherited scenes that differ only in an exported colour and in whether they have a collider. Each variant is assigned to a label slot of the Scene Manager in the Inspector. |
| `blueprints/room/room_mesh.tscn` | The captured triangle mesh as a wireframe. Visual only. |
| `blueprints/anchors/anchor_token.tscn` | Room Lab's orb-and-ring token as an `XRToolsInteractableArea`. |
| `blueprints/props/cube.tscn` | A second pickable, inherited from the XR Tools pickable like the ball. |
| `blueprints/props/plushie.tscn` | A pickable that wanders: the plushie model, three rays and `wanderer.gd`. |
| `scenes/ui/help_panel.tscn` | An inherited scene of the XR Tools 2D-in-3D viewport. The stage instances it twice, showing `help_hands.tscn` and `help_controllers.tscn`. |

## Done when

Met on 2026-12-03, apart from the two points listed under the step 6 result.

The template is ready when it passes one end-to-end Quest test: grab the ball with either input, drop it on a scanned table, hide the overlays, place a token, restart and find it in the same physical spot, then remove it and verify it stays gone. Repeat the room part after both a completed and a cancelled rescan.

## Deferred

None of these are in the first version. Each can be added later without restructuring.

| Item | Source | Why it might be wanted |
|---|---|---|
| XR Tools staging: fade, loading screen, scene switching | A working staging project, to be supplied | Multi-scene apps |
| Hands beyond grabbing: pinch-pointing to edit anchors, a pointer-operated tools panel so hands reach every command, and the rule that a nearby ball takes a pinch before anchor editing does | Earlier plan | Controller-free use |
| Letting a pinch act as well: binding `grip` or `trigger` to the pinch value of the hand interaction profile in the action map | Headset log of steps 1 and 2 | A pinch could grab, or drive the pointer so hands can edit anchors, with no script |
| Scene-surface occlusion with the hole-punch shader of the workshop project | EHU AR demo `hole_punch.gdshader` | Occlusion on a Quest 2, which has no depth sensor. Untested on the Mobile renderer. |
| Hardened anchor store: pending and timed-out requests, backup catalog, deletion confirmed by the headset before the record is removed, plus its tests | Room Lab `anchor_store.gd` | Reliability across rooms and failed requests |
| True-polygon room outlines and size badges | Room Lab `room_surface.gd` | Floors drawn to their real outline instead of a bounding rectangle |
| Diagnostics HUD, anchor-restore retry, cube spawning | Room Lab | Debugging on the headset |
| Desktop preview stage | Room Lab; XR Tools also ships desktop-support nodes | Working without a headset |
| Per-material depth occlusion demo | Meta sample `environment_depth.gdshader` | Soft occlusion edges on chosen objects |
| Godot's own render-model and spatial-entity nodes in place of the Meta-specific ones | Godot 4.7 docs | Headsets other than Quest. The docs do not say whether Quest supports them. |

## Ideas

Small additions that would show off what Godot and the room scan make possible, discussed on 2026-12-04. None is started.

| Idea | What it takes |
|---|---|
| Shadows of virtual objects on the real floor and tables | A material with `shadow_to_opacity` on the room surface blueprint. Untested on the Mobile renderer; shadows cost frame time. |
| Sound and touch: a bounce sound where the ball lands, a buzz on pick-up | XR Tools' `audio/pickable_audio.tscn` and its rumble nodes as children of the props, plus sound files. |
| Content that follows the room's labels: a plant on every table, a glow at every lamp, a sky window on wall art | One small scene per label, assigned to a slot of the Scene Manager. |
| A hoop or target anchored to a wall, with a score | An anchored scene with an `Area3D`, and a 2D page for the score. |
| A creature that finds its way with a navigation mesh | Baking a navigation mesh at run time from the room's colliders, for the plushie. Whether the room's shapes work as bake input, and how long baking takes on the headset, are unknown. |
| A button or lever on the real desk | One of XR Tools' interactables on an anchor. Controllers only for now. |

## To watch on the headset

- The wireframe shader has only run on the Compatibility renderer before. Look at it first when the room mesh is shown.
- A room piece whose anchor is not localized would sit at the origin with its collider active. Step 3 does not guard against that; watch for stray surfaces near the centre of the play space.
- Room Lab's own notes say live depth under the Mobile renderer was never checked on a headset. The plugin's source only checks for a Vulkan or OpenGL driver, and its shader has a branch for renderers other than Compatibility, so it is meant to work.
- The plugin reports depth as started as soon as it is asked, before the headset has answered. If the headset refuses, the log says `Depth occlusion is on` and the engine prints `Failed to start environment depth provider` next to it.
- With passthrough off and depth occlusion on, real things would cut holes into the picture. Nothing prevents that combination.
- Tracked hands emit no button actions at all on current Quest software, so nothing under `Controls` can fire by accident from a hand.
- The pointer's laser sits on the right-hand tracker, so it may show on a tracked hand even though hands cannot click it. If so, it gets hidden while hands are tracked.
- A tracked hand cannot click the pointer, but the ray still runs with the laser hidden, so a token may show its highlight ring when a hand happens to point at it.
- A saved anchor that never loads again stays in the record and is warned about at every start. Nothing removes such a record yet.

## Known noise

- Importing, exporting and the tool scripts print a Jolt warning about a custom solver bias. It comes from XR Tools' `pickable.tscn`.
- `Viewport Texture must be set to use it` is printed when a scene with the XR Tools 2D panel loads, at import and when the app starts. The panel sets the texture a moment later.
- The export log shows a script-type error, a deprecated `graph_offset` warning and "Viewport Texture must be set" errors. They come from XR Tools' own scenes: `examples/fall_damage.tscn`, `misc/hold_button.tscn`, `objects/viewport_2d_in_3d.tscn` and `objects/virtual_keyboard.tscn`.
- The manifest declares an optional eye-tracking permission. The Meta export plugin adds it even with the eye-tracking option off.
