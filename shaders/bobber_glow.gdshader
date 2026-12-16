shader_type spatial;
// Halo du bouchon lumineux : un carré toujours tourné vers la caméra, éclairage additif.
// Il traverse le brouillard : la nuit, on suit l'antenne de loin. Quand ça mord, il vire au doré
// et lance quatre rayons fins.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.62, 1.0, 0.46, 1.0);
uniform vec4 alert_color : source_color = vec4(1.0, 0.86, 0.36, 1.0);
uniform float alert : hint_range(0.0, 1.0) = 0.0;   // 0 = attente, 1 = touche
uniform float energy : hint_range(0.0, 4.0) = 1.0;
uniform float pulse : hint_range(0.0, 2.0) = 1.0;   // battement, calculé par le script (phase continue)

void vertex() {
	// Toujours face à la caméra, en gardant la taille du carré.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float core = exp(-r * r * 40.0);
	float halo = exp(-r * 5.0) * (1.0 - smoothstep(0.7, 1.0, r));
	float rays = (exp(-abs(d.x) * 55.0) + exp(-abs(d.y) * 55.0)) * (1.0 - smoothstep(0.0, 0.95, r)) * 0.35 * alert;
	vec3 col = mix(glow_color.rgb, alert_color.rgb, alert);
	ALBEDO = col * (core * 1.6 + halo * 0.55 + rays) * energy * pulse;
}
