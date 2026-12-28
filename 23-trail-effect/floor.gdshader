shader_type spatial;
// Scenery, not part of the lesson: a dark floor with a faint grid of one metre that fades into the background with the distance.

const vec3 BACKGROUND = vec3(0.0014, 0.0017, 0.0031); // the WorldEnvironment's background colour, in linear light

void fragment() {
	vec2 metres = (UV - 0.5) * 60.0;
	vec2 to_line = abs(fract(metres - 0.5) - 0.5) / fwidth(metres);
	float cell = max(fwidth(metres.x), fwidth(metres.y));
	float line = (1.0 - min(min(to_line.x, to_line.y), 1.0)) * (1.0 - smoothstep(0.08, 0.3, cell));
	float fade = 1.0 - smoothstep(5.0, 17.0, length(metres));
	ALBEDO = mix(vec3(0.02, 0.025, 0.045), vec3(0.12, 0.15, 0.26), line) * fade;
	EMISSION = BACKGROUND * (1.0 - fade);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
}
