// Ciel de la nuit sans fin : dégradé sombre, rares étoiles, lune voilée, nuages lourds qui passent,
// et une brume plus claire derrière le Guetteur (son corps est un modèle : WatcherBody).
shader_type sky;

uniform vec4 top_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 horizon_color : source_color;
uniform vec4 sun_color : source_color;           // lumière de la lune
uniform vec4 cloud_color : source_color;
uniform vec4 cloud_rim : source_color;
uniform vec4 eye_color : source_color;
uniform float sun_size = 0.05;
uniform vec3 body_dir = vec3(0.0, 1.0, 0.0);     // vers la lune
uniform float disc : hint_range(0.0, 1.0) = 1.0;
uniform float halo = 0.16;
uniform float moon = 1.0;
uniform float stars : hint_range(0.0, 1.0) = 1.0;

uniform vec3 watcher_dir = vec3(0.0, 0.1, -1.0); // vers la tête du Guetteur (WatcherBody), devant une brume plus claire
uniform float watcher_rise : hint_range(0.0, 1.0) = 0.3;

vec3 hash3(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash3(i).x, hash3(i + vec2(1.0, 0.0)).x, f.x),
		mix(hash3(i + vec2(0.0, 1.0)).x, hash3(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Étoiles fixes, rares et pâles : une au plus par case.
float star_field(vec3 dir) {
	vec2 p = dir.xz / (dir.y + 0.45) * 26.0;
	vec3 rnd = hash3(floor(p) + 41.0);
	float d = length(fract(p) - 0.5 - (rnd.xy - 0.5) * 0.7);
	float r = mix(0.03, 0.07, rnd.z * rnd.z);
	return (1.0 - smoothstep(r * 0.6, r, d)) * step(0.8, fract(rnd.x * 7.3 + rnd.z * 3.1));
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon_color.rgb, mid_color.rgb, smoothstep(0.0, 0.22, h));
	col = mix(col, top_color.rgb, smoothstep(0.15, 0.8, h));
	col += mid_color.rgb * 0.55 * (1.0 - smoothstep(0.0, 0.7, h));   // jamais de trou noir, même dos à la lune
	if (stars > 0.0 && !AT_CUBEMAP_PASS) {
		col += vec3(0.7, 0.75, 0.8) * star_field(normalize(vec3(EYEDIR.x, h, EYEDIR.z))) * stars * 0.45
			* smoothstep(0.1, 0.35, h);
	}
	// Lune pâle, large halo.
	float a = acos(clamp(dot(EYEDIR, body_dir), -1.0, 1.0));
	col += sun_color.rgb * halo * exp(-a * 3.0);
	float round_body = 1.0 - smoothstep(sun_size, sun_size * 1.08, a);
	col = mix(col, sun_color.rgb * 1.1, round_body * disc);
	if (AT_CUBEMAP_PASS) {
		COLOR = col;
	} else {
		float t = TIME;
		// Brume plus claire derrière le Guetteur : sa masse noire se découpe dessus.
		vec3 off = (EYEDIR - normalize(watcher_dir)) * vec3(1.0, 1.5, 1.0);
		float aura = exp(-dot(off, off) * 9.0) * (0.45 + 0.55 * watcher_rise);
		col = mix(col, horizon_color.rgb * 1.9 + eye_color.rgb * 0.035 * watcher_rise, aura * 0.75);

		// Nuages lourds qui passent devant (et devant la lune), tenus loin de l'horizon.
		vec2 cuv = EYEDIR.xz / (h + 0.1);
		float c = fbm(cuv * 0.33 + vec2(t * 0.006, t * 0.0022));
		float cover = smoothstep(0.38, 0.72, c) * smoothstep(0.02, 0.12, h);
		float moonward = pow(max(dot(EYEDIR, body_dir), 0.0), 10.0);
		vec3 ccol = mix(cloud_color.rgb, cloud_rim.rgb, (1.0 - smoothstep(0.45, 0.6, c)) * 0.5 + moonward * 0.8) + mid_color.rgb * 0.7 * c;
		col = mix(col, ccol, cover * 0.94);

		// Brume au ras de l'horizon.
		col = mix(col, horizon_color.rgb, (1.0 - smoothstep(0.0, 0.05, h)) * 0.55);

		COLOR = col;
	}
}
