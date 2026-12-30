shader_type sky;
// The original game's painted sky: blue gradient, soft clouds, sun glow.

float hash(vec2 v) {
	vec3 p = fract(vec3(v.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 v) {
	vec2 f = fract(v), i = floor(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 col = mix(vec3(0.74, 0.86, 0.93), vec3(0.087, 0.35, 0.69), sqrt(y));
	vec2 a = EYEDIR.xz * 2.4 / (0.16 + y);
	float n = noise(a) * 0.53 + noise(a * 2.1) * 0.26 + noise(a * 4.4) * 0.135 + noise(a * 8.0) * 0.075;
	col = mix(col, vec3(1.0, 0.985, 0.92), 0.67 * smoothstep(0.52, 0.72, n));
	float sun = pow(max(0.0, dot(EYEDIR, normalize(vec3(-7.0, 10.0, 5.0)))), 18.0);
	COLOR = col + sun * 0.35;
}
