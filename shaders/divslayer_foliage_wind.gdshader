shader_type canvas_item;

uniform float wind_strength : hint_range(0.0, 50.0) = 6.0;
uniform float wind_speed : hint_range(0.1, 15.0) = 2.5;
uniform float phase_offset = 0.0;

void vertex() {
	float t = mod(TIME, 600.0);
	float anchor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(t * wind_speed + phase_offset + VERTEX.y * 0.02);
	VERTEX.x += sway * wind_strength * anchor * anchor;
}
