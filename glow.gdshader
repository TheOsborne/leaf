shader_type canvas_item;
render_mode blend_add;
// A pool of light in the mist. It breathes slowly and the mist drifts through it.
#include "res://noise.gdshaderinc"

uniform vec4 light : source_color = vec4(1.0, 0.86, 0.6, 0.3);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float near = 1.0 - smoothstep(0.0, 1.0, length(UV * 2.0 - 1.0));
	float mist = fbm(UV * vec2(5.0, 3.0) + vec2(TIME * 0.06, TIME * -0.02));
	COLOR = vec4(light.rgb, light.a * near * mix(0.5, 1.3, mist) * (0.92 + 0.08 * sin(TIME * 0.9))) * tint;
}
