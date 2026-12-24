shader_type spatial;
// Halos des lueurs d'un lieu sculpté : une seule passe pour toutes (cierges, fenêtres, champignons, fanaux au loin).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/descent_eau.gdshaderinc"

varying float force;


void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	force = INSTANCE_CUSTOM.z * pulse(int(INSTANCE_CUSTOM.x + 0.5), at, INSTANCE_CUSTOM.y);
	mat4 face = mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(at, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}


void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = exp(-r * r * 38.0);
	float veil = pow(clamp(1.0 - r, 0.0, 1.0), 2.4);
	float fog = exp(0.030 * VERTEX.z);
	ALBEDO = COLOR.rgb * COLOR.rgb * (veil * 0.30 + core * 0.75 + vec3(0.10) * core) * force * fog;
}
