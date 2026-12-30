shader_type spatial;
// Lawn on top, layered soil below. Ported from the original game's soil shader.
// Everything is placed by world position, so the dirt stays put while you dig.

uniform sampler2D lawn_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_map : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float depth_offset = 0.0;  // the scene is re-centred deep down, see terrain.gd
uniform float deep_tops[9];
uniform vec3 deep_colors[9];
uniform vec3 dig_center = vec3(0.0);
uniform float dig_radius = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

vec4 detail_at(vec2 uv) {
	return vec4(texture(detail_map, uv).rgb, texture(pebble_map, uv).r);
}

vec4 soil(vec3 p, vec3 w) {
	return detail_at(vec2(p.z + 0.37, -p.y)) * w.x
		+ detail_at(p.xz + vec2(0.23, 0.16)) * w.y
		+ detail_at(vec2(p.x, -p.y)) * w.z;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Angular crystals, one per grid cell. Returns coverage and a facet shade.
vec2 crystals(vec3 p, float amount) {
	vec3 id = hash3(mod(floor(p), 100.0) + vec3(5.0, 13.0, 3.0));
	vec3 q = fract(p) - (0.3 + 0.4 * id);
	q.y += 0.31 * q.x;
	vec3 f = abs(q) * vec3(1.08, 1.27, 1.04);
	float size = (0.2 + 0.2 * id.y) * smoothstep(0.1, 0.6, amount);
	float face = max(max(f.x, max(f.y, f.z)), dot(f, vec3(0.664))) / max(size, 0.001);
	float shade = 0.75 + 0.5 * step(f.x + f.z, f.y * 1.86) * step(0.0, q.y) + 0.25 * step(f.x, f.z);
	return vec2(1.0 - smoothstep(0.88, 1.0, face), shade);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float below = -world_pos.y;
	float depth = max(0.0, depth_offset + below);
	vec3 w = n * n;
	w *= w;
	w /= max(0.00001, w.x + w.y + w.z);
	vec4 details = soil(world_pos * 0.87, w);
	vec4 grit = soil(world_pos * 2.37 + vec3(0.41, 0.0, 0.68), w);
	float coarse = details.g - 0.5;
	float grains = details.r * 0.65 + grit.r * 0.35;

	// Topsoil, clay, subsoil, weathered rock and stone.
	float layer = depth + coarse * 0.116 + (grit.g - 0.5) * 0.033
		+ 0.027 * sin(world_pos.x * 3.6 + world_pos.z * 2.63 + below * 4.99513);
	vec3 col = mix(vec3(0.104, 0.046, 0.021), vec3(0.288, 0.102, 0.046), smoothstep(0.219, 0.274, layer));
	col = mix(col, vec3(0.267, 0.166, 0.096), smoothstep(0.942, 1.035, layer));
	col = mix(col, vec3(0.431, 0.297, 0.161), smoothstep(2.926, 3.06, layer));
	col = mix(col, vec3(0.218, 0.178, 0.156), smoothstep(4.912, 5.09, layer));
	for (int i = 0; i < 9; i++) {
		col = mix(col, deep_colors[i], smoothstep(-1.5, 1.5, depth - deep_tops[i] + 2.0 * coarse));
	}
	float bedrock = smoothstep(55.0, 65.0, depth);
	// These two wave lengths repeat every 400 m, like the textures.
	col *= 0.91 + 0.16 * (0.5 + 0.5 * sin((below + layer - depth) * 61.99934 + 3.7 * coarse)) + 0.49 * coarse;
	float stones = mix(grit.a * 0.65, max(details.a, grit.a * 0.4), smoothstep(0.45, 3.0, layer));
	col = mix(col, vec3(0.234, 0.192, 0.15) + grit.g * 0.116, stones * mix(0.82, 0.25, bedrock));
	col *= max(0.23, 0.11 + grains * 1.78);
	float roots = details.b * (1.0 - smoothstep(0.162, 0.39, depth));
	col = mix(col, vec3(0.422, 0.227, 0.096) * (0.5 + grains), roots);

	// Vertex colour holds the vein's mineral, premultiplied by how much there is.
	float vein = COLOR.a;
	float mineral = 0.0;
	if (vein > 0.02) {
		vec3 tint = pow(COLOR.rgb / vein, vec3(2.2));
		vec2 big = crystals(world_pos * 7.0, vein);
		vec2 small = crystals(world_pos * 17.0 + 3.7, vein);
		mineral = max(big.x, small.x);
		col = mix(col, tint * (0.25 + grains * 0.6), 0.45 * smoothstep(0.1, 0.8, vein));
		col = mix(col, tint * mix(small.y, big.y, big.x), mineral);
	}

	// Quartzite: pale and glassy. Dolerite: near black, with cracks that glow
	// brighter towards the gap.
	float quartzite = smoothstep(0.35, 0.65, UV.x);
	col = mix(col, vec3(0.60, 0.55, 0.50) * (0.55 + 0.75 * grains + 0.5 * coarse), quartzite);
	float dolerite = smoothstep(0.35, 0.65, UV.y);
	col = mix(col, vec3(0.022, 0.028, 0.036) * (0.5 + grains), dolerite);
	vec3 cp = world_pos * 1.9 + 0.35 * vec3(coarse, grit.g, -coarse);
	vec3 cell = floor(cp);
	float near1 = 9.0;
	float near2 = 9.0;
	if (dolerite > 0.0) {
		for (int i = 0; i < 27; i++) {
			vec3 o = vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
			vec3 q = cell + o + 0.15 + 0.7 * hash3(mod(cell + o, 100.0) + 7.0) - cp;
			float d2 = dot(q, q);
			near2 = min(near2, max(near1, d2));
			near1 = min(near1, d2);
		}
	}
	float crack = (1.0 - smoothstep(0.02, 0.10, sqrt(near2) - sqrt(near1))) * dolerite;

	// Ragged turf along the lip of the hole.
	float cover = smoothstep(0.015, 0.05, depth + 0.05 * coarse + 0.03 * (grains - 0.55));
	ALBEDO = mix(texture(lawn_map, world_pos.xz * 0.5).rgb, col, cover);
	// Rock near the mantle is hot enough to glow faintly.
	EMISSION = vec3(0.30, 0.035, 0.004) * smoothstep(24000.0, 35000.0, depth) * (0.35 + 0.65 * grains);

	EMISSION += vec3(1.0, 0.30, 0.04) * crack * (0.03 + 1.9 * UV2.x * UV2.x * UV2.x);

	// The circle shows where the next scoop will cut.
	float gap = abs(distance(world_pos, dig_center) - dig_radius);
	float line = max(0.011, fwidth(gap));
	float circle = (1.0 - smoothstep(line * 0.6, line * 1.4, gap)) * step(0.01, dig_radius) * 0.85;
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.73, 0.3), circle);
	EMISSION += vec3(1.0, 0.73, 0.3) * circle * 0.55;
	float shine = max(mineral, max(0.75 * quartzite, 0.8 * dolerite)) * cover;
	ROUGHNESS = mix(1.0, 0.36, shine);
	SPECULAR = mix(0.1, 0.5, shine);

	float height = cover * (0.0032 * grains + 0.003 * stones + 0.002 * roots + 0.005 * mineral);
	vec3 along = dFdx(VERTEX);
	vec3 across = dFdy(VERTEX);
	vec3 r1 = cross(across, NORMAL);
	vec3 r2 = cross(NORMAL, along);
	float det = dot(along, r1);
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(NORMAL - grad / max(max(1e-10, abs(det)), length(grad) * 1.52));

	// Skylight fades as you go down.
	AO = 0.2 + 0.8 * exp(-1.1 * depth);
	AO_LIGHT_AFFECT = 0.0;
}
