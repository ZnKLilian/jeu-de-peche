shader_type spatial;
render_mode cull_back;
// Pêcheur sculpté (tools/pecheur/) : peau, laine, toile cirée, cuir, caoutchouc et laiton peints dans une même texture.
// `matter_texture` : r rugosité, g métal, b ombres de contact, a étoffe (0 à 0,49) ou peau (0,5 à 1).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D matter_texture : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 night_lift : source_color = vec3(0.35, 0.37, 0.41);  // pour ne pas devenir une silhouette noire la nuit
uniform vec3 backlight_cloth : source_color = vec3(0.42, 0.46, 0.55);
uniform vec3 backlight_skin : source_color = vec3(0.40, 0.20, 0.15);


void fragment() {
	vec3 col = texture(albedo_texture, UV).rgb;
	vec4 m = texture(matter_texture, UV);
	float skin = clamp((m.a - 0.5) * 2.0, 0.0, 1.0);
	float cloth = m.a < 0.5 ? m.a / 0.49 : 0.0;
	ALBEDO = col;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	ROUGHNESS = m.r;
	METALLIC = m.g;
	SPECULAR = mix(0.42, 0.18, cloth);
	AO = m.b;
	AO_LIGHT_AFFECT = 0.25;
	// Duvet de la laine et du drap, pris par la lumière rasante.
	RIM = cloth * 0.45;
	RIM_TINT = 0.75;
	BACKLIGHT = mix(backlight_cloth * 0.6, backlight_skin, skin);
	EMISSION = col * night_lift * (0.35 + 0.65 * m.b);
}
