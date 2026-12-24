// Divslayer original hit, rage, and optional outline compositor, 2026-12-23.
shader_type canvas_item;

uniform bool outline_enabled = false;
uniform bool eight_way = false;
uniform float outline_width : hint_range(0.0, 10.0) = 1.0;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rage_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rage_color : source_color = vec4(0.95, 0.15, 0.15, 1.0);
uniform float rage_pulse_speed : hint_range(0.1, 20.0) = 6.0;
varying vec4 sprite_modulation;

void vertex() {
	sprite_modulation = COLOR;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float pulse = 0.5 + 0.5 * sin(TIME * rage_pulse_speed);
	float rage = clamp(rage_amount, 0.0, 1.0) * (0.25 + 0.45 * pulse) * rage_color.a;
	vec3 rgb = mix(pixel.rgb, rage_color.rgb, rage);
	// The immediate strike flash takes precedence over the slower pulse.
	rgb = mix(rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0) * flash_color.a);
	float opacity = pixel.a;
	if (outline_enabled && outline_width > 0.0 && pixel.a < 1.0) {
		vec2 offset = TEXTURE_PIXEL_SIZE * outline_width;
		float neighbour = 0.0;
		vec2 sample_uv;
		sample_uv = UV + vec2(offset.x, 0.0);
		if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
			neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
		}
		sample_uv = UV - vec2(offset.x, 0.0);
		if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
			neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
		}
		sample_uv = UV + vec2(0.0, offset.y);
		if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
			neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
		}
		sample_uv = UV - vec2(0.0, offset.y);
		if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
			neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
		}
		if (eight_way) {
			vec2 diagonal = offset * 0.70710678;
			sample_uv = UV + diagonal;
			if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
				neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
			}
			sample_uv = UV - diagonal;
			if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
				neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
			}
			sample_uv = UV + vec2(diagonal.x, -diagonal.y);
			if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
				neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
			}
			sample_uv = UV + vec2(-diagonal.x, diagonal.y);
			if (sample_uv.x >= 0.0 && sample_uv.x <= 1.0 && sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
				neighbour = max(neighbour, texture(TEXTURE, sample_uv).a);
			}
		}
		// Straight-alpha compositing: outline lies behind the source sprite,
		// never alters an opaque pixel, and adds opacity only outside it.
		float outline_alpha = neighbour * clamp(outline_color.a, 0.0, 1.0) * (1.0 - opacity);
		float composite_alpha = opacity + outline_alpha;
		if (composite_alpha > 0.00001) {
			rgb = (rgb * opacity + outline_color.rgb * outline_alpha) / composite_alpha;
			opacity = composite_alpha;
		}
	}
	COLOR = vec4(rgb, opacity) * sprite_modulation;
}
