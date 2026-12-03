---
name: mr-template-workflow
description: How to add or change anything in this Godot mixed reality starter template for Meta Quest - a feature, a scene, a script, a fix, the README, a build or a headset test. Use this skill before every change to this repository, even a small one, and before answering "how should we add X". It records the owner's design rules (ready-made XR Tools nodes first, nodes over code, keep it simple, a README written for newcomers), the loop every change goes through (branch, desktop checks, APK, the owner's headset test, logs, merge), and the traps that only show up on the headset.
---

# Working on the MR starter template

This repository is a teaching template. Its readers are students and developers who have never built for a headset, and its owner is a university XR lab that will grow it step by step. That decides almost every choice below: something a newcomer can open and understand beats something more capable.

Two files hold what this skill does not repeat. Read them before planning a change.

- `README.md` describes what exists and how it works, for a newcomer.
- `docs/DEVELOPMENT_NOTES.md` holds the status, every decision with its reason, the result of every headset test, findings about the plugins, and the lists "Deferred" and "Ideas".

## The stack, which is settled

Godot 4.7, the **Mobile** renderer, Jolt physics, OpenXR, Godot OpenXR Vendors 5.2.0, Godot XR Tools 4.5.2. The target is Quest 3, and Quest 2 has to keep working. The owner chose the Mobile renderer on outside advice. Do not propose another one.

## Design rules

**1. Look for a ready-made node before writing anything.** The owner's first requirement was to use XR Tools as much as possible instead of building from scratch. So the first step of any feature is to look in `addons/godot-xr-tools/` and `addons/godotopenxrvendors/`, and in Godot itself. Things that are already there and easy to miss:

| Need | Where |
|---|---|
| Starting XR, refresh rate, passthrough | `xr/start_xr.tscn` |
| Grabbing, throwing, ranged grab | `functions/function_pickup.tscn`, `objects/pickable.tscn` |
| Pointing and clicking | `functions/function_pointer.tscn`, `XRToolsPointerEvent`, `XRToolsInteractableArea` |
| A 2D interface in the room | `objects/viewport_2d_in_3d.tscn` |
| Buttons, levers, sliders, snap zones | `interactables/`, `objects/snap_zone.tscn` |
| Sounds and vibration for held objects | `audio/`, `rumble/` |
| Room scan, anchors, controller models, hand meshes, depth | The `OpenXRFb…` and `OpenXRMeta…` nodes of the Vendors plugin |

Never edit the addons. If one behaves in a way its manual does not explain, read its source at the release tag and write the finding into the notes.

**2. Prefer nodes and wiring to code.** A learner who opens a scene should see how it works. In practice:

- Set behaviour with Inspector properties, not with constants in a script.
- Connect signals in the scene file, so they show in the Node dock. A signal can often go straight to a method that already exists, such as `set_visible()` or `set_enabled()`, with no script in between.
- Make a variant by inheriting a scene and changing a property, as the room surfaces do.
- Reach a set of nodes, or a node inside an instanced scene, through a group. Do not switch on "editable children".
- Reuse the small pieces the project already has: `xr_button.gd` (a button as a signal), `group_visibility.gd` (show or hide a group), the `Log` autoload, `StartArea`, and the blueprint pattern below.

**3. When a script is needed, keep it to one job.** Short, typed, with a `##` comment on the script and on every exported property, because those comments show in the Inspector. Say why, not what. Log through `Log.info(tag, message, data)` and never with `print()`: on a headset the log file is the only record of what happened.

**4. Build the simple version.** The owner wants a simple template that evolves, not a complete one. When they ask for something simple, take them at their word: the wandering plushie uses three ray nodes, not a navigation mesh, because that was the request. Put the more capable idea into "Deferred" or "Ideas" in the notes instead of building it.

**5. Put things where they belong.**

| Folder | Content |
|---|---|
| `stages/` | Playable scenes. `mr_room.tscn` is the main one. |
| `scenes/` | Larger assembled scenes: the player rig in `xr/`, panels in `ui/`. |
| `blueprints/` | Reusable scenes that get instanced: `props/`, `room/`, `anchors/`. |
| `scripts/` | All GDScript. |
| `assets/` | Materials, shaders, models with their textures. |
| `tools/` | Checks and helpers. Not exported with the app. |
| `docs/` | The development notes. |

**6. The stage owns the features, the rig stays plain.** Nodes that belong to a feature (scene manager, anchor manager, pointer) are added in the stage, as children of the rig instance. A scene the plugin creates at run time, for a room piece or an anchor, is a blueprint with a `setup_scene(entity)` method.

**7. Use the XR Tools physics layers,** so its nodes work with their defaults: 1 static world, 3 pickable, 17 held, 21 pointable, 23 UI.

**8. Do not assume the room is large.** The start area places things relative to the user, and a real wall may be a metre away. Whatever has to be grabbed or clicked goes within arm's reach. Something that only shows information can stand far away. The owner rejected placement that rearranges things automatically, so keep layouts fixed and predictable.

