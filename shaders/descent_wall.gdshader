shader_type spatial;
// Paroi du gouffre : la matière de sa zone, qui se fond dans la suivante au ras du seuil, selon le relief.
// Sa lumière propre (champignons, moelle, sève, cierges…) bat, court ou s'allume au passage de la ligne.
render_mode cull_back;

uniform sampler2D color_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D color_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seam_y = -1000.0;          // hauteur du seuil vers la zone du dessous
uniform float origin_y = 0.0;            // hauteur de la surface
uniform vec3 glow_a : source_color = vec3(1.0);
uniform vec3 glow_b : source_color = vec3(1.0);
uniform float glow_energy_a = 1.0;
uniform float glow_energy_b = 1.0;
uniform int beat_a = 0;                  // 0 fixe, 1 respire, 2 bat comme un coeur, 3 vacille, 4 s'allume près de la ligne
uniform int beat_b = 0;
uniform float breathe = 0.0;             // la paroi se gonfle (gorge)
uniform float caustics = 0.0;            // reflets de lune, près de la surface
uniform vec3 caustic_color : source_color = vec3(0.6, 0.9, 1.0);
uniform vec3 hook = vec3(0.0);           // lanterne
uniform float haste = 0.0;               // frénésie : tout s'affole

const float TILE = 6.4;

varying vec3 at;
varying vec3 face;


void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float puff = sin(TIME * (1.1 + 2.0 * haste) - at.y * 0.55 + at.z * 0.3);
	VERTEX += NORMAL * breathe * (0.35 + 0.25 * haste) * puff;
}


float beat(int kind, vec3 p) {
	float d = distance(p, hook);
	if (kind == 1) {
		return 0.65 + 0.35 * sin(TIME * 0.9 + p.y * 0.8 + p.x * 0.5);
	}
	if (kind == 2) {   // deux coups, puis un silence ; l'onde descend le long des racines
		float t = fract(TIME * (0.55 + 0.7 * haste) + p.y * 0.045);
		return 0.35 + 1.5 * exp(-pow((t - 0.12) * 14.0, 2.0)) + 1.0 * exp(-pow((t - 0.30) * 12.0, 2.0));
	}
	if (kind == 3) {
		return 0.75 + 0.25 * sin(TIME * 7.0 + p.x * 9.0 + p.y * 5.0) * sin(TIME * 4.3 + p.y * 11.0);
	}
	if (kind == 4) {   // les cierges s'allument quand la ligne approche, et s'éteignent derrière elle
		float lag = fract(sin(dot(floor(p.xy * 1.3), vec2(12.9, 78.2))) * 43758.5);
		return smoothstep(9.0, 3.5, abs(p.y - hook.y + 1.0) + lag * 4.0) * (0.85 + 0.3 * sin(TIME * 9.0 + lag * 40.0));
	}
	return 1.0;
}


float caustic(vec2 p) {
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		p += vec2(sin(p.y * 1.7 + TIME * 0.55 + k * 2.1), cos(p.x * 1.5 - TIME * 0.47 + k * 1.3)) * 0.55;
		a += 1.0 / (0.12 + abs(sin(p.x * 1.4 + k) + cos(p.y * 1.4 - k)));
	}
	return pow(clamp(a * 0.085, 0.0, 1.0), 3.0);
}


// Le dessus et le dessous des saillies sont dépliés à plat, pour que la matière ne s'y étire pas.
vec4 skin(sampler2D t, vec2 uv, float flat_part) {
	vec4 c = texture(t, uv);
	return flat_part > 0.01 ? mix(c, texture(t, at.xz / TILE), flat_part) : c;
}


void fragment() {
	float lying = smoothstep(0.50, 0.78, abs(normalize(face).y));
	vec4 ca = skin(color_a, UV, lying);
	vec3 ra = skin(relief_a, UV, lying).xyz;
	float glow = ca.a * glow_energy_a * beat(beat_a, at);
	vec3 light = glow_a * glow;
	vec3 col = ca.rgb;
	float k = smoothstep(1.6, -1.6, at.y - seam_y + (dot(ca.rgb, vec3(0.6)) - 0.35) * 2.6);
	if (k > 0.001) {
		vec4 cb = skin(color_b, UV, lying);
		vec3 rb = skin(relief_b, UV, lying).xyz;
		k = smoothstep(0.35, 0.65, k);
		col = mix(col, cb.rgb, k);
		ra = mix(ra, rb, k);
		light = mix(light, glow_b * cb.a * glow_energy_b * beat(beat_b, at), k);
	}
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = ra.z;
	SPECULAR = 0.45;
	NORMAL_MAP = vec3(ra.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.35;
	EMISSION = light * (1.0 + 0.8 * haste);
	if (caustics > 0.0) {
		float up = clamp(0.45 + 0.55 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
		EMISSION += caustic_color * col * caustic(at.xz * 0.55 + (at.y - origin_y) * 0.35) * up * caustics * smoothstep(-15.0, 1.0, at.y - origin_y) * 3.0;
	}
}
