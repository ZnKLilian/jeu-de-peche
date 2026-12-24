shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Mèches du pêcheur (tools/pecheur/poils.py) : barbe, cheveux, plumes et franges découpées dans une même image.
// Couleur de sommet : la teinte de la mèche, déjà linéaire.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 night_lift : source_color = vec3(0.35, 0.37, 0.41);


void fragment() {
	vec4 lock = texture(albedo_texture, UV);
	// La découpe garde sa largeur de loin, où les réductions de l'image la grignotent.
	vec2 size = vec2(textureSize(albedo_texture, 0));
	vec2 dx = dFdx(UV) * size;
	vec2 dy = dFdy(UV) * size;
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = lock.a * (1.0 + level * 0.08);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * size;
	ALBEDO = lock.rgb * COLOR.rgb;
	// Les deux faces gardent la normale de la masse : une mèche vue de dos n'est pas noire.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	ANISOTROPY = 0.55;
	BACKLIGHT = ALBEDO * 0.45;
	EMISSION = ALBEDO * night_lift;
}
