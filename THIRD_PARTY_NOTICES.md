# Third-party notices

This template's own scenes, scripts and documentation are under the MIT License in [LICENSE](LICENSE). The components below keep their own licenses.

| Component | Where | License |
|---|---|---|
| Godot XR Tools 4.5.2 | `addons/godot-xr-tools/` | MIT, see `addons/godot-xr-tools/LICENSE`. The hand models have their own terms in `addons/godot-xr-tools/hands/License.md`. |
| Godot OpenXR Vendors 5.2.0 | `addons/godotopenxrvendors/` | MIT, see [licenses/Godot_OpenXR_Vendors_MIT.txt](licenses/Godot_OpenXR_Vendors_MIT.txt). Vendor loaders and SDK parts have separate terms in the `LICENSE*` files inside each vendor folder (`meta/`, `khronos/`, `pico/`, `androidxr/`, `magicleap/`). |
| EHU AR demo by Bastiaan Olij | `openxr_action_map.tres` and the hand and controller setup in `scenes/xr/xr_rig.tscn` | MIT, see [licenses/EHU_AR_Demo_MIT.txt](licenses/EHU_AR_Demo_MIT.txt) |
| Godot plushie character: model, textures and animations | `assets/models/plushie/`, from the EHU AR demo by Bastiaan Olij. The textures are scaled down to 1024 x 1024 and the material is simplified for the Mobile renderer. | MIT, see [licenses/EHU_AR_Demo_MIT.txt](licenses/EHU_AR_Demo_MIT.txt) |
| Wireframe shader | `assets/shaders/wireframe.gdshader`, from https://godotshaders.com/shader/wireframe-shader-godot-4-0/ by way of the EHU AR demo | CC0 |
| Meta Scene Sample (Godot OpenXR Vendors) | The controller model and hint layout in `scenes/xr/xr_rig.tscn`, the room capture flow and mesh handling in `scripts/scene_capture.gd` and `scripts/room_mesh.gd`, and the anchor workflow in `scripts/anchor_placer.gd` and `scripts/anchor_persistence.gd` | MIT, same notice as Godot OpenXR Vendors |
| Quest Room Lab | `assets/shaders/room_grid.gdshader`, the colour palette of the room materials and of the anchors, the anchor token in `blueprints/anchors/anchor_token.tscn`, the cube in `blueprints/props/cube.tscn`, and the renderer settings | MIT, see [licenses/Quest_Room_Lab_MIT.txt](licenses/Quest_Room_Lab_MIT.txt) |

Upstream projects:

- Godot XR Tools: https://github.com/GodotVR/godot-xr-tools
- Godot OpenXR Vendors: https://github.com/GodotVR/godot_openxr_vendors
- EHU AR demo: https://codeberg.org/BastiaanOlij/ehu-ar-demo

The Godot editor, export templates, Android SDK and the Meta headset runtime are not part of this repository and come with their own terms.
