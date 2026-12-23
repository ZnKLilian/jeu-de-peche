shader_type spatial;
// Brume de toute la scène, posée sur l'image comme un voile à une seule passe : une nappe épaisse qui coule dans
// les creux et sur l'eau, une vapeur légère plus haut, des bancs que le vent pousse, la lune qui les blanchit et
// chaque lampe proche qui y fait une boule de lumière. Le premier plan reste net.
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

const int LAMPS = 10;
const int HAUNTS = 3;

global uniform vec2 derive;               // chemin parcouru par le vent (m)
uniform sampler2D bank_noise : filter_linear, repeat_enable;
uniform sampler2D height_map : filter_linear, repeat_disable;   // relief de la carte
uniform vec2 map_center;
uniform float map_span = 380.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 mist_color : source_color = vec3(0.34, 0.40, 0.47);
uniform vec3 moon_color : source_color = vec3(0.64, 0.74, 0.88);
uniform vec3 moon_dir = vec3(0.0, 0.7, -0.7);
uniform vec3 dread_color : source_color = vec3(1.0, 0.14, 0.09);
uniform vec3 dread_dir = vec3(0.0, 0.1, -1.0);
uniform float dread = 0.0;                // lueur rouge du Guetteur dans la brume
uniform float low = 0.055;                // densité de la nappe au ras du sol
uniform float low_height = 1.5;
uniform float high = 0.0030;              // densité de la vapeur
uniform float high_height = 16.0;
uniform float clear = 11.0;               // en deçà (m), l'air reste transparent
uniform float reach = 190.0;
uniform int steps = 10;
uniform float dim = 1.0;
uniform float vignette = 0.32;
uniform vec4 haunts[HAUNTS];              // lieux où la brume rampe toujours : x, z, rayon, force
uniform vec4 lamps[LAMPS];                // place, puis énergie (0 : éteinte)
uniform vec3 lamp_colors[LAMPS];


// Bancs de brume : deux échelles qui glissent à des vitesses différentes, ils s'étirent et se déchirent.
float bank(vec2 xz, float y) {
	vec2 q = xz - derive;
	float a = textureLod(bank_noise, q * 0.0075 + vec2(y * 0.010, 0.0), 0.0).r;
	float b = textureLod(bank_noise, q * 0.024 - derive * 0.006 + vec2(0.37, y * 0.03), 0.0).r;
	return smoothstep(0.40, 0.72, a * 0.64 + b * 0.36);
}


void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}


