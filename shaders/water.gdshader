// Eau noire de la nuit : surface lisse que le vent ride, qui reflète ce qu'on voit au-dessus d'elle (rive, arbres,
// montagnes, Guetteur), étire sous chaque lampe une traînée de lumière, laisse deviner le fond près du bord, et
// garde le chemin de lune, le reflet rouge des yeux et l'écume sur la rive.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

const int LAMPS = 16;

global uniform float rafale;                         // force du vent (Atmosphere)
global uniform vec2 derive;

uniform vec4 shallow_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 foam_color : source_color;
uniform vec4 sky_color : source_color;               // ciel au zénith, pour ce qui sort de l'écran
uniform vec4 horizon_color : source_color = vec4(0.10, 0.10, 0.12, 1.0);
uniform float depth_range = 3.0;
uniform float foam_width = 0.07;
uniform float alpha_shallow : hint_range(0.0, 1.0) = 0.30;
uniform float alpha_deep : hint_range(0.0, 1.0) = 0.97;
uniform float wave_height = 0.075;
uniform float wave_scale = 0.35;
uniform float wave_speed = 0.8;
uniform float sparkle : hint_range(0.0, 1.0) = 1.0;
uniform vec4 glint_color : source_color = vec4(1.0);  // lumière de lune sur les rides
uniform vec3 moon_dir = vec3(0.0, 0.7, -0.7);         // vers la lune
uniform vec3 eye_dir = vec3(0.0, 0.15, -1.0);         // vers les yeux du Guetteur
uniform vec4 eye_color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float eye_glow = 0.0;
uniform vec4 blood_color : source_color = vec4(0.4, 0.03, 0.03, 1.0);  // eau qui rougit pendant un boss
uniform float blood = 0.0;
uniform vec2 view_dir = vec2(0.72, -0.69);
uniform vec2 flow = vec2(0.0);                       // courant (m/s) : rides et écume filent vers l'aval
uniform float u_time = 0.0;
uniform int ssr_steps = 16;                          // 0 : pas de reflet de la scène (qualité basse)
uniform vec4 lamps[LAMPS];                           // place, puis énergie (choisies par Atmosphere)
uniform vec3 lamp_colors[LAMPS];
uniform vec4 lamp_axes[LAMPS];                       // de la caméra vers la lampe : direction, distance, point miroir
uniform int lamp_count = 0;                          // lampes allumées, rangées en tête
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;   // rides (normales)
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;


// Même formule que WaterSurface.wave() côté GDScript (bouchon, nénuphars).
float waves(vec2 p, float t) {
	return sin(p.x * wave_scale + t * wave_speed) * 0.45
		+ sin((p.x * 0.6 + p.y * 0.8) * wave_scale * 1.7 - t * wave_speed * 1.3) * 0.3
		+ sin((p.y * 0.9 - p.x * 0.4) * wave_scale * 2.6 + t * wave_speed * 0.7) * 0.15
		+ sin((p.x * 0.8 - p.y * 0.6) * wave_scale * 4.5 + t * wave_speed * 1.9) * 0.1;
}


