shader_type spatial;

uniform vec4 color : source_color = vec4(0.03, 0.27, 0.4, 0.85);
uniform sampler2D waves : hint_normal;
uniform float speed = 0.1;

void fragment() {
	float shift = TIME * speed;
	vec3 wide = texture(waves, UV * 24.0 + shift).rgb;
	vec3 fine = texture(waves, UV * 40.0 - shift).rgb;
	NORMAL_MAP = mix(wide, fine, 0.5);
	ALBEDO = color.rgb;
	ALPHA = color.a;
	ROUGHNESS = 0.05;
}
