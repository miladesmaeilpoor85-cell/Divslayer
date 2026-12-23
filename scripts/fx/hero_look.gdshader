// Divslayer original palette renderer, authored for this project 2026-12-23.
shader_type canvas_item;

uniform sampler2D mask_tex : filter_linear;
uniform vec3 mid = vec3(0.72, 0.39, 0.18);
uniform vec3 dark = vec3(0.43, 0.23, 0.11);
uniform vec3 light = vec3(0.88, 0.64, 0.24);
uniform float key = 0.4;
uniform float amount = 1.0;
varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec4 original = texture(TEXTURE, UV);
	vec2 mask_channels = texture(mask_tex, UV).rg;
	// Match the brightness convention used to author the cloth masks.
	float value = dot(original.rgb, vec3(0.299, 0.587, 0.114));
	float pivot = clamp(key, 0.001, 0.999);
	vec3 dye;
	if (value <= pivot) {
		dye = mix(dark, mid, clamp(value / pivot, 0.0, 1.0));
	} else {
		dye = mix(mid, light, clamp((value - pivot) / (1.0 - pivot), 0.0, 1.0));
	}
	// Red marks cloth at full strength; green marks metal at half strength.
	float coverage = clamp(max(mask_channels.r, 0.5 * mask_channels.g) * amount, 0.0, 1.0);
	COLOR = vec4(mix(original.rgb, dye, coverage), original.a) * vcol;
}
