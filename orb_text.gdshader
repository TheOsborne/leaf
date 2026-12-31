shader_type canvas_item;
// The gods' words: soft, glowing and never quite still. Works on a picture of the text (OrbView),
// so it can blur and bend whole words. That picture is small on purpose: it blurs smoothly. Patches drift in and out of focus, but stay readable.
#include "res://noise.gdshaderinc"

uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform vec4 words : source_color = vec4(0.96, 0.93, 0.82, 1.0);
uniform vec4 glow : source_color = vec4(0.55, 0.72, 0.66, 1.0);

void fragment() {
	float hidden = 1.0 - reveal;
	vec2 sway = vec2(fbm(UV * 3.0 + vec2(0.0, TIME * 0.22)), fbm(UV * 3.0 + vec2(7.0, -TIME * 0.19))) - 0.5;
	vec2 at = UV + sway * (0.035 + 0.2 * hidden);

	float haze = smoothstep(0.35, 0.7, fbm(UV * 2.2 + vec2(TIME * 0.16, 4.0)));
	float softness = mix(0.003, 0.0095, haze) + 0.03 * hidden;
	// Both blurs sample a filled disc in a sunflower pattern, which hides the individual samples.
	float core = 0.0;
	for (int i = 0; i < 24; i++) {
		float turn = float(i) * 2.4;
		core += texture(TEXTURE, at + vec2(cos(turn), sin(turn)) * sqrt(float(i) / 24.0) * softness * 1.3).a;
	}
	core /= 24.0;

	float halo = 0.0;
	for (int i = 0; i < 48; i++) {
		float turn = float(i) * 2.4;
		float out_by = float(i) / 48.0;
		halo += texture(TEXTURE, at + vec2(cos(turn), sin(turn)) * sqrt(out_by) * 0.04).a * exp(-2.5 * out_by);
	}
	halo /= 17.6;

	// A faint second image that wanders around the first, like seeing double.
	float ghost = texture(TEXTURE, at + vec2(sin(TIME * 0.7), cos(TIME * 0.5)) * 0.016).a * 0.22;

	float cloud = fbm(UV * 5.0);
	float seen = smoothstep(cloud - 0.2, cloud + 0.2, reveal * 1.4 - 0.2);
	COLOR = vec4(mix(glow.rgb, words.rgb, clamp(core * 1.3, 0.0, 1.0)), clamp(core * 1.1 + ghost + halo * 0.9, 0.0, 1.0) * seen);
}
