// Tinted grid overlay for detected room surfaces.
// From Quest Room Lab (MIT, see licenses/Quest_Room_Lab_MIT.txt).

shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

// A light diagnostic overlay. Coordinates stay in the entity's local space;
// the XRAnchor3D supplied by the scene manager owns world placement.
uniform vec4 surface_color : source_color = vec4(0.38, 0.84, 0.89, 1.0);
uniform float grid_spacing : hint_range(0.05, 1.0) = 0.25;
uniform float fill_opacity : hint_range(0.0, 0.5) = 0.035;
uniform float grid_opacity : hint_range(0.0, 0.8) = 0.19;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(local_normal));
	vec2 coordinates = local_position.xy;
	if (n.x > n.y && n.x > n.z) {
		coordinates = local_position.yz;
	} else if (n.y > n.z) {
		coordinates = local_position.xz;
	}
	vec2 cells = coordinates / max(grid_spacing, 0.001);
	vec2 footprint = max(fwidth(cells), vec2(0.0001));
	vec2 edge_distance = abs(fract(cells - 0.5) - 0.5) / footprint;
	float line = 1.0 - min(min(edge_distance.x, edge_distance.y), 1.0);
	ALBEDO = surface_color.rgb;
	ALPHA = mix(fill_opacity, grid_opacity, line) * surface_color.a;
}
