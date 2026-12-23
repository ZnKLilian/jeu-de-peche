// Décor texturé qui bouge au vent (arbres, buissons, roseaux). Même balancement que lowpoly_wind.
// Les normales des feuillages sont arrondies vers l'extérieur de l'arbre : on les garde telles quelles
// des deux côtés d'une feuille, sinon les feuilles vues de dos deviennent des éclats sombres.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.0;
uniform vec3 backlight : source_color = vec3(0.3);
global uniform float rafale;   // force du vent (Atmosphere)
global uniform vec2 derive;
uniform float wind_strength = 0.07;
uniform float wind_speed = 1.1;
uniform float sway_height = 2.5;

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
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = texture(albedo_texture, UV).rgb * brightness;
	BACKLIGHT = backlight;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
