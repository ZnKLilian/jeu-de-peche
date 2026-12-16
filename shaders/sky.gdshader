// Ciel de la nuit sans fin : dégradé sombre, rares étoiles, lune voilée, nuages lourds qui passent,
// et la silhouette colossale qui se dresse derrière les montagnes. Ses mains s'agrippent aux crêtes,
// ses yeux s'ouvrent un à un et suivent le pêcheur (réglages envoyés par SkyWatcher via LightingRig).
shader_type sky;

uniform vec4 top_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 horizon_color : source_color;
uniform vec4 sun_color : source_color;           // lumière de la lune
uniform vec4 cloud_color : source_color;
uniform vec4 cloud_rim : source_color;
uniform vec4 watcher_color : source_color;
uniform vec4 eye_color : source_color;
uniform float sun_size = 0.05;
uniform vec3 body_dir = vec3(0.0, 1.0, 0.0);     // vers la lune
uniform float disc : hint_range(0.0, 1.0) = 1.0;
uniform float halo = 0.16;
uniform float moon = 1.0;
uniform float stars : hint_range(0.0, 1.0) = 1.0;

uniform vec3 watcher_dir = vec3(0.0, 0.0, -1.0); // direction (horizontale) de la silhouette
uniform float watcher_rise : hint_range(0.0, 1.0) = 0.3;   // 0 : tapie derrière la crête, 1 : dressée
uniform float eye_open : hint_range(0.0, 1.0) = 0.6;      // ouverture des paupières
uniform float eye_count = 2.0;                             // yeux ouverts (2 à 8, fractions : en train de s'ouvrir)
uniform vec2 gaze = vec2(0.0, -0.4);                       // où regardent les pupilles (-1 à 1)
uniform float agitation : hint_range(0.0, 1.0) = 0.0;     // tremblement des yeux, pupilles plus fines

// Yeux, du premier ouvert au dernier : position par rapport au centre de la tête, taille.
const vec3 EYES[8] = {
	vec3(-0.031, 0.004, 1.0), vec3(0.031, 0.004, 1.0),
	vec3(0.0, 0.05, 0.72),
	vec3(-0.06, 0.036, 0.6), vec3(0.06, 0.036, 0.6),
	vec3(-0.052, -0.034, 0.46), vec3(0.052, -0.034, 0.46),
	vec3(0.0, 0.088, 0.42)
};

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

