shader_type spatial;
// World-space metre grid for the example stage. Lines keep a minimum width of
// about one pixel and lose contrast instead of getting thinner, so the grid
// dissolves with distance and never shows moire.

uniform vec3 floor_color : source_color = vec3(0.80, 0.77, 0.72);
uniform vec3 line_color : source_color = vec3(0.60, 0.57, 0.53);
/// The floor turns into this colour. Keep it equal to the horizon colour of the sky.
uniform vec3 backdrop_color : source_color = vec3(0.90, 0.87, 0.82);
uniform float line_width : hint_range(0.0, 0.2) = 0.02;
uniform float major_every = 5.0;
uniform float minor_strength : hint_range(0.0, 1.0) = 0.35;
uniform float major_strength : hint_range(0.0, 1.0) = 0.8;
uniform float fade_start = 22.0;
uniform float fade_end = 60.0;

varying vec3 world_position;
varying vec3 stage_origin;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stage_origin = MODEL_MATRIX[3].xyz;
}

float grid(vec2 uv, float width) {
	vec2 pixel = max(fwidth(uv), vec2(1e-5));
	vec2 drawn = max(vec2(width), pixel);
	vec2 distance_to_line = abs(fract(uv - 0.5) - 0.5);
	vec2 line = 1.0 - smoothstep(drawn * 0.5 - pixel * 0.5, drawn * 0.5 + pixel, distance_to_line);
	line *= clamp(width / drawn, 0.0, 1.0);
	line = mix(line, vec2(width), clamp(pixel * 2.0 - 1.0, 0.0, 1.0));
	return max(line.x, line.y);
}

void fragment() {
	float minor = grid(world_position.xz, line_width) * minor_strength;
	float major = grid(world_position.xz / major_every, line_width * 1.6 / major_every) * major_strength;
	float backdrop = smoothstep(fade_start, fade_end, distance(world_position.xz, stage_origin.xz));
	vec3 surface = mix(floor_color, line_color, max(minor, major));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The sun is added in a second pass and in sRGB space here, which would
	// leave a dark ring in an emissive fade. Show the sky through instead.
	ALBEDO = surface;
	ALPHA = 1.0 - backdrop;
#else
	// Opaque, because ambient occlusion needs the floor in the depth buffer.
	ALBEDO = surface * (1.0 - backdrop);
	EMISSION = backdrop_color * backdrop;
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
