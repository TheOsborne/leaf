shader_type canvas_item;
// Light on a painted cutout: bright near `pool`, dim far from it, with a lit top edge.

uniform vec2 pool = vec2(0.5, 0.3);
uniform float reach = 0.8;
uniform float dim = 0.6;
uniform float bright = 1.15;
uniform vec4 rim : source_color = vec4(1.0, 0.86, 0.55, 0.0); // alpha is its strength
uniform vec2 spot = vec2(0.5); // the god your hand is on
uniform float spot_power = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 shape = vec2(1.0, TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y);
	float light = mix(bright, dim, smoothstep(0.0, reach, length((UV - pool) * shape)));
	light += spot_power * (1.0 - smoothstep(0.04, 0.2, length((UV - spot) * shape)));
	float open = 0.0; // how much empty space is just above this pixel
	for (int i = 1; i <= 4; i++) {
		open += 0.25 * (1.0 - texture(TEXTURE, UV - vec2(0.0, 0.003 * float(i))).a);
	}
	COLOR.rgb = COLOR.rgb * light + rim.rgb * tint.rgb * open * rim.a;
}
