shader_type spatial;
// Le Guetteur : colosse de poils derrière les montagnes. Éclairé par la lune du jeu, mais avec sa propre brume
// (le brouillard de la carte l'effacerait), un liseré de lune, et la lueur de ses yeux sur le poil.
render_mode cull_disabled, fog_disabled, shadows_disabled;

const int COUNT = 13;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 haze_color : source_color = vec3(0.1, 0.09, 0.11);
uniform vec3 moon_color : source_color = vec3(0.6, 0.7, 0.85);
uniform vec3 glow_color : source_color = vec3(1.0, 0.2, 0.1);
uniform float haze = 0.30;
uniform float low = 0.0;                 // hauteur (monde) de la crête : en dessous, la brume l'avale
uniform float dim = 1.0;
uniform float brightness = 2.3;
uniform float mirror = 1.0;              // -1 : pièce retournée (patte gauche)
uniform vec4 eyes[COUNT];                // place, puis rang d'ouverture (< 0 : aucun)
uniform float eye_fill = 2.0;            // yeux ouverts
uniform float eye_open = 0.6;

varying vec3 local_pos;
varying vec3 world_pos;


float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}


void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	NORMAL *= mirror;
	vec3 col = texture(albedo_texture, UV).rgb * brightness;
	// Nappes de brume qui passent lentement devant lui, plus épaisses au ras des crêtes.
	vec2 q = world_pos.xy * 0.011 + vec2(world_pos.z * 0.011 + TIME * 0.018, 0.0);
	float veil = vnoise(q) * 0.6 + vnoise(q * 2.7 + 5.0) * 0.4;
	float h = haze + 0.30 * smoothstep(0.45, 0.8, veil) + 0.55 * smoothstep(low + 34.0, low - 12.0, world_pos.y);
	h = clamp(h, 0.0, 0.94);
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float up = smoothstep(-0.2, 0.9, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	vec3 red = vec3(0.0);
	for (int i = 0; i < COUNT; i++) {
		if (eyes[i].w >= 0.0) {
			float on = clamp(eye_fill - eyes[i].w, 0.0, 1.0) * eye_open;
			vec3 d = local_pos - eyes[i].xyz;
			red += glow_color * on * exp(-length(d) * 9.0);
		}
	}
	ALBEDO = col * (1.0 - h) * dim;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	EMISSION = (haze_color * h + moon_color * edge * up * 0.16 * (1.0 - h) + red * (0.10 + col * 2.6) * (1.0 - h * 0.6)) * dim;
}