vec3 view_at(vec2 uv, mat4 inv) {
	float raw = textureLod(depth_texture, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
	vec4 v = inv * vec4(ndc.xy, max(ndc.z, 0.00002), 1.0);
	return v.xyz / v.w;
}


// Éloignement (m, positif) lu dans l'image de profondeur : deux termes de la projection suffisent, pas une matrice.
float far_at(vec2 uv, mat4 proj) {
	float raw = textureLod(depth_texture, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	return proj[3][2] / max(raw + proj[2][2], 0.0000001);
}


void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(world.xz, u_time) * wave_height;
}


void fragment() {
	vec3 surface = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	float dist = length(VERTEX);
	vec3 look = (surface - eye) / dist;
	vec2 p = surface.xz - flow * u_time;

	// --- Relief : houle (dérivée exacte), rides fines qui filent avec le vent, risées par plaques.
	float e = 0.35;
	float h0 = waves(surface.xz, u_time);
	vec2 swell = vec2(waves(surface.xz + vec2(e, 0.0), u_time) - h0, waves(surface.xz + vec2(0.0, e), u_time) - h0) * wave_height / e;
	vec2 wind = derive * 0.35;
	vec2 r1 = texture(ripples, (p - wind) * 0.085 + vec2(u_time * 0.010, 0.0)).xy * 2.0 - 1.0;
	vec2 r2 = texture(ripples, (p - wind * 1.6).yx * 0.21 - vec2(0.0, u_time * 0.016)).xy * 2.0 - 1.0;
	vec2 r3 = texture(ripples, (p - wind * 0.5) * 0.019).xy;
	float breeze = smoothstep(0.42, 0.62, r3.x + 0.10 * rafale);                 // plaques d'eau ridée, plaques d'eau d'huile
	float rough = mix(0.30, 1.0, breeze) * (0.45 + 1.5 * rafale);
	vec2 slope = swell * 0.8 + (r1 * 0.10 + r2 * 0.07) * rough;
	slope *= 1.0 / (1.0 + dist * 0.022);                                         // au loin les rides se fondent
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

	// --- Ce qu'il y a dessous, tordu par les rides.
	vec3 behind = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thickness = max(surface.y - (INV_VIEW_MATRIX * vec4(behind, 1.0)).y, 0.0);
	vec2 bent = SCREEN_UV + slope * 0.16 * min(thickness, 1.0) / (1.0 + dist * 0.12);
	vec3 behind2 = view_at(bent, INV_PROJECTION_MATRIX);
	float thick2 = surface.y - (INV_VIEW_MATRIX * vec4(behind2, 1.0)).y;
	if (thick2 > 0.0 && behind2.z < VERTEX.z) {
		thickness = thick2;
	} else {
		bent = SCREEN_UV;                                                          // sinon un objet hors de l'eau baverait dedans
	}
	vec3 under = textureLod(screen_texture, bent, 0.0).rgb;
	float deep = clamp(thickness / depth_range, 0.0, 1.0);

	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.05, 0.85, deep));
	col *= 0.92 + 0.16 * breeze;

	// Hauts-fonds : filets de lumière qui ondulent sur le sable.
	float shallow_zone = smoothstep(0.02, 0.08, deep) * (1.0 - smoothstep(0.12, 0.45, deep)) * (1.0 - smoothstep(14.0, 38.0, dist));
	float web = 0.0;
	if (shallow_zone > 0.01) {
		float w1 = texture(ripples, p * 0.14 + vec2(u_time * 0.016, u_time * 0.009)).x;
		float w2 = texture(ripples, p * 0.115 - vec2(u_time * 0.012, -u_time * 0.014)).y;
		web = pow(1.0 - clamp(abs(w1 - w2) * 5.0, 0.0, 1.0), 4.0) * shallow_zone;
	}

	// --- Reflets.
	float facing = clamp(dot(n, -look), 0.0, 1.0);
	float fresnel = 0.03 + 0.97 * pow(1.0 - facing, 4.2);
	vec3 n_calm = normalize(vec3(-slope.x * 0.55, 1.0, -slope.y * 0.55));        // un miroir trop agité deviendrait illisible
	vec3 bounce = reflect(look, n_calm);
	bounce.y = abs(bounce.y);
	vec3 mirror = mix(horizon_color.rgb, sky_color.rgb, smoothstep(0.0, 0.35, bounce.y));
	if (ssr_steps > 0 && fresnel > 0.055) {   // vue de haut, le reflet ne se voit pas : on ne le cherche pas
		// Le rayon réfléchi avance à pas réguliers dans l'image (et non dans l'espace) : la rive d'en face, étroite
		// à l'écran, n'est pas sautée. Un objet frôlé par derrière ne compte pas : il baverait en colonne.
		vec3 dir = (VIEW_MATRIX * vec4(bounce, 0.0)).xyz;
		float reach = dir.z > 0.0 ? min(120.0, (-VERTEX.z - 0.2) / dir.z * 0.95) : 120.0;
		vec4 c0 = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
		vec4 c1 = PROJECTION_MATRIX * vec4(VERTEX + dir * reach, 1.0);
		vec2 uv0 = c0.xy / c0.w * 0.5 + 0.5;
		vec2 uv1 = c1.xy / c1.w * 0.5 + 0.5;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		uv0.y = 1.0 - uv0.y;
		uv1.y = 1.0 - uv1.y;
#endif
		float k0 = 1.0 / c0.w;
		float k1 = 1.0 / c1.w;
		float before = 0.0;
		for (int i = 1; i <= ssr_steps; i++) {
			float s = pow(float(i) / float(ssr_steps), 1.35);
			vec2 uv = mix(uv0, uv1, s);
			if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
				break;
			}
			float ray_z = 1.0 / mix(k0, k1, s);                                      // distance du rayon à la caméra
			float gap = ray_z - far_at(uv, PROJECTION_MATRIX);                       // > 0 : passé derrière
			if (gap > 0.0) {
				float lo = before;
				float hi = s;
				for (int k = 0; k < 4; k++) {
					float mid = (lo + hi) * 0.5;
					if (1.0 / mix(k0, k1, mid) - far_at(mix(uv0, uv1, mid), PROJECTION_MATRIX) > 0.0) {
						hi = mid;
					} else {
						lo = mid;
					}
				}
				uv = mix(uv0, uv1, hi);
				ray_z = 1.0 / mix(k0, k1, hi);
				gap = ray_z - far_at(uv, PROJECTION_MATRIX);
				if (gap < 0.35 + ray_z * 0.09) {
					float border = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x) * smoothstep(0.0, 0.06, uv.y);
					mirror = mix(mirror, textureLod(screen_texture, uv, 0.6 + 1.6 * rough).rgb * 1.25, border);
					break;
				}
			}
			before = s;
		}
	}
	mirror = mix(mirror, mirror * vec3(1.6, 0.5, 0.45) + blood_color.rgb * 0.10, blood * 0.7);

	// Lampes : chaque ride en renvoie un éclat, l'ensemble dessine une longue traînée tremblante.
	vec3 n_glint = normalize(vec3(-slope.x * 1.5, 1.0, -slope.y * 1.5));
	vec3 r_glint = reflect(look, n_glint);
	vec3 shine = vec3(0.0);
	vec2 rel = surface.xz - eye.xz;
	float wiggle = (r1.x + r2.x * 0.7) * rough * 0.9;
	float low_look = 1.0 - smoothstep(0.22, 0.6, -look.y);
	for (int i = 0; i < lamp_count; i++) {
		{
			float span = lamp_axes[i].z;
			if (span < 26.0) {
				vec3 to = lamps[i].xyz - surface;
				float d = length(to);
				float c = max(dot(r_glint, to / d), 0.0);
				shine += lamp_colors[i] * lamps[i].w * (pow(c, 420.0) * 1.5 + pow(c, 60.0) * 0.10) / (1.0 + d * 0.06) * smoothstep(26.0, 14.0, span);
			}
			// Lanterne lointaine : longue traînée verticale, brisée par les rides, qui vient vers le joueur.
			vec2 axis = lamp_axes[i].xy;
			float along = dot(rel, axis);
			float side = rel.x * axis.y - rel.y * axis.x + wiggle;
			float width = 0.09 + 0.008 * along;
			if (span > 10.0 && abs(side) < width * 2.6) {
				float at = lamp_axes[i].w;                                                 // là où un miroir la montrerait
				float fade = along < at ? exp(-(at - along) / (span * 0.16)) : exp(-(along - at) / (span * 0.05));
				float broken = 0.35 + 0.65 * smoothstep(-0.12, 0.22, dot(r1 * 0.6 + r2, axis));
				shine += lamp_colors[i] * lamps[i].w * 0.40 * exp(-side * side / (width * width)) * fade * broken
					* smoothstep(10.0, 26.0, span) * low_look;
			}
		}
	}

	// Chemin de lune : reflétée comme si elle était plus basse, pour que la traînée vienne vers le joueur.
	vec3 low_moon = normalize(vec3(moon_dir.x, moon_dir.y * 0.3, moon_dir.z));
	float to_moon = max(dot(r_glint, low_moon), 0.0);
	float moonlight = pow(to_moon, 40.0) * 0.07 + pow(to_moon, 180.0) * 0.12 + pow(to_moon, 1400.0) * 0.9 * sparkle;

	// Yeux du Guetteur : une traînée étroite qui tremble sous lui.
	vec3 low_eye = normalize(vec3(eye_dir.x, max(eye_dir.y, 0.05) * 1.8, eye_dir.z));
	float to_eye = max(dot(r_glint, low_eye), 0.0);
	float red = (pow(to_eye, 160.0) * 0.07 + pow(to_eye, 1100.0) * 0.6) * eye_glow;

	vec3 light = shine + glint_color.rgb * moonlight + eye_color.rgb * red;
	light *= smoothstep(0.02, 0.3, deep);

	// --- Écume : liseré irrégulier, puis vaguelettes qui viennent mourir sur la rive.
	float lace = texture(ripples, p * 0.31 + vec2(u_time * 0.012, 0.0)).x;
	float foam = 1.0 - smoothstep(0.0, foam_width * (0.4 + 1.5 * lace), thickness);
	float roll = fract(u_time * 0.10 + texture(ripples, p * 0.021).x * 2.0);
	float crest = mix(0.34, 0.05, roll);
	float band = 1.0 - smoothstep(0.0, 0.035, abs(thickness - crest));
	band *= smoothstep(0.0, 0.25, roll) * (1.0 - smoothstep(0.75, 1.0, roll)) * smoothstep(0.42, 0.62, lace);
	foam = clamp(max(foam * 0.75, band * 0.45), 0.0, 1.0) * (1.0 - smoothstep(30.0, 70.0, dist) * 0.6);

	// Boss : l'eau rougit par plaques qui dérivent, plus fort au large qu'au bord.
	float stain = 0.55 + 0.45 * smoothstep(0.35, 0.65, r3.y);
	col = mix(col, blood_color.rgb * (0.6 + 0.4 * stain), blood * stain * smoothstep(0.05, 0.4, deep) * 0.6);

	float murk = mix(alpha_shallow, alpha_deep, smoothstep(0.0, 0.62, deep));
	float mirror_part = fresnel * (1.0 - foam) * smoothstep(0.0, 0.05, thickness);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 body = mix(col, foam_color.rgb * mix(vec3(1.0), blood_color.rgb * 2.0, blood * 0.5), foam);
	float opaque = max(murk, foam);
	ALBEDO = body * opaque * (1.0 - mirror_part);
	EMISSION = under * (1.0 - opaque) * (1.0 - mirror_part) * (1.0 + web * 0.6) + mirror * mirror_part + light * (1.0 - foam);
	ALPHA = 1.0;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
