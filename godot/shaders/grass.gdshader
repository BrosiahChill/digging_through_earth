shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Blades sway slightly at the tip. Vertex colour carries tint and root shading.

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.7 + base.x * 1.3 + base.z * 0.9) + 0.5 * sin(TIME * 3.1 + base.x * 4.0);
	VERTEX.x += sway * 0.12 * VERTEX.y;
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	// Light both sides of a blade as if it faced up.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
