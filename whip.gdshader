shader_type canvas_item;
// The whip pan: streaks the picture sideways by how fast the view is turning, and bends it
// like a turning head would see it, so it doesn't look like flat cards sliding past.
#include "res://noise.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float smear = 0.0; // streak length, in screen widths
uniform float bend = 0.0;

const int SAMPLES = 28;

void fragment() {
	vec2 at = SCREEN_UV;
	float side = at.x * 2.0 - 1.0;
	at.y = 0.5 + (at.y - 0.5) * (1.0 - bend * side * side);
	float jitter = hash(FRAGCOORD.xy); // turns banding into fine grain
	vec3 total = vec3(0.0);
	for (int i = 0; i < SAMPLES; i++) {
		float along = (float(i) + jitter) / float(SAMPLES) - 0.5;
		total += texture(screen, vec2(at.x + along * smear, at.y)).rgb;
	}
	COLOR = vec4(total / float(SAMPLES), 1.0);
}
