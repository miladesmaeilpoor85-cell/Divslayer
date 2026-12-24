// Divslayer original splat-map terrain compositor, authored 2026-12-23.
shader_type canvas_item;

uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D tex_base : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_r : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_g : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 map_size = vec2(1000.0, 800.0);
uniform vec4 units = vec4(340.0);
uniform vec3 use = vec3(1.0);
uniform vec3 edges = vec3(0.18, 0.18, 0.34);
uniform float rough = 0.32;
uniform float macro = 0.10;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform vec4 gains = vec4(1.0);
uniform bool cheap = false;
varying vec2 wpos;

void vertex() {
	// Logical map pixels, including the painted apron outside the boundary.
	wpos = VERTEX;
}

vec3 painted_tile(sampler2D image, vec2 pos, float scale, float gain, float variation) {
	vec2 uv = pos / max(scale, 1.0);
	vec3 first = texture(image, uv).rgb;
	if (cheap) {
		return first * gain;
	}
	// A second, quarter-turned tile phase breaks the regular repetition.
	// Slow noise chooses between the two without a per-tile discontinuity.
	vec2 turned = vec2(-uv.y, uv.x) + vec2(0.37, 0.61);
	vec3 second = texture(image, turned).rgb;
	return mix(first, second, variation) * gain;
}

float painted_weight(float mask, float softness, float disturbance) {
	// Preserve fully painted and untouched texels. Noise can disturb only
	// the transition band, never fabricate a path on a zero mask.
	float middle = 4.0 * mask * (1.0 - mask);
	float displaced = clamp(mask + disturbance * middle, 0.0, 1.0);
	float half_width = clamp(softness, 0.002, 0.98) * 0.5;
	return smoothstep(0.5 - half_width, 0.5 + half_width, displaced);
}

void fragment() {
	vec2 map_uv = clamp(wpos / max(map_size, vec2(1.0)), vec2(0.0), vec2(1.0));
	vec3 mask = texture(splat, map_uv).rgb;
	float grain = texture(noise, wpos / 124.0).r;
	float broad = texture(noise, wpos / 710.0).r;
	float disturbance = (grain - 0.5) * rough;
	vec3 blend;
	blend.r = painted_weight(mask.r, edges.r, disturbance) * clamp(use.r, 0.0, 1.0);
	blend.g = painted_weight(mask.g, edges.g, disturbance) * clamp(use.g, 0.0, 1.0);
	blend.b = painted_weight(mask.b, edges.b, disturbance) * clamp(use.b, 0.0, 1.0);
	float base_weight = max(0.0, 1.0 - blend.r - blend.g - blend.b);
	float total = max(0.001, base_weight + blend.r + blend.g + blend.b);
	float variation = smoothstep(0.18, 0.82, broad);
	vec3 ground = painted_tile(tex_base, wpos, units.x, gains.x, variation) * base_weight;
	if (blend.r > 0.0) {
		ground += painted_tile(tex_r, wpos, units.y, gains.y, variation) * blend.r;
	}
	if (blend.g > 0.0) {
		ground += painted_tile(tex_g, wpos, units.z, gains.z, variation) * blend.g;
	}
	if (blend.b > 0.0) {
		ground += painted_tile(tex_b, wpos, units.w, gains.w, variation) * blend.b;
	}
	ground = (ground / total) * tint * (1.0 + (broad - 0.5) * macro);
	float luminance = dot(ground, vec3(0.299, 0.587, 0.114));
	ground = mix(vec3(luminance), ground, clamp(sat, 0.0, 1.0));
	COLOR = vec4(clamp(ground, vec3(0.0), vec3(1.0)), 1.0) * COLOR;
}
