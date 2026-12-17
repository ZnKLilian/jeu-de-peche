// Faisceau rouge qui part d'un œil de la silhouette du ciel : cône additif, plus dense au cœur,
// poussière qui dérive dans la lumière, fondu doux là où il touche le sol ou l'eau.
// Le maillage est un cône de hauteur 1 : y = +0,5 à l'œil, -0,5 au bout, enfoui sous le sol.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 beam_color : source_color;
uniform float strength = 0.3;
instance uniform float gain = 1.0;  // propre à chaque faisceau : discret quand il balaie, plein quand il vise
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying float along;      // 0 à l'œil, 1 au bout (sous le sol)
varying vec3 world_pos;

void vertex() {
	along = 0.5 - VERTEX.y;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Bords doux : le cône est dense quand on le traverse en son milieu, vide sur ses flancs.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, 1.2);
	// Fil brûlant au centre du faisceau : il se lit de loin, même sur un fond clair.
	float hot = pow(facing, 10.0);

	// Fondu de contact : s'éteint dans les 3 derniers mètres avant ce qui est derrière.
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth_raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	scene.xyz /= scene.w;
	float soft = clamp((VERTEX.z - scene.z) / 4.0, 0.0, 1.0);

	// Poussière qui monte lentement dans la lumière.
	float dust = 0.72 + 0.28 * sin(world_pos.y * 0.45 - TIME * 0.7 + sin(world_pos.x * 0.21 + TIME * 0.25) * 2.0
		+ cos(world_pos.z * 0.17) * 1.5);

	// Plus dense près de l'œil, il s'élargit et pâlit en descendant.
	// (Le cône descend sous le sol jusqu'à along = 1 ; la tache est vers 0,74.)
	float fall = mix(1.0, 0.6, along) * smoothstep(0.0, 0.02, along) * (1.0 - smoothstep(0.74, 0.9, along));
	ALBEDO = beam_color.rgb * (1.0 + 1.4 * hot);
	ALPHA = clamp(strength * gain * core * soft * dust * fall, 0.0, 1.0);
}
