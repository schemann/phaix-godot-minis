shader_type spatial;

uniform vec4 color : source_color = vec4(0.03, 0.27, 0.4, 0.85);

void vertex() {
	VERTEX.y += sin(VERTEX.x * 1.5 + TIME * 2.0) * 0.25;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
	ROUGHNESS = 0.05;
}