float sd_ellipse(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Centre de la tête, en (lacet, hauteur) radians : monte avec `watcher_rise`, se balance lentement.
vec2 head_center(float t) {
	return vec2(sin(t * 0.07) * 0.012, mix(0.09, 0.17, watcher_rise) + sin(t * 0.05 + 1.0) * 0.005);
}

// Distance signée à la silhouette : épaules voûtées, cou, tête, cornes, mains sur les crêtes.
float watcher_sdf(vec2 p, float t) {
	vec2 h = head_center(t);
	float d = sd_ellipse(p - vec2(0.0, h.y - 0.26), vec2(0.62, 0.24));            // épaules
	d = smin(d, sd_ellipse(p - vec2(h.x * 0.5, h.y - 0.09), vec2(0.055, 0.12)), 0.05); // cou
	d = smin(d, sd_ellipse(p - h, vec2(0.082, 0.098)), 0.04);                       // tête
	// Cornes : symétriques, deux segments qui se recourbent.
	vec2 m = vec2(abs(p.x - h.x), p.y - h.y);
	d = min(d, sd_segment(m, vec2(0.05, 0.06), vec2(0.14, 0.15)) - 0.014);
	d = min(d, sd_segment(m, vec2(0.14, 0.15), vec2(0.12, 0.26)) - 0.007);
	d = min(d, sd_segment(m, vec2(0.03, 0.08), vec2(0.06, 0.16)) - 0.006);
	// Mains : longs doigts recourbés posés sur la crête, de part et d'autre.
	float grip = mix(0.0, 0.03, watcher_rise);
	vec2 q = vec2(abs(p.x), p.y);
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		vec2 base = vec2(0.40 + fi * 0.045, -0.03);
		vec2 knuckle = base + vec2(0.012 + fi * 0.004, 0.05 + grip - abs(fi - 1.5) * 0.01);
		vec2 tip = knuckle + vec2(-0.022, -0.018);
		d = min(d, sd_segment(q, base, knuckle) - 0.0085);
		d = min(d, sd_segment(q, knuckle, tip) - 0.005);
	}
	// Bord effiloché, comme de la fumée.
	d += (vnoise(p * 45.0 + vec2(t * 0.08, 0.0)) - 0.5) * 0.007;
	return d;
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon_color.rgb, mid_color.rgb, smoothstep(0.0, 0.22, h));
	col = mix(col, top_color.rgb, smoothstep(0.15, 0.8, h));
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
		// Coordonnées de la silhouette : lacet (positif à droite quand on lui fait face) et hauteur.
		vec2 w = normalize(watcher_dir.xz);
		vec2 e = normalize(EYEDIR.xz + vec2(0.00001, 0.0));
		vec2 right = vec2(-w.y, w.x);
		vec2 p = vec2(atan(dot(e, right), dot(e, w)), asin(clamp(EYEDIR.y, -1.0, 1.0)));

		float d = watcher_sdf(p, t);
		// Halo de brume autour d'elle : la silhouette se découpe sur un ciel un peu plus clair.
		float aura = exp(-max(d, 0.0) / 0.09) * smoothstep(-0.02, 0.08, p.y) * (0.5 + 0.5 * watcher_rise);
		col = mix(col, horizon_color.rgb * 1.9 + eye_color.rgb * 0.035 * watcher_rise, aura * 0.75);
		float body = 1.0 - smoothstep(-0.0025, 0.0025, d);
		// Le bas se perd dans la brume de l'horizon ; un liseré de lune sur le haut.
		vec3 body_col = mix(horizon_color.rgb * 0.7, watcher_color.rgb, smoothstep(-0.02, 0.09, p.y));
		float rim = (1.0 - smoothstep(0.0, 0.01, -d)) * smoothstep(0.06, 0.2, p.y) * 0.22;
		col = mix(col, body_col + sun_color.rgb * rim, body);

		// Nuages lourds qui passent devant (et devant la lune), tenus loin de l'horizon.
		vec2 cuv = EYEDIR.xz / (h + 0.1);
		float c = fbm(cuv * 0.33 + vec2(t * 0.006, t * 0.0022));
		float cover = smoothstep(0.45, 0.8, c) * smoothstep(0.02, 0.12, h);
		float moonward = pow(max(dot(EYEDIR, body_dir), 0.0), 10.0);
		vec3 ccol = mix(cloud_color.rgb, cloud_rim.rgb, (1.0 - smoothstep(0.45, 0.6, c)) * 0.35 + moonward * 0.7);
		col = mix(col, ccol, cover * 0.94);

		// Brume au ras de l'horizon.
		col = mix(col, horizon_color.rgb, (1.0 - smoothstep(0.0, 0.05, h)) * 0.55);

		// Yeux : s'ouvrent un à un, clignent chacun à leur rythme, pupille fendue qui suit le pêcheur.
		vec2 hc = head_center(t);
		vec3 glow = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float fi = float(i);
			float opened = clamp(eye_count - fi, 0.0, 1.0);
			if (opened <= 0.0) {
				continue;
			}
			vec3 rnd = hash3(vec2(fi * 7.1, 3.3));
			float period = mix(4.0, 9.0, rnd.x);
			float blink = smoothstep(0.0, 0.03, abs(fract(t / period + rnd.y) - 0.5));
			float lid = eye_open * opened * blink;
			vec3 eye = EYES[i];
			vec2 shake = vec2(sin(t * 23.0 + fi * 2.1), cos(t * 19.0 + fi * 3.7)) * 0.0011 * agitation;
			vec2 q = p - hc - eye.xy - shake;
			float rx = 0.016 * eye.z;
			float ry = max(0.0085 * eye.z * lid, 0.00001);
			float k = length(q / vec2(rx, ry));
			float inside = 1.0 - smoothstep(0.82, 1.0, k);
			vec2 pq = q - gaze * vec2(rx * 0.45, ry * 0.35);
			float slit_w = mix(0.2, 0.09, agitation);
			float slit = (1.0 - smoothstep(slit_w * 0.6, slit_w, abs(pq.x) / rx)) * step(0.0005, lid);
			vec3 iris = eye_color.rgb * mix(0.9, 2.6, 1.0 - clamp(k, 0.0, 1.0));
			col = mix(col, mix(iris, watcher_color.rgb, slit), inside);
			glow += eye_color.rgb * exp(-length(q) / (0.028 * eye.z)) * lid * (0.22 + 0.25 * agitation);
		}
		col += glow * (1.0 - cover * 0.5);
		COLOR = col;
	}
}
