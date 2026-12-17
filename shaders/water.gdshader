// Eau stylisée et mate : vagues à facettes, trois teintes selon la profondeur, risées claires,
// rides fines, éclats qui scintillent, écume vivante au bord. Pas de vrai reflet : seulement
// une pointe de couleur du ciel quand on regarde au loin.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

uniform vec4 shallow_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 foam_color : source_color;
uniform vec4 sky_color : source_color;
uniform float depth_range = 3.0;
uniform float foam_width = 0.07;
uniform float alpha_shallow : hint_range(0.0, 1.0) = 0.42;
uniform float alpha_deep : hint_range(0.0, 1.0) = 0.95;
uniform float wave_height = 0.075;
uniform float wave_scale = 0.35;
uniform float wave_speed = 0.8;
uniform float sparkle : hint_range(0.0, 1.0) = 1.0;
uniform vec4 glint_color : source_color = vec4(1.0);  // reflet de lune sur les vaguelettes
uniform vec3 moon_dir = vec3(0.0, 0.7, -0.7);         // direction de la lune (monde, vers la lune)
uniform vec3 eye_dir = vec3(0.0, 0.15, -1.0);         // direction des yeux de la silhouette du ciel
uniform vec4 eye_color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float eye_glow = 0.0;                         // force du reflet de ses yeux (0 : yeux fermés)
uniform vec4 blood_color : source_color = vec4(0.4, 0.03, 0.03, 1.0);  // eau qui rougit pendant un boss
uniform float blood = 0.0;
uniform vec2 view_dir = vec2(0.72, -0.69);
uniform vec2 flow = vec2(0.0);                       // courant (m/s) : rides, risées et écume filent vers l'aval
uniform float u_time = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

// Même formule que WaterSurface.wave() côté GDScript (bouchon, nénuphars).
float waves(vec2 p, float t) {
	return sin(p.x * wave_scale + t * wave_speed) * 0.45
		+ sin((p.x * 0.6 + p.y * 0.8) * wave_scale * 1.7 - t * wave_speed * 1.3) * 0.3
		+ sin((p.y * 0.9 - p.x * 0.4) * wave_scale * 2.6 + t * wave_speed * 0.7) * 0.15
		+ sin((p.x * 0.8 - p.y * 0.6) * wave_scale * 4.5 + t * wave_speed * 1.9) * 0.1;
}

vec2 hash2(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, f.x),
		mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

