// Divslayer original rooted foliage motion, authored 2026-12-23.
shader_type canvas_item;

uniform float wind_strength : hint_range(0.0, 50.0) = 6.0;
uniform float wind_speed : hint_range(0.1, 15.0) = 2.5;
uniform float phase_offset = 0.0;

void vertex() {
	// Canvas UV.y=1 is the base. Quadratic height keeps the root stationary.
	float height_fraction = 1.0 - clamp(UV.y, 0.0, 1.0);
	float sway = sin(TIME * wind_speed + phase_offset + height_fraction * 1.4);
	VERTEX.x += sway * wind_strength * height_fraction * height_fraction;
}
