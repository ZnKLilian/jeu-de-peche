// Matériau mat à couleurs par sommet, avec balancement au vent (herbe, feuillages, roseaux).
// Le poids du balancement croît avec la hauteur locale du sommet : la base reste fixe.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float rafale;   // force du vent (Atmosphere)
global uniform vec2 derive;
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
	// La rafale traverse la carte : les arbres se courbent l'un après l'autre, dans le sens du vent.
	float front = rafale * (0.55 + 0.45 * sin(dot(world.xz - derive * 2.2, vec2(0.86, 0.51)) * 0.06));
	float swing = wind_strength * (0.55 + 2.3 * front) * w;
	VERTEX.x += (sin(TIME * wind_speed * 1.25 + phase) + 1.5 * front) * swing;
	VERTEX.z += (cos(TIME * wind_speed + phase * 1.3) * 0.5 + 0.9 * front) * swing;
	VERTEX.xz += sin(TIME * 7.0 + VERTEX.zx * 6.0 + phase) * 0.12 * swing * front;
	v_albedo = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	ALBEDO = v_albedo;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	METALLIC = 0.0;
}
