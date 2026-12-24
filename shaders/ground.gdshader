// Sol lisse et peint : pré, terre du sentier, sable de la rive, roche des pentes et neige des sommets.
// Les matières (assets/textures/sol, tools/sol/sol.py) ne donnent que leurs écarts à leur teinte moyenne : la couleur vient
// de la palette, et des teintes d'herbe posées aux sommets. Deux matières se marient par leur relief : l'herbe s'accroche
// entre les cailloux au lieu de s'arrêter à un trait. Grandes plaques de mousse et d'herbe sèche, ornières et flaques.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 sand_color : source_color;
uniform vec4 path_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 grass_color : source_color;
uniform vec4 moss_color : source_color;
uniform vec4 dry_color : source_color;
uniform vec4 rock_color : source_color;
uniform vec4 snow_color : source_color;
uniform vec2 pond_center;
uniform vec2 pond_radii;
uniform sampler2D path_map : filter_linear, repeat_disable;  // distance au sentier, en mètres
uniform float path_span = 160.0;
uniform sampler2D lattice : filter_linear, repeat_enable;    // 256 × 256 valeurs au hasard
uniform sampler2D pre_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pre_n : filter_linear_mipmap, repeat_enable;      // relief (rg), rugosité (b)
uniform sampler2D terre_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rive_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rive_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D roche_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roche_n : filter_linear_mipmap, repeat_enable;

varying vec3 v_tint;
varying vec3 v_world;
varying vec3 v_normal;
varying flat vec3 m_pre;
varying flat vec3 m_terre;
varying flat vec3 m_rive;
varying flat vec3 m_roche;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float wobble(vec2 p) {
	return sin(p.x * 1.1 + sin(p.y * 0.9) * 1.3) * 0.5 + sin(p.y * 2.3 + sin(p.x * 1.9) * 1.1) * 0.3 + sin((p.x + p.y) * 4.7) * 0.12;
}

// Bruit de valeur lissé (0 à 1).
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	// Le filtre de la texture fait lui-même le mélange des quatre cases voisines.
	return textureLod(lattice, (i + u + 0.5) / 256.0, 0.0).r;
}

// Matière lue à deux endroits et deux tailles : la répétition ne se voit plus. Là où une seule lecture compte, l'autre n'est
// pas faite. rgb : écart à la teinte moyenne, a : hauteur.
vec4 matter(sampler2D tex, vec3 mean, vec2 uv, vec2 dx, vec2 dy, float turn) {
	vec4 c = vec4(0.0);
	if (turn < 0.99) {
		c += textureGrad(tex, uv, dx, dy) * (1.0 - turn);
	}
	if (turn > 0.01) {
		c += textureGrad(tex, vec2(uv.y, -uv.x) * 0.83 + 0.37, vec2(dx.y, -dx.x) * 0.83, vec2(dy.y, -dy.x) * 0.83) * turn;
	}
	return vec4(c.rgb * mean, c.a);
}

vec3 relief(sampler2D tex, vec2 uv, vec2 dx, vec2 dy, float turn) {
	if (turn < 0.5) {
		vec3 a = textureGrad(tex, uv, dx, dy).rgb;
		return vec3((a.rg * 2.0 - 1.0) * min(1.0, 2.0 - 3.0 * turn), a.b);
	}
	vec3 b = textureGrad(tex, vec2(uv.y, -uv.x) * 0.83 + 0.37, vec2(dx.y, -dx.x) * 0.83, vec2(dy.y, -dy.x) * 0.83).rgb;
	vec2 n = b.rg * 2.0 - 1.0;
	return vec3(vec2(n.y, -n.x) * min(1.0, 3.0 * turn - 1.0), b.b);
}

// Inverse de la teinte moyenne d'une matière (sa plus petite image).
vec3 inverse_mean(sampler2D tex) {
	return 1.0 / max(textureLod(tex, vec2(0.5), 10.0).rgb, vec3(0.02));
}