## Documentation rules

These came from the owner directly, and a change is not finished until they are met.

- **`README.md` is for someone who has never done mixed reality.** It explains the ideas, what the app does, how to run, debug, test and extend it, and what each important node is for and how the nodes are wired. It describes only what exists. No status, no decisions, no plans.
- **`docs/DEVELOPMENT_NOTES.md` takes everything else:** status, decisions and why, headset results, findings, ideas, open points.
- **`THIRD_PARTY_NOTICES.md`** lists every borrowed asset or piece of code with its source.
- Update all three in the same change as the code. After editing the README, check that every internal link still points at a heading.
- Write plainly: short sentences, tables for facts, and the reason next to the rule.

## The loop for one change

1. **Check that the project is not open in the Godot editor** before writing files. The editor saves its own copy of open scenes over yours. Tell the owner when it is safe to open the project again, and ask them to close it before the next change.
2. **Branch from `main`.** One branch per change.
3. **Build the change, and extend `tools/smoke_test.gd`** with whatever can be checked without a headset. Stand-ins replace what only a headset provides: see `FakeEntity`, and the trackers the test creates by hand. Run behaviour that involves chance several times.
4. **Run the desktop checks and export.** `godot` stands for a Godot 4.7 editor binary, which may not be on the `PATH`.

   ```bash
   godot --headless --xr-mode off --path . --import
   godot --headless --xr-mode off --path . -s tools/check_project.gd
   godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd
   rm -rf .godot/exported
   godot --headless --xr-mode off --path . --export-debug "Quest" builds/mr_starter.apk
   godot --headless --xr-mode off --path . -s tools/check_export.gd
   ```

5. **Commit and push the branch.** Say in the commit message what changed and why.
6. **Hand the APK to the owner. Do not install or start anything on the headset:** the owner tests every build themselves. Give them the full path of the APK, what changed in plain words, what was verified on the computer and what was not, and a short numbered list of things to look at. Put on that list the things only a person in the headset can judge. Ask them to run `tools/pull_logs.sh` afterwards.
7. **Read the logs before believing the result.** The owner's reports are short ("everything ok"). `logs_from_headset/mr_starter.log` is always the latest session. Compare it with the checklist and say which points the log confirms, which it cannot show, and which were never exercised. More than once a "passed" test had skipped the main point, and once the log exposed a bug nobody had seen.
8. **Record the result in the notes, then merge into `main`** with a fast-forward and push. `main` only ever holds what ran on the headset. If the owner dislikes something, change it and write the decision and its reason into the notes.

## Verify instead of assuming

A desktop check proves that code runs. It says nothing about how something looks, feels or tracks, and a report must say so plainly. Several confident assumptions in this project turned out wrong on the device, so measure where it is possible:

- **What the headset does:** read the pulled logs. Add a log line when a behaviour would otherwise leave no trace.
- **What a plugin does:** read its source at the tag, or list its properties, methods and signals with `ClassDB` from a throw-away script.
- **What goes into the app:** `tools/check_export.gd` compares every scene with its exported form.
- **Layout:** a `Label3D` and a `Control` report their size without drawing, so text fit and panel spacing can be tested.

## Traps already hit

Each is explained in the notes. They are listed here so they are not hit twice.

- **An exported array needs a default of its declared type,** `PackedStringArray([...])` and not `[...]`. Otherwise the value set in a scene is silently dropped when the project is exported, and the app runs with the default.
- **The export reuses converted scenes** from `.godot/exported/` and does not notice a changed script. Delete the folder before exporting.
- **Tracked hands have no buttons.** They grab by closing the hand, which arrives as `grip`. Anything bound to a button needs a controller.
- **The XR Tools pointer needs a controller node on the `aim` pose.** On another pose it applies an offset meant for a palm.
- **The pointer stops at the first collider,** and every piece of the room scan is one. A panel behind a real wall can be seen but not clicked.
- **An XR Tools 2D panel is on layers 1, 21 and 23 by default.** The ball bounces off it and a trigger press places an anchor on it. Reduce it to 23.
- **A room scan stops the XR session and starts a new one.** The anchor manager forgets its anchors when that happens, so they are asked for again at every focus gain.
- **`untrack_anchor()` erases the anchor on the headset,** and its signal fires only then. `load_anchors()` with `erase_unknown_anchors` erases every anchor it was not given.
- **`show_when_tracked` is off by default** on an `XRNode3D`, and switching it on does not hide a node that was never tracked.
- **Axis locks also hold a body that is being carried.** Lift them while an object is held.
- **Depth occlusion hides everything behind a real surface,** including panels placed beyond a wall, and anything lying exactly on a surface flickers.
- **Per-animation settings in a model's import file** make Godot write thousands of lines. Set loop modes in the script instead.

## Reporting to the owner

Lead with what they asked about. Keep it short, in plain words, and say exactly what is verified and where. One checklist per build. When a design choice has a consequence they will notice, such as panels showing through a wall in a small room, say it before they find it.
