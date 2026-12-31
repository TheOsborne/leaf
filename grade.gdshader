shader_type canvas_item;
// The last pass over the whole picture: bright paint glows, shadows go cool, corners go dark.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float bloom = 0.4;
uniform float vignette = 0.6;

void fragment() {
	vec3 color = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 haze = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		vec2 off = vec2(cos(angle), sin(angle)) * SCREEN_PIXEL_SIZE;
		haze += textureLod(screen, SCREEN_UV + off * 8.0, 3.0).rgb + textureLod(screen, SCREEN_UV + off * 26.0, 4.5).rgb;
	}
	color += max(haze / 16.0 - 0.45, 0.0) * bloom;
	color = mix(color, smoothstep(0.0, 1.0, color), 0.25);
	float value = dot(color, vec3(0.3, 0.59, 0.11));
	color *= mix(vec3(0.9, 1.0, 1.06), vec3(1.06, 1.0, 0.92), smoothstep(0.1, 0.7, value));
	color *= 1.0 - vignette * smoothstep(0.45, 1.05, length((SCREEN_UV - 0.5) * vec2(1.5, 1.35)));
	COLOR = vec4(color, 1.0);
}
