shader_type canvas_item;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.0, 0.35) = 0.08;
uniform vec4 edge_color : source_color = vec4(1.0, 0.38, 0.06, 1.0);

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV) * COLOR;
	float noise_val = texture(noise_tex, UV).r;
	float cutoff = progress * (1.0 + edge_width + 0.01);
	float alpha_mask = step(cutoff, noise_val);
	float edge_mask = step(cutoff - edge_width, noise_val) * (1.0 - alpha_mask);

	vec3 final_rgb = mix(tex_color.rgb, edge_color.rgb, edge_mask);
	float final_alpha = tex_color.a * max(alpha_mask, edge_mask * edge_color.a);

	COLOR = vec4(final_rgb, final_alpha);
}
