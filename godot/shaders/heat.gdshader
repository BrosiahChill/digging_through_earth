shader_type canvas_item;
// Red haze that closes in from the edges as you overheat.

uniform float heat = 0.0;

void fragment() {
	float edge = length((UV - 0.5) * vec2(1.25, 1.35));
	float pulse = 0.88 + 0.12 * sin(TIME * (3.0 + 6.0 * heat));
	COLOR = vec4(0.95, 0.2, 0.03, smoothstep(0.75 - 0.5 * heat, 1.05 - 0.2 * heat, edge) * (0.25 + 0.6 * heat) * pulse);
}
