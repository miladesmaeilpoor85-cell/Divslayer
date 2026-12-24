// Divslayer original ember dissolve, authored for the project 2026-12-23.
shader_type canvas_item;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.0, 0.35) = 0.08;
uniform vec4 edge_color : source_color = vec4(1.0, 0.38, 0.06, 1.0);
varying vec4 sprite_modulation;

void vertex() {
	sprite_modulation = COLOR;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	vec3 rgb = pixel.rgb;
	float opacity = pixel.a;
	if (progress >= 1.0) {
		opacity = 0.0;
	} else if (progress > 0.0) {
		float grain = texture(noise_tex, UV).r;
		float surviving = step(progress, grain);
		float ember = 0.0;
		if (edge_width > 0.0) {
			ember = surviving * (1.0 - smoothstep(progress, progress + edge_width, grain));
		}
		rgb = mix(rgb, edge_color.rgb, ember * edge_color.a);
		opacity *= surviving;
	}
	COLOR = vec4(rgb, opacity) * sprite_modulation;
}