void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc.xy, max(ndc.z, 0.00002), 1.0);
	view.xyz /= view.w;
	float wall = length(view.xyz);
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(view.xyz / wall, 0.0)).xyz);
	vec3 eye = CAMERA_POSITION_WORLD;
	if (ray.y < 0.0 && eye.y > 0.0) {
		wall = min(wall, eye.y / -ray.y);      // l'eau n'écrit pas dans la profondeur : elle est à la hauteur 0
	}

	float far = min(wall, reach);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float moonward = pow(max(dot(ray, moon_dir), 0.0), 5.0);
	float redward = pow(max(dot(ray, dread_dir), 0.0), 12.0);
	vec3 base = mist_color * 0.60 + moon_color * (0.02 + 0.28 * moonward) + dread_color * dread * redward * 0.12;

	// Vapeur haute : calcul exact, donc sans grain, même sur le ciel.
	float start = clear * 0.6;
	float up = abs(ray.y) < 0.0008 ? 0.0008 : ray.y;
	float y0 = max(eye.y + up * start, 0.0);
	float y1 = max(eye.y + up * max(far, start), 0.0);
	float haze = high * high_height / abs(up) * abs(exp(-y0 / high_height) - exp(-y1 / high_height));
	float through = exp(-haze);
	vec3 sum = base * 0.85 * (1.0 - through);

	// Nappe : elle suit le relief, coule dans les creux, et le vent la déchire en bancs.
	float ground_reach = min(far, 120.0);
	float prev = clear * 0.3;
	vec3 p0 = eye + ray * prev;
	float g0 = max(textureLod(height_map, (p0.xz - map_center) / map_span + 0.5, 0.0).r, 0.0);
	float h0 = max(p0.y - g0, 0.0);
	for (int i = 0; i < steps; i++) {
		if (prev >= ground_reach) {
			break;
		}
		float u = (float(i) + 1.0) / float(steps);
		float end = min(prev + (120.0 - clear * 0.3) * (2.0 * u) / float(steps + 1), ground_reach);
		vec3 p1 = eye + ray * end;
		float g1 = max(textureLod(height_map, (p1.xz - map_center) / map_span + 0.5, 0.0).r, 0.0);
		float h1 = max(p1.y - g1, 0.0);
		float tall = low_height * (0.55 + 0.9 * smoothstep(3.0, 0.0, 0.5 * (g0 + g1)));   // plus haute dans les creux et sur l'eau
		// La hauteur varie en ligne droite sur le tronçon : son effet se calcule exactement, sans grain.
		float a0 = min(h0, h1) / tall;
		float a1 = max(h0, h1) / tall;
		float layer = a1 - a0 < 0.02 ? exp(-a0) : (exp(-a0) - exp(-a1)) / (a1 - a0);
		float t = mix(prev, end, 0.44 + 0.12 * jitter);
		vec3 p = eye + ray * t;
		float n = a0 < 5.0 ? bank(p.xz, p.y) : 0.0;
		float d = low * (0.05 + 1.5 * n) * layer * smoothstep(clear * 0.3, clear * 1.4, t);
		float a = 1.0 - exp(-d * (end - prev));
		// Le dessus des bancs accroche la lune, le dedans reste sourd.
		sum += through * a * base * (0.95 + 0.55 * smoothstep(0.0, 1.6, 0.5 * (a0 + a1)));
		through *= 1.0 - a;
		prev = end;
		g0 = g1;
		h0 = h1;
	}

	// Cimetière, hameau, ferme : une couche basse et dense qui laisse dépasser les tombes. Trop mince pour être
	// parcourue pas à pas, on calcule d'un coup ce que le rayon en traverse avant de toucher le sol.
	if (wall < 110.0) {
		vec3 hit = eye + ray * wall;
		float haunt = 0.0;
		for (int k = 0; k < HAUNTS; k++) {
			haunt = max(haunt, haunts[k].w * (1.0 - smoothstep(haunts[k].z * 0.4, haunts[k].z, distance(hit.xz, haunts[k].xy))));
		}
		if (haunt > 0.001) {
			float floor_y = max(textureLod(height_map, (hit.xz - map_center) / map_span + 0.5, 0.0).r, 0.0);
			float over = max(hit.y - floor_y, 0.0);
			float n = bank(hit.xz * 2.2, hit.y * 2.0);
			float thick = 0.42 + 0.35 * n;
			float path = min(thick * exp(-over / thick) / max(abs(ray.y), 0.05), 9.0);
			float a = 1.0 - exp(-path * haunt * (0.10 + 0.42 * n) * smoothstep(1.5, 8.0, wall));
			sum += through * a * base * 1.35;
			through *= 1.0 - a;
		}
	}

	// Lampes : lumière renvoyée par la brume le long du rayon (intégrale exacte d'une source ponctuelle).
	vec3 glow = vec3(0.0);
	for (int i = 0; i < LAMPS; i++) {
		if (lamps[i].w > 0.001) {
			vec3 q = eye - lamps[i].xyz;
			float b = dot(ray, q);
			float aside = max(dot(q, q) - b * b, 0.0);
			if (aside > 190.0) {
				continue;   // à plus de 14 m du rayon, la lueur vaut moins d'un millième
			}
			float s = 1.0 / sqrt(aside + 0.05);
			float l = s * (atan((wall + b) * s) - atan(b * s));
			float away = length(q);
			glow += lamp_colors[i] * lamps[i].w * l * exp(-sqrt(aside) * 0.55 - away * 0.012) * smoothstep(0.6, 4.0, away);
		}
	}
	sum += glow * 0.040;

	vec2 c = SCREEN_UV - 0.5;
	float dark = 1.0 - vignette * smoothstep(0.12, 0.62, dot(c, c) * 1.35);
	float alpha = 1.0 - through;
	ALBEDO = sum * dim * dark + (jitter - 0.5) * 0.0012;
	ALPHA = clamp(1.0 - through * dark, 0.0, 1.0);
}