void vertex() {
	v_tint = srgb_to_linear(COLOR.rgb);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	m_pre = inverse_mean(pre_c);
	m_terre = inverse_mean(terre_c);
	m_rive = inverse_mean(rive_c);
	m_roche = inverse_mean(roche_c);
}

void fragment() {
	vec2 p = v_world.xz;
	vec3 up = normalize(v_normal);
	float w = wobble(p);
	float far = length(VERTEX);
	float close = 1.0 - smoothstep(18.0, 70.0, far);      // le détail se fond au loin
	float turn = smoothstep(0.43, 0.57, vnoise(p * 0.31 + 5.0));
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float dh = fwidth(v_world.y);

	// Pré : plaques de mousse et d'herbe sèche de 8 à 15 m, touffes de 1 à 2 m, puis la matière.
	float big = vnoise(p * 0.085 + 3.7) * 0.65 + vnoise(p * 0.21 - 8.1) * 0.35;
	float clump = vnoise(p * 0.6 - 4.0);
	float grain = vnoise(p * 2.3) * 0.6 + vnoise(p * 5.3 + 1.3) * 0.4;
	vec4 g = matter(pre_c, m_pre, p / 3.1, dx / 3.1, dy / 3.1, turn);
	vec3 gn = close > 0.01 ? relief(pre_n, p / 3.1, dx / 3.1, dy / 3.1, turn) : vec3(0.0, 0.0, 0.95);
	vec3 col = mix(v_tint, grass_color.rgb, 0.5);
	col = mix(col, moss_color.rgb, smoothstep(0.5, 0.74, big) * 0.8);
	col = mix(col, dry_color.rgb, smoothstep(0.44, 0.22, big) * 0.6);
	col *= 0.84 + 0.2 * clump + 0.14 * grain;
	col *= mix(vec3(1.0), g.rgb, 0.45 + 0.45 * close);
	vec2 bump = gn.xy * 0.7;
	float rough = mix(0.95, gn.z, close);
	float spec = 0.12;

	// Roche des pentes, en bancs, et neige des sommets.
	float slope = up.y + (vnoise(p * 0.35 + 21.0) - 0.5) * 0.16 + (grain - 0.5) * 0.06;
	float stone = (1.0 - smoothstep(0.66, 0.80, slope)) * smoothstep(0.6, 1.6, v_world.y);
	float peak = smoothstep(27.0, 34.0, v_world.y + (vnoise(p * 0.06) - 0.5) * 9.0);
	stone = max(stone, peak);
	if (stone > 0.001) {
		vec3 side = abs(up);
		side = pow(side, vec3(4.0));
		side /= side.x + side.y + side.z;
		// Une seule lecture, sur le plan qui fait face : les pentes sont loin, la couture ne se voit pas.
		vec2 wall = abs(up.x) > abs(up.z) ? vec2(v_world.z, v_world.y) : vec2(v_world.x, v_world.y);
		vec2 ruv = (side.y > 0.5 ? p : wall) / 7.0;
		vec4 r = textureGrad(roche_c, ruv, dx / 7.0, dy / 7.0);
		r.rgb *= m_roche;
		vec3 rn = close > 0.01 ? textureGrad(roche_n, ruv, dx / 7.0, dy / 7.0).rgb * 2.0 - 1.0 : vec3(0.0);
		float s = smoothstep(0.30, 0.70, stone + (r.a - g.a) * 0.35 * step(stone, 0.999));
		float white = smoothstep(33.0, 48.0, v_world.y + (vnoise(p * 0.09 + 7.0) - 0.5) * 12.0) * smoothstep(0.42, 0.62, up.y + (r.a - 0.5) * 0.2);
		vec3 rock = mix(rock_color.rgb * mix(vec3(1.0), r.rgb, 0.85), snow_color.rgb * (0.92 + 0.10 * r.a), white * 0.9);
		col = mix(col, rock, s);
		bump = mix(bump, rn.xy * 1.2 * (1.0 - 0.7 * white), s);
		rough = mix(rough, 0.88, s);
	}

	// Sentier : la terre battue gagne d'abord entre les touffes.
	float dist = texture(path_map, (p - pond_center) / path_span + 0.5).r;
	if (dist < 1.7) {
		float trail = dist + w * 0.16 + (grain - 0.5) * 0.22;
		vec4 t = matter(terre_c, m_terre, p / 2.5, dx / 2.5, dy / 2.5, turn);
		vec3 tn = close > 0.01 ? relief(terre_n, p / 2.5, dx / 2.5, dy / 2.5, turn) : vec3(0.0, 0.0, 0.9);
		float edge = (0.86 - trail) * 3.2 + (t.a - g.a) * 0.55 * close;
		float on_path = smoothstep(-0.10, 0.14 + length(dx) * 1.5, edge);
		float rim = 1.0 - smoothstep(0.80, 1.35, trail);
		col *= mix(vec3(1.0), vec3(0.80, 0.84, 0.74), rim);                         // herbe foulée au bord
		vec3 dirt = path_color.rgb * mix(vec3(1.0), t.rgb, 0.85) * (0.93 + 0.12 * grain);
		// Deux ornières de charrette (la distance au milieu est la même des deux côtés).
		float rut = 1.0 - smoothstep(0.04, 0.17, abs(dist - 0.42 + w * 0.03));
		dirt *= 1.0 - 0.24 * rut;
		// Flaques au creux des ornières : sombres et lisses, elles prennent le reflet de la lune.
		// Rares et courtes : deux bruits doivent coïncider.
		float pool = smoothstep(0.7, 0.78, vnoise(p * 0.55 + 17.0) + (0.5 - t.a) * 0.08) * smoothstep(0.55, 0.7, vnoise(p * 0.09 - 3.0))
			* smoothstep(0.5, 0.3, dist);
		dirt = mix(dirt, dirt * 0.45, pool * 0.85);
		col = mix(col, dirt, on_path);
		bump = mix(bump, tn.xy * (1.0 - 0.92 * pool), on_path);
		rough = mix(rough, mix(tn.z, 0.18, pool), on_path);
		spec = mix(spec, 0.5, pool * on_path);
	}

	// Sable : seulement autour de l'étang, jusqu'à une hauteur qui ondule.
	float around = length((p - pond_center) / pond_radii);
	if (around < 1.5 && v_world.y < 1.1) {
		vec4 s = matter(rive_c, m_rive, p / 2.7, dx / 2.7, dy / 2.7, turn);
		vec3 sn = close > 0.01 ? relief(rive_n, p / 2.7, dx / 2.7, dy / 2.7, turn) : vec3(0.0, 0.0, 0.8);
		float limit = 0.4 + w * 0.11 + (s.a - g.a) * 0.16 * close;
		float ha = dh + 0.035;
		float on_sand = 1.0 - smoothstep(limit - ha, limit + ha, v_world.y);
		vec3 sand = sand_color.rgb * mix(vec3(1.0), s.rgb, 0.85);
		float wet = 1.0 - smoothstep(0.05, 0.17, v_world.y + w * 0.02 + (s.a - 0.5) * 0.05);
		sand *= mix(vec3(1.0), vec3(0.66, 0.63, 0.60), wet);
		sand = mix(sand, deep_color.rgb, clamp(-v_world.y * 0.09, 0.0, 0.3));
		col = mix(col, sand, on_sand);
		bump = mix(bump, sn.xy, on_sand);
		rough = mix(rough, mix(sn.z, 0.42, wet), on_sand);
		spec = mix(spec, mix(0.12, 0.4, wet), on_sand);
	}

	// Relief posé sur le monde : x vers l'est, y de l'image vers le nord.
	vec3 n = normalize(up + (vec3(1.0, 0.0, 0.0) * bump.x + vec3(0.0, 0.0, -1.0) * bump.y) * (0.25 + 0.75 * close));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
