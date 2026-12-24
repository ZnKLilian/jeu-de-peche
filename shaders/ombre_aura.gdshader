shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Halo de brume derrière l'ombre : sans lui, du noir sur la nuit ne se verrait pas.

uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(0.4);
uniform float power = 0.0;


void vertex() {
	// Toujours face à la caméra, taille gardée.
	mat4 face = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(s.x, 0.0, 0.0, 0.0), vec4(0.0, s.y, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float curl = texture(smoke, vec2(a * 2.0 + 0.15 * r, r * 0.45 - TIME * 0.07)).r * texture(smoke, p * 0.4 + vec2(TIME * 0.03, 0.0)).r;
	float body = exp(-r * r * 5.0) * smoothstep(1.0, 0.7, r);
	ALBEDO = tint * body * (0.10 + 1.1 * curl) * power;
}
