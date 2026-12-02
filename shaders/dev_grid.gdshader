shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.22, 0.25, 0.30, 1.0);
uniform vec4 grid_color : source_color = vec4(0.38, 0.42, 0.48, 1.0);
uniform vec4 major_grid_color : source_color = vec4(0.92, 0.56, 0.18, 1.0);
uniform float grid_size = 1.0;
uniform float major_every = 4.0;
uniform float line_width = 0.04;

varying vec3 world_pos;
varying vec3 world_norm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_mask(vec2 coord, float scale, float width) {
	vec2 g = abs(fract(coord / scale - 0.5) - 0.5) / max(fwidth(coord / scale), vec2(0.0001));
	float line = min(g.x, g.y);
	return 1.0 - clamp(line - width * 10.0, 0.0, 1.0);
}

void fragment() {
	vec3 n = abs(world_norm);
	vec2 uv_coord;
	if (n.y > n.x && n.y > n.z) {
		uv_coord = world_pos.xz;
	} else if (n.x > n.z) {
		uv_coord = world_pos.zy;
	} else {
		uv_coord = world_pos.xy;
	}

	float minor = grid_mask(uv_coord, grid_size, line_width);
	float major = grid_mask(uv_coord, grid_size * major_every, line_width * 1.4);

	vec3 col = base_color.rgb;
	col = mix(col, grid_color.rgb, minor * 0.55);
	col = mix(col, major_grid_color.rgb, major * 0.85);

	ALBEDO = col;
	ROUGHNESS = 0.82;
	METALLIC = 0.05;
}
