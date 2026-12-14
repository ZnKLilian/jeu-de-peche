// Matériau mat à couleurs par sommet, avec balancement au vent (herbe, feuillages, roseaux).
// Le poids du balancement croît avec la hauteur locale du sommet : la base reste fixe.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.07;
uniform float wind_speed = 1.1;
uniform float sway_height = 2.5;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;
uniform float specular_value : hint_range(0.0, 1.0) = 0.12;

varying vec3 v_albedo;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	w *= w;
	float phase = world.x * 0.35 + world.z * 0.27;
	VERTEX.x += sin(TIME * wind_speed + phase) * wind_strength * w;
	VERTEX.z += cos(TIME * wind_speed * 0.8 + phase * 1.3) * wind_strength * 0.5 * w;
	v_albedo = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	ALBEDO = v_albedo;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	METALLIC = 0.0;
}
