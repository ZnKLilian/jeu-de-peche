// Sol low-poly : teinte d'herbe ou de roche par facette (couleur de sommet), puis sable de la rive
// et sentier peints par-dessus avec un bord net, sans suivre les grands triangles du terrain.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 sand_color : source_color;
uniform vec4 path_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec2 pond_center;
uniform vec2 pond_radii;
uniform sampler2D path_map : filter_linear, repeat_disable;  // distance au sentier, en mètres
uniform float path_span = 160.0;

varying vec3 v_albedo;
varying vec3 v_world;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float wobble(vec2 p) {
	return sin(p.x * 1.1 + sin(p.y * 0.9) * 1.3) * 0.5 + sin(p.y * 2.3 + sin(p.x * 1.9) * 1.1) * 0.3 + sin((p.x + p.y) * 4.7) * 0.12;
}

void vertex() {
	v_albedo = srgb_to_linear(COLOR.rgb);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = v_albedo;
	vec2 p = v_world.xz;
	float w = wobble(p);
	float tone = 0.96 + 0.08 * COLOR.a;  // léger écart de teinte par facette

	vec2 uv = (p - pond_center) / path_span + 0.5;
	float trail = texture(path_map, uv).r + w * 0.16;
	float aa = fwidth(trail) + 0.01;
	float on_path = 1.0 - smoothstep(0.82 - aa, 0.82 + aa, trail);
	float rim = 1.0 - smoothstep(1.02 - aa, 1.02 + aa, trail);
	col = mix(col, col * vec3(0.86, 0.9, 0.8), rim);
	col = mix(col, path_color.rgb * tone * (1.0 + 0.05 * w), on_path);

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
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