// Distance à la frontière entre cellules mouvantes : petites rides en maille.
float cell_edge(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.4 * sin(t + TAU * hash2(i + g));
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

// Petits croissants clairs : un par case, décalés, qui s'ouvrent puis s'effacent.
float wavelets(vec2 p, float density, float t) {
	p = vec2(dot(p, vec2(-view_dir.y, view_dir.x)), dot(p, view_dir));  // en travers du regard
	p.y -= t * 0.12;
	p *= vec2(0.85, 1.7) * density * 1.6;
	float aa = fwidth(p.y) + fwidth(p.x) * 0.3 + 0.004;
	p.x += floor(p.y) * 0.37;
	vec2 id = floor(p);
	vec2 rnd = hash2(id + 3.0);
	vec2 q = fract(p) - 0.5 - (rnd - 0.5) * vec2(0.2, 0.4);
	float life = max(sin(t * (0.5 + rnd.x * 0.5) + rnd.y * TAU), 0.0);
	float half_len = 0.34 * life;
	float bow = q.y + q.x * q.x * 0.9;
	float body = 0.075 * life * (1.0 - clamp(q.x * q.x / max(half_len * half_len, 0.0001), 0.0, 1.0));
	return (1.0 - smoothstep(body - aa * 0.5, body + aa * 0.5, abs(bow))) * step(0.004, body);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(world.xz, u_time) * wave_height;
}

void fragment() {
	// Facettes : une normale plate par triangle.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Épaisseur d'eau verticale entre la surface et ce qui est derrière.
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
	// En mode Compatibilité (OpenGL), la profondeur va de 0 à 1 et doit être ramenée à -1..1 ;
	// sans cela l'épaisseur tombe à zéro et toute la surface passe en écume.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth_raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	vec3 world_scene = (INV_VIEW_MATRIX * vec4(view_scene.xyz, 1.0)).xyz;
	vec3 world_surface = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float thickness = max(world_surface.y - world_scene.y, 0.0);
	vec2 p = world_surface.xz - flow * u_time;
	float dist = length(VERTEX);

	// Trois teintes : turquoise au bord, bleu franc, puis profond.
	float deep = clamp(thickness / depth_range, 0.0, 1.0);
	vec3 mid = mix(shallow_color.rgb, deep_color.rgb, 0.5) * vec3(0.9, 1.08, 1.12);
	vec3 col = mix(shallow_color.rgb, mid, smoothstep(0.05, 0.45, deep));
	col = mix(col, deep_color.rgb, smoothstep(0.35, 1.0, deep));

	// Chaque facette prend une teinte selon son inclinaison ; les risées éclaircissent de larges plaques.
	float tilt = dot(n_world.xz, vec2(0.55, -0.83));
	col *= 1.0 + clamp(tilt * 9.0, -0.17, 0.22);
	float breeze = noise(p * vec2(0.07, 0.13) + vec2(u_time * 0.05, u_time * 0.02));
	col = mix(col, mid * 1.12, smoothstep(0.45, 0.8, breeze) * 0.4);

	// Hauts-fonds : fine maille de lumière qui ondule sur le sable.
	float shallow_zone = smoothstep(0.02, 0.08, deep) * (1.0 - smoothstep(0.12, 0.42, deep));
	if (shallow_zone > 0.01) {
		vec2 bent = p * 1.5 + 0.35 * vec2(sin(p.y * 1.7 + u_time * 0.6), cos(p.x * 1.5 + u_time * 0.5));
		float edge = cell_edge(bent, u_time * 0.8);
		float web = 1.0 - smoothstep(0.02, 0.16 + fwidth(edge), edge);
		col = mix(col, foam_color.rgb, web * shallow_zone * 0.3 * (1.0 - smoothstep(20.0, 45.0, dist)));
	}

	// Au large : vaguelettes en croissant, par plaques, qui naissent et s'effacent.
	float patches = smoothstep(0.42, 0.6, noise(p * 0.16 + vec2(-u_time * 0.05, u_time * 0.03)));
	float strokes = wavelets(p, 0.55, u_time) + wavelets(p * 1.4 + 31.0, 0.55, u_time * 0.9 + 4.0) * 0.7;
	strokes *= patches * smoothstep(0.25, 0.5, deep) * (1.0 - smoothstep(30.0, 60.0, dist));
	col = mix(col, mix(shallow_color.rgb, foam_color.rgb, 0.55), clamp(strokes, 0.0, 1.0) * 0.4);

	// Au loin, l'eau prend un peu la couleur du ciel.
	float facing = clamp(dot(n, normalize(-VERTEX)), 0.0, 1.0);
	float graze = pow(1.0 - facing, 5.0);
	col = mix(col, sky_color.rgb, graze * 0.5);

	// Chemin de lune : la lune se reflète sur les facettes tournées vers elle, en traînée argentée
	// qui tremble avec les vagues. Large lueur douce + éclats vifs au cœur.
	// La lune est haute : on la reflète comme si elle était plus basse, pour que la traînée
	// parte de la rive d'en face et vienne vers le joueur, comme sur une photo de nuit.
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 low_moon = normalize(vec3(moon_dir.x, moon_dir.y * 0.3, moon_dir.z));
	float to_moon = max(dot(reflect(view_world, n_world), low_moon), 0.0);
	float path = pow(to_moon, 24.0) * 0.38 + pow(to_moon, 160.0) * 0.7;
	path *= smoothstep(0.1, 0.35, deep);
	col = mix(col, glint_color.rgb, clamp(path, 0.0, 0.75));

	// Reflet rouge des yeux de la silhouette : une traînée étroite qui tremble sous elle (halo serré :
	// le rouge ne doit pas noyer la moitié de l'étang pendant la pêche).
	// Elle est basse sur l'horizon : son reflet est remonté vers le milieu de l'étang pour se voir depuis la rive.
	vec3 low_eye = normalize(vec3(eye_dir.x, max(eye_dir.y, 0.05) * 1.8, eye_dir.z));
	float to_eye = max(dot(reflect(view_world, n_world), low_eye), 0.0);
	float eyes = (pow(to_eye, 80.0) * 0.3 + pow(to_eye, 260.0) * 0.9) * eye_glow * smoothstep(0.1, 0.35, deep);
	col = mix(col, eye_color.rgb, clamp(eyes, 0.0, 0.7));
	path = max(path, eyes);

	// Éclats : petits losanges qui s'allument et s'éteignent doucement.
	vec2 cell = p * 1.25;
	vec2 id = floor(cell);
	vec2 rnd = hash2(id + 17.0);
	vec2 q = fract(cell) - (0.3 + 0.4 * rnd);
	float life = pow(max(sin(u_time * (0.6 + rnd.x * 0.9) + rnd.y * TAU), 0.0), 14.0);
	float stretch = mix(1.0, 0.32, smoothstep(0.75, 0.15, facing));  // reste lisible en vue rasante
	float diamond = abs(q.x) + abs(q.y) * stretch;
	float glint = (1.0 - smoothstep(0.07, 0.1, diamond / max(life, 0.01))) * step(0.5, hash2(id + 5.0).x);
	glint *= smoothstep(0.1, 0.3, deep) * (1.0 - smoothstep(35.0, 60.0, dist)) * sparkle;
	col = mix(col, glint_color.rgb, glint * 0.4);

	// Écume : bande nette irrégulière, suivie de vaguelettes qui viennent mourir sur la rive.
	float rough = noise(p * 1.7 + vec2(u_time * 0.12, 0.0));
	float foam_edge = foam_width * (0.55 + 0.9 * rough);
	float foam = 1.0 - step(foam_edge, thickness);
	float roll = fract(u_time * 0.11 + noise(p * 0.12) * 1.5);
	float crest = mix(0.34, 0.06, roll);
	float band = 1.0 - smoothstep(0.012, 0.02, abs(thickness - crest));
	band *= smoothstep(0.0, 0.25, roll) * (1.0 - smoothstep(0.8, 1.0, roll)) * smoothstep(0.35, 0.5, rough);
	foam = max(foam, band * 0.55);

	// Boss : l'eau rougit par plaques qui dérivent, plus fort au large qu'au bord.
	float stain = 0.55 + 0.45 * noise(p * 0.18 + vec2(u_time * 0.05, -u_time * 0.03));
	col = mix(col, blood_color.rgb * (0.6 + 0.4 * stain), blood * stain * smoothstep(0.05, 0.4, deep) * 0.6);
	ALBEDO = mix(col, foam_color.rgb * mix(vec3(1.0), blood_color.rgb * 2.0, blood * 0.5), foam);
	float alpha = mix(alpha_shallow, alpha_deep, smoothstep(0.0, depth_range * 0.5, thickness));
	ALPHA = max(max(mix(alpha, 1.0, foam), glint * 0.45), clamp(path, 0.0, 0.8));
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
