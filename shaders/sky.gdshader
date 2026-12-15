// Ciel peint : dégradé franc, horizon clair, soleil ou lune avec son halo, étoiles la nuit.
shader_type sky;

uniform vec4 top_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 horizon_color : source_color;
uniform vec4 sun_color : source_color;
uniform float sun_size = 0.045;
uniform vec3 body_dir = vec3(0.0, 1.0, 0.0);  // vers le soleil ou la lune
uniform float disc : hint_range(0.0, 1.0) = 1.0;
uniform float halo = 0.28;
uniform float moon = 0.0;
uniform float stars : hint_range(0.0, 1.0) = 0.0;

vec3 hash3(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Étoiles fixes (pas de scintillement) : une au plus par case, de tailles variées.
float star_field(vec3 dir) {
	vec2 p = dir.xz / (dir.y + 0.45) * 26.0;
	vec3 rnd = hash3(floor(p) + 41.0);
	float d = length(fract(p) - 0.5 - (rnd.xy - 0.5) * 0.7);
	float r = mix(0.035, 0.085, rnd.z * rnd.z);
	return (1.0 - smoothstep(r * 0.6, r, d)) * step(0.62, fract(rnd.x * 7.3 + rnd.z * 3.1));
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon_color.rgb, mid_color.rgb, smoothstep(0.0, 0.2, h));
	col = mix(col, top_color.rgb, smoothstep(0.12, 0.75, h));
	if (stars > 0.0 && !AT_CUBEMAP_PASS) {
		col += vec3(0.8, 0.88, 1.0) * star_field(normalize(vec3(EYEDIR.x, h, EYEDIR.z))) * stars * smoothstep(0.03, 0.25, h);
	}
	float a = acos(clamp(dot(EYEDIR, body_dir), -1.0, 1.0));
	col += sun_color.rgb * halo * exp(-a * 3.2);
	float size = sun_size * mix(1.0, 0.8, moon);
	float round_body = 1.0 - smoothstep(size, size * mix(1.25, 1.08, moon), a);
	col = mix(col, sun_color.rgb * mix(1.9, 1.25, moon), round_body * disc);
	COLOR = col;
}
