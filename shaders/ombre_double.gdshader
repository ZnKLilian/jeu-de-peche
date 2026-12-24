shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Doubles de l'ombre (armoire du grenier, miroir sans fond) : un simple liseré, en retard sur elle.

#include "res://shaders/ombre_corps.gdshaderinc"

uniform vec3 tint = vec3(0.6);
uniform float force = 0.0;
uniform float late = 0.4;           // retard sur la nage (s)


void vertex() {
	bit = int(UV2.x + 0.5);
	reach = UV2.y;
	rest = VERTEX;
	VERTEX = shadow_body(VERTEX, CUSTOM0.xyz, bit, reach, TIME - late);
}


void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(NORMAL / max(length(NORMAL), 0.001), VIEW)), 0.0, 1.0), 1.8);
	float sail = bit == 3 || bit == 4 ? 0.45 * max(1.0 - reach * 1.3, 0.0) : 1.0;
	ALBEDO = tint * (0.03 + edge) * sail * force * (0.75 + 0.25 * sin(TIME * 2.3 + rest.x * 14.0 + late * 9.0));
}
