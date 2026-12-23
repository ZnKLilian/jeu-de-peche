// Sol low-poly : teinte d'herbe ou de roche par facette (couleur de sommet), puis sable de la rive
// et sentier peints par-dessus avec un bord net, sans suivre les grands triangles du terrain.
// Sur l'herbe : plaques de mousse et d'herbe sèche (8 à 15 m) et grain fin, pour que les grandes facettes
// ne se lisent plus comme des aplats. Sur le sentier : ornières, cailloux et flaques qui renvoient la lune.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 sand_color : source_color;
uniform vec4 path_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 grass_color : source_color;
uniform vec4 moss_color : source_color;
uniform vec4 dry_color : source_color;
uniform vec2 pond_center;
uniform vec2 pond_radii;
uniform sampler2D path_map : filter_linear, repeat_disable;  // distance au sentier, en mètres
uniform float path_span = 160.0;
uniform sampler2D lattice : filter_linear, repeat_enable;    // 256 × 256 valeurs au hasard

varying vec3 v_albedo;
varying vec3 v_world;
varying float v_up;  // composante verticale de la normale : herbe à plat, roche en pente

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float wobble(vec2 p) {
	return sin(p.x * 1.1 + sin(p.y * 0.9) * 1.3) * 0.5 + sin(p.y * 2.3 + sin(p.x * 1.9) * 1.1) * 0.3 + sin((p.x + p.y) * 4.7) * 0.12;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Bruit de valeur lissé (0 à 1).
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	// Le filtre de la texture fait lui-même le mélange des quatre cases voisines.
	return textureLod(lattice, (i + u + 0.5) / 256.0, 0.0).r;
}

void vertex() {
	v_albedo = srgb_to_linear(COLOR.rgb);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 col = v_albedo;
	vec2 p = v_world.xz;
	float w = wobble(p);
	float tone = 0.96 + 0.08 * COLOR.a;  // léger écart de teinte par facette
	float rough = 0.95;
	float spec = 0.1;

	// Plaques et grain, seulement sur l'herbe (à plat, sous les sommets).
	float big = vnoise(p * 0.085 + 3.7) * 0.65 + vnoise(p * 0.21 - 8.1) * 0.35;
	float grain = vnoise(p * 2.3) * 0.6 + vnoise(p * 5.3 + 1.3) * 0.4;
	float clump = vnoise(p * 0.6 - 4.0);  // touffes de 1 à 2 m, entre les plaques et le grain
	float grassy = smoothstep(0.68, 0.8, v_up) * (1.0 - smoothstep(26.0, 30.0, v_world.y));
	// La teinte par facette est à moitié ramenée à l'herbe moyenne : ce sont les plaques qui varient, pas les triangles.
	vec3 painted = mix(col, grass_color.rgb * tone, 0.5);
	painted = mix(painted, moss_color.rgb * tone, smoothstep(0.5, 0.74, big) * 0.8);
	painted = mix(painted, dry_color.rgb * tone, smoothstep(0.44, 0.22, big) * 0.6);
	painted *= 0.84 + 0.2 * clump + 0.14 * grain;
	col = mix(col, painted, grassy);

	vec2 uv = (p - pond_center) / path_span + 0.5;
	float dist = texture(path_map, uv).r;
	// Bord de sentier mangé par l'herbe : le grain fin le rend irrégulier.
	float trail = dist + w * 0.16 + (grain - 0.5) * 0.22;
	float aa = fwidth(trail) + 0.01;
	float on_path = 1.0 - smoothstep(0.82 - aa, 0.82 + aa, trail);
	float rim = 1.0 - smoothstep(1.02 - aa, 1.02 + aa, trail);
	col = mix(col, col * vec3(0.86, 0.9, 0.8), rim);
	vec3 dirt = path_color.rgb * tone * (1.0 + 0.05 * w) * (0.93 + 0.12 * grain);
	// Deux ornières de charrette (la distance au milieu est la même des deux côtés).
	float rut = 1.0 - smoothstep(0.05, 0.14, abs(dist - 0.42 + w * 0.03));
	dirt *= 1.0 - 0.2 * rut;
	// Cailloux : petits points clairs, épars.
	vec2 cell = p * 3.2;
	vec2 cid = floor(cell);
	float pebble = step(0.86, hash(cid + 5.0)) * (1.0 - smoothstep(0.08, 0.16, length(fract(cell) - 0.3 - 0.4 * vec2(hash(cid), hash(cid + 2.0)))));
	dirt = mix(dirt, sand_color.rgb * 1.15, pebble * 0.6);
	// Flaques au creux des ornières : sombres et lisses, elles prennent le reflet de la lune.
	// Rares et courtes : deux bruits doivent coïncider.
	float pool = smoothstep(0.7, 0.78, vnoise(p * 0.55 + 17.0)) * smoothstep(0.55, 0.7, vnoise(p * 0.09 - 3.0))
		* smoothstep(0.5, 0.3, dist);
	dirt = mix(dirt, dirt * 0.45, pool * 0.85);
	col = mix(col, dirt, on_path);
	rough = mix(rough, 0.25, pool * on_path);
	spec = mix(spec, 0.45, pool * on_path);

	// Sable : seulement autour de l'étang, jusqu'à une hauteur qui ondule.
	float around = length((p - pond_center) / pond_radii);
	if (around < 1.5) {
		float limit = 0.4 + w * 0.11;
		float ha = fwidth(v_world.y) + 0.004;
		float on_sand = 1.0 - smoothstep(limit - ha, limit + ha, v_world.y);
		vec3 sand = sand_color.rgb * tone;
		float wet = 1.0 - smoothstep(0.07 - ha, 0.07 + ha, v_world.y + w * 0.02);
		sand *= mix(vec3(1.0), vec3(0.78, 0.74, 0.7), wet);
		sand = mix(sand, deep_color.rgb, clamp(-v_world.y * 0.09, 0.0, 0.3));
		col = mix(col, sand, on_sand);
		rough = mix(rough, 0.95, on_sand);
		spec = mix(spec, 0.1, on_sand);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
