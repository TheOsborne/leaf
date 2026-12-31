shader_type canvas_item;
// Smoke in the orb: noise that bends itself twice, so it curls instead of just sliding.
#include "res://noise.gdshaderinc"

uniform float surge : hint_range(0.0, 1.0) = 0.0; // 1 fills the orb, 0 leaves the middle clear for reading
uniform vec4 shadow : source_color = vec4(0.13, 0.23, 0.22, 1.0);
uniform vec4 light : source_color = vec4(0.72, 0.78, 0.68, 1.0);

void fragment() {
	float edge = length(UV * 2.0 - 1.0);
	float drift = TIME * 0.12;
	vec2 at = UV * 2.6;
	vec2 bend = vec2(fbm(at + vec2(0.0, drift)), fbm(at + vec2(5.2, 1.3 - drift)));
	vec2 curl = vec2(fbm(at + bend * 2.2 + vec2(1.7, 9.2 + drift)), fbm(at + bend * 2.2 + vec2(8.3 - drift, 2.8)));
	float puff = fbm(at + curl * 2.4 + vec2(0.0, drift));
	float density = smoothstep(0.32, 0.78, puff + surge * 0.12) * mix(0.75 * smoothstep(0.4, 1.0, edge), 1.0, surge);
	COLOR = vec4(mix(shadow.rgb, light.rgb, smoothstep(0.38, 0.8, puff)), density * (1.0 - smoothstep(0.93, 1.0, edge)));
}
