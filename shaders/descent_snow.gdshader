shader_type spatial;
// Poussières en suspension : invisibles dans le noir, elles s'allument près de la lanterne et prennent la teinte de la zone.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.5);
uniform vec3 tint : source_color = vec3(0.4, 0.6, 0.6);
uniform vec3 hook = vec3(0.0);
uniform float ambient = 0.10;

varying vec3 at;


void vertex() {
	at = MODEL_MATRIX[3].xyz;
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}


void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float d = distance(at, hook);
	ALBEDO = tint * ambient + lamp * 1.1 * exp(-d * d * 0.055);
	ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.6) * COLOR.a;
}
