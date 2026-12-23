// Divslayer original procedural wind indicator, authored 2026-12-23.
shader_type canvas_item;

uniform vec2 wind_dir = vec2(1.0, 0.12);
uniform float wind_speed : hint_range(0.0, 12.0) = 2.4;
uniform float wind_alpha : hint_range(0.0, 1.0) = 0.26;
uniform vec4 streak_color : source_color = vec4(0.74, 0.84, 0.92, 1.0);
uniform float streak_density : hint_range(4.0, 32.0) = 14.0;

void fragment() {
	// Project each pixel along and across the actual physics wind vector.
	vec2 forward = length(wind_dir) > 0.0001 ? normalize(wind_dir) : vec2(1.0, 0.0);
	vec2 across = vec2(-forward.y, forward.x);
	vec2 centered = UV - vec2(0.5);
	float lane_coord = dot(centered, across) * max(streak_density, 1.0);
	float lane = floor(lane_coord);
	// Incommensurate lane phases give a deterministic stagger without
	// textures, stochastic per-frame changes, or a borrowed hash routine.
	float phase = fract(lane * 0.61803398875);
	float longitudinal = dot(centered, forward) * 3.2;
	float cycle = fract(longitudinal + phase - TIME * wind_speed * 0.42);
	float length_fraction = 0.18 + 0.16 * fract(phase * 2.0);
	float stroke = smoothstep(0.02, 0.08, cycle) * (1.0 - smoothstep(length_fraction, length_fraction + 0.07, cycle));
	float transverse = abs(fract(lane_coord) - 0.5);
	float thickness = 1.0 - smoothstep(0.045, 0.18, transverse);
	float edge_distance = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float fade = smoothstep(0.0, 0.025, edge_distance);
	float alpha = clamp(wind_alpha, 0.0, 1.0) * streak_color.a * stroke * thickness * fade;
	COLOR = vec4(streak_color.rgb, alpha) * COLOR;
}
