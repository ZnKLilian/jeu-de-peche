// Regard du Guetteur : lumière qui traverse la brume. Le rayon de la caméra est parcouru dans l'épaisseur du
// faisceau : on ne voit que ce que la brume renvoie, donc presque rien en l'air et beaucoup au ras de l'eau,
// avec des volutes qui dérivent. Aucun bord net, aucun cône visible.
// Le maillage n'est qu'une enveloppe (cône) : seules ses faces arrière sont dessinées, même caméra dedans.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

const int STEPS = 14;

uniform vec3 beam_color : source_color;
uniform float strength = 1.0;
uniform float mist_height = 11.0;     // la brume s'éclaircit au-dessus (m)
uniform sampler3D lattice : filter_linear, repeat_enable;   // 32 × 32 × 32 valeurs au hasard
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

instance uniform float gain = 1.0;
instance uniform vec3 from_eye = vec3(0.0);
instance uniform vec3 to_spot = vec3(0.0);
instance uniform float spot_radius = 5.0;

varying vec3 world_pos;


// Bruit de valeur : le filtre de la texture mélange lui-même les huit cases voisines.
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(lattice, (i + f + 0.5) / 32.0, 0.0).r;
}


void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth_raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float wall = length(scene.xyz / scene.w);

	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 ray = normalize(world_pos - eye);
	vec3 span = to_spot - from_eye;
	float len = length(span);
	vec3 axis = span / len;
	// Passage du rayon au plus près de l'axe du faisceau, et épaisseur à parcourir de part et d'autre.
	float c = dot(ray, axis);
	float s2 = max(1.0 - c * c, 0.0004);
	vec3 w = eye - from_eye;
	float near_t = (c * dot(axis, w) - dot(ray, w)) / s2;
	float half_width = min(spot_radius * 2.4 / sqrt(s2), 70.0);
	float t0 = max(near_t - half_width, 0.4);
	float t1 = min(near_t + half_width, wall);
	float sum = 0.0;
	if (t1 > t0) {
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float dt = (t1 - t0) / float(STEPS);
		for (int i = 0; i < STEPS; i++) {
			float t = t0 + dt * (float(i) + jitter);
			vec3 p = eye + ray * t;
			float along = dot(p - from_eye, axis);
			float wide = spot_radius * mix(0.45, 1.0, clamp(along / len, 0.0, 1.0));
			vec3 off = p - from_eye - axis * along;
			float q = dot(off, off) / (wide * wide);
			if (q > 4.5 || along < 0.0) {
				continue;   // hors du faisceau : moins de deux dix-millièmes de sa lumière
			}
			// Brume : nappe basse, volutes qui dérivent avec le vent, et un fond très léger plus haut.
			vec3 n = p * vec3(0.055, 0.11, 0.055) + vec3(TIME * 0.10, -TIME * 0.02, TIME * 0.05);
			float wisps = smoothstep(0.28, 0.82, noise(n) * 0.65 + noise(n * 2.6 + 3.0) * 0.35);
			float mist = (0.20 + 0.55 * exp(-max(p.y, 0.0) / mist_height)) * (0.25 + 1.1 * wisps);
			// La lumière se perd dans la distance : le faisceau sort de la brume, on ne le suit pas jusqu'à l'œil.
			sum += exp(-q * 1.9) * mist * exp(-t * 0.0045) * smoothstep(3.0, 26.0, t) * dt;
		}
	}
	ALBEDO = beam_color;
	ALPHA = clamp(1.0 - exp(-sum * strength * gain * 0.0125), 0.0, 0.30);
}
