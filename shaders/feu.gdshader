// Flamme douce : une goutte de lumière léchée par un bruit qui monte ; les bords se dissolvent, la pointe se déchire.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.86, 0.5);
uniform vec3 rim : source_color = vec3(1.0, 0.35, 0.12);
uniform float height = 0.85;
uniform float seed = 0.0;

varying float up;
varying vec3 local;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	up = VERTEX.y / height;
	local = VERTEX;
	float t = TIME * 2.6 + seed * 7.0;
	vec2 lick = vec2(noise(vec3(up * 2.6 - t, seed, 1.0)), noise(vec3(up * 2.6 - t, seed, 5.0))) - 0.5;
	VERTEX.xz += lick * height * 0.42 * up * up;
	VERTEX.xz *= 1.0 + 0.22 * (noise(vec3(up * 3.0 - t * 1.3, seed, 9.0)) - 0.5);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float n = noise(vec3(local.xz * 9.0, local.y * 6.0 - TIME * 3.4) + seed) * 0.65 + noise(vec3(local.xz * 21.0, local.y * 13.0 - TIME * 5.2) + seed) * 0.35;
	float body = smoothstep(0.10, 0.75, facing) * smoothstep(1.02, 0.55, up + (n - 0.5) * 0.9) * smoothstep(0.0, 0.08, up);
	vec3 col = mix(rim, core, clamp(facing * 1.3 - up * 0.9 + (n - 0.5) * 0.5, 0.0, 1.0));
	ALBEDO = col * (0.9 + 0.5 * (1.0 - up));
	ALPHA = clamp(body * (0.55 + 0.6 * n), 0.0, 1.0);
}
