shader_type spatial;
// Brume au ras de l'eau : nappe posée à plat, déchirée par un bruit qui dérive lentement.
// Bords fondus (aucune arête visible) ; elle prend le brouillard de la scène comme le reste du décor.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 mist_color : source_color = vec4(0.5, 0.54, 0.58, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.35;
uniform vec2 drift = vec2(0.018, 0.009);
uniform float seed = 0.0;
uniform float scale = 3.0;
uniform float near_fade = 14.0;  // en deçà (mètres), la nappe s'efface : elle ne voile jamais le premier plan

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 c = UV - 0.5;
	float edge = 1.0 - smoothstep(0.22, 0.5, length(c));
	vec2 w = UV * scale + vec2(seed, seed * 0.7) + TIME * drift;
	// Le bruit déforme son propre relief : des filets qui s'étirent au lieu de taches rondes.
	float n = fbm(w + vec2(fbm(w * 0.8 - TIME * 0.012), fbm(w * 0.8 + 3.1)));
	ALBEDO = mist_color.rgb;
	// Vue de près, une nappe unie couvrait la moitié de l'eau d'un voile pâle pendant la pêche.
	float near = smoothstep(near_fade * 0.35, near_fade, length(VERTEX));
	ALPHA = smoothstep(0.38, 0.82, n) * edge * density * near;
}
