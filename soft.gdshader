shader_type canvas_item;
// A lens blur: puts the forest out of focus behind the king, and softens the shadow he casts.

uniform float blur = 0.006; // radius, in picture widths
uniform float ground = 2.0; // below this height the picture comes back into focus; past 1 it never does

const int SAMPLES = 24;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float radius = blur * (1.0 - smoothstep(ground - 0.12, ground, UV.y));
	vec2 shape = vec2(1.0, TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x);
	vec4 total = vec4(0.0);
	for (int i = 0; i < SAMPLES; i++) {
		float angle = float(i) * 2.39996; // the golden angle spreads the samples evenly over a disc
		total += texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * shape * radius * sqrt((float(i) + 0.5) / float(SAMPLES)));
	}
	COLOR = total / float(SAMPLES) * tint;
}
