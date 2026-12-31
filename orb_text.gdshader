shader_type canvas_item;
// Text that condenses out of the smoke in patches, wavering until it settles.
#include "res://noise.gdshaderinc"

uniform float reveal : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	VERTEX += vec2(sin(TIME * 2.0 + VERTEX.y * 0.05), cos(TIME * 1.7 + VERTEX.x * 0.04)) * (1.5 + 14.0 * (1.0 - reveal));
}

void fragment() {
	float cloud = fbm(SCREEN_UV * 14.0);
	COLOR.a *= smoothstep(cloud - 0.2, cloud + 0.2, reveal * 1.4 - 0.2);
}
