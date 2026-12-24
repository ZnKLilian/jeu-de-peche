// Petit matériel lisse (canne, moulinet, bouchon, hameçons, bourriche, offrande, cordages) : la forme vient de SmoothMesh,
// la matière est dessinée ici d'après un numéro posé dans l'alpha des sommets (SmoothMesh.Matter).
// UV en mètres : x autour de la pièce, y le long. Le relief est tiré de la hauteur de la matière, sans texture.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wear = 0.5;           // usure : éclats de peinture, rouille, terre
uniform vec3 rust : source_color = vec3(0.32, 0.16, 0.08);
uniform vec3 grime : source_color = vec3(0.16, 0.13, 0.10);

varying vec3 tint;
varying vec3 spot;
varying float kind;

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

// Motif régulier qui s'efface quand il devient plus fin qu'un pixel.
float stripes(float x, float size) {
	float s = x / size;
	return 0.5 + (0.5 * cos(s * TAU)) * (1.0 - smoothstep(0.25, 0.6, fwidth(s)));
}

void vertex() {
	tint = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	spot = VERTEX;
	kind = COLOR.a * 16.0;
}

void fragment() {
	int k = int(kind + 0.5);
	vec3 col = tint;
	float rough = 0.6;
	float metal = 0.0;
	float spec = 0.4;
	float h = 0.0;                                          // hauteur de la matière, en mètres
	vec3 back = vec3(0.0);
	float large = noise(spot * 38.0);
	float fine = noise(spot * 420.0);
	if (k == 0) {                                           // peinture laquée, écaillée par l'usage
		float chip = smoothstep(0.66, 0.70, noise(spot * 95.0) * 0.6 + large * 0.4 + (wear - 0.5) * 0.25);
		col = mix(tint * (0.90 + 0.18 * large), mix(tint * 0.35, vec3(0.30, 0.21, 0.13), 0.6), chip);
		rough = mix(0.24 + 0.12 * fine, 0.8, chip);
		spec = 0.55;
		h = -0.0006 * chip;
	} else if (k == 1) {                                    // liège
		float pit = smoothstep(0.62, 0.80, noise(spot * 260.0));
		float vein = smoothstep(0.60, 0.75, noise(spot * vec3(170.0, 420.0, 170.0)));
		col = tint * (0.78 + 0.34 * noise(spot * 130.0) + 0.10 * fine);
		col = mix(col, tint * vec3(0.34, 0.26, 0.20), max(pit * 0.8, vein * 0.28));
		col = mix(col, grime, 0.35 * smoothstep(0.45, 0.8, large) * wear);
		rough = 0.88;
		spec = 0.2;
		h = -0.0010 * pit;
	} else if (k == 2) {                                    // métal brossé et piqué
		float line = noise(vec3(spot.y * 3000.0, large * 4.0, 1.0));
		float bad = smoothstep(0.58, 0.78, noise(spot * 120.0) * 0.55 + large * 0.45 + (wear - 0.5) * 0.3);
		col = mix(tint * (0.86 + 0.22 * line), rust * (0.7 + 0.6 * fine), bad * 0.75);
		metal = 0.85 * (1.0 - bad);
		rough = mix(0.28 + 0.14 * line, 0.85, bad);
		spec = 0.5;
		h = 0.0002 * bad * fine;
	} else if (k == 3) {                                    // fil enroulé, spires serrées sous le vernis
		float turn = stripes(UV.y + UV.x * 0.02, 0.0016);
		col = tint * (0.55 + 0.6 * turn) * (0.9 + 0.2 * large);
		rough = 0.35;
		spec = 0.5;
		h = 0.0006 * turn;
	} else if (k == 4) {                                    // bois
		float ring = noise(vec3(UV.x * 160.0 + large * 2.0, UV.y * 9.0, 2.0));
		float fibre = noise(vec3(UV.x * 900.0, UV.y * 26.0, 5.0));
		float crack = smoothstep(0.72, 0.80, noise(vec3(UV.x * 230.0, UV.y * 6.0, 9.0)));
		col = tint * (0.62 + 0.42 * ring + 0.22 * fibre);
		col = mix(col, tint * 0.22, crack * 0.8);
		rough = 0.82;
		spec = 0.2;
		h = 0.0012 * ring + 0.0005 * fibre - 0.0020 * crack;
	} else if (k == 5) {                                    // osier : brins tordus, chacun sa teinte
		float strand = hash(vec3(floor(UV.y * 7.0), floor(tint.r * 90.0), 3.0));
		float twist = stripes(UV.y * 0.45 + UV.x, 0.0070);
		col = tint * (0.60 + 0.30 * noise(vec3(UV.x * 300.0, UV.y * 30.0, strand * 9.0)) + 0.24 * twist + 0.14 * strand);
		col = mix(col, grime, 0.30 * smoothstep(0.4, 0.8, large));
		rough = 0.72;
		spec = 0.3;
		h = 0.0008 * twist;
	} else if (k == 6) {                                    // cire
		col = tint * (0.86 + 0.2 * large);
		rough = 0.36 + 0.2 * fine;
		back = tint * 0.45;
		h = 0.0012 * large;
	} else if (k == 7) {                                    // corde : trois torons
		float lay = stripes(UV.y - UV.x * 1.1, 0.030);
		float hair = noise(vec3(UV.x * 900.0, (UV.y + UV.x) * 160.0, 4.0));
		col = tint * (0.40 + 0.50 * lay + 0.28 * hair);
		rough = 0.92;
		spec = 0.1;
		h = 0.0045 * lay + 0.0008 * hair;
	} else if (k == 8) {                                    // peau de poisson, petites écailles
		vec2 q = vec2(UV.y / 0.0075, UV.x / 0.0085);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float d = length(fract(q) - vec2(0.35, 0.5));
		float scale = 1.0 - smoothstep(0.30, 0.62, d);
		col = tint * (0.62 + 0.45 * scale + 0.15 * large);
		rough = 0.30;
		metal = 0.35;
		h = 0.0006 * scale;
	} else if (k == 9) {                                    // feuille, plume, nageoire
		float rib = stripes(UV.x + abs(UV.y) * 0.35, 0.0050);
		col = tint * (0.70 + 0.35 * rib + 0.12 * large);
		rough = 0.6;
		back = tint * 0.6;
		h = 0.0004 * rib;
	} else if (k == 10) {                                   // os
		float crack = smoothstep(0.70, 0.78, noise(vec3(UV.x * 260.0, UV.y * 40.0, 6.0)));
		col = mix(tint * (0.78 + 0.28 * large), tint * 0.35, crack * 0.7);
		rough = 0.55;
		h = -0.0006 * crack;
	} else {                                                // chair (ver), mie : mat et bosselé
		col = tint * (0.70 + 0.30 * large + 0.22 * fine);
		rough = 0.5;
		back = tint * 0.3;
		h = 0.0015 * noise(spot * 300.0);
	}
	// Relief : pente de la hauteur dans le plan de l'écran, ramenée sur la surface.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - clamp(slope, vec3(-abs(det)), vec3(abs(det))));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	BACKLIGHT = back;
}
