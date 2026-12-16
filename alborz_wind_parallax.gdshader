shader_type canvas_item;
// Lightweight 1-draw-call Alborz wind & snow-streak shader for Godot 4 GL Compatibility (mobile).
// Zero fragment loops; driven by Tween uniforms from scripts/fx/wind_visual.gd.

uniform vec2 wind_dir = vec2(1.0, 0.12);
uniform float wind_speed : hint_range(0.0, 12.0) = 2.4;
uniform float wind_alpha : hint_range(0.0, 1.0) = 0.26;
uniform vec4 streak_color : source_color = vec4(0.74, 0.84, 0.92, 1.0);
uniform float streak_density : hint_range(4.0, 32.0) = 14.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wind_layer(vec2 uv, float scale_x, float scale_y, float speed_mul, float seed) {
	vec2 dir = normalize(wind_dir + vec2(0.0001, 0.0));
	vec2 flow_uv = uv - dir * (TIME * wind_speed * speed_mul);
	vec2 cell = vec2(flow_uv.x * scale_x, flow_uv.y * scale_y);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	float rnd = hash12(id + seed);
	float visible = step(0.68, rnd);
	float y_band = smoothstep(0.42, 0.50, f.y) * (1.0 - smoothstep(0.50, 0.58, f.y));
	float x_streak = smoothstep(0.05, 0.30, f.x) * (1.0 - smoothstep(0.55, 0.95, f.x));
	return visible * y_band * x_streak;
}

void fragment() {
	float l1 = wind_layer(UV, streak_density * 0.45, streak_density * 1.4, 1.0, 1.7);
	float l2 = wind_layer(UV + vec2(0.37, 0.19), streak_density * 0.75, streak_density * 2.1, 1.45, 7.3) * 0.65;
	float mask = clamp(l1 + l2, 0.0, 1.0);
	COLOR = vec4(streak_color.rgb, mask * wind_alpha * streak_color.a);
}
