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

void fragment() {
	vec4 base_tex = texture(TEXTURE, UV);
	// Fragment COLOR already includes the default sprite texture and tint.
	vec4 result = COLOR;

	if (outline_enabled && outline_width > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
		float a_up = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
		float a_down = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		float a_left = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
		float a_right = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		float neighbor_a = max(max(a_up, a_down), max(a_left, a_right));

		if (eight_way) {
			float a_ul = texture(TEXTURE, UV + vec2(-px.x, -px.y)).a;
			float a_ur = texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
			float a_dl = texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
			float a_dr = texture(TEXTURE, UV + vec2(px.x, px.y)).a;
			float diag_a = max(max(a_ul, a_ur), max(a_dl, a_dr));
			neighbor_a = max(neighbor_a, diag_a);
		}

		float outline_mask = clamp(neighbor_a * (1.0 - step(0.01, base_tex.a)), 0.0, 1.0);
		vec4 out_col = vec4(outline_color.rgb, outline_color.a * COLOR.a * outline_mask);
		result = mix(result, out_col, outline_mask);
	}

	if (rage_amount > 0.0) {
		float t = mod(TIME, 600.0);
		float pulse = 0.5 + 0.5 * sin(t * rage_pulse_speed);
		float rage_mix = clamp(rage_amount * (0.4 + 0.6 * pulse), 0.0, 1.0);
		result.rgb = mix(result.rgb, rage_color.rgb, rage_mix);
	}

	if (flash_amount > 0.0) {
		result.rgb = mix(result.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
	}

	COLOR = result;
}
