shader_type spatial;
render_mode cull_back;
// Chose arrachée au fond (tools/tresors/) : matières peintes, eau qui ruisselle dessus, lueurs qui battent.
// `matter_texture` : r rugosité, g métal, b ombres de contact, a lueur.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D matter_texture : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 night_lift : source_color = vec3(0.42, 0.46, 0.52);  // la nuit ne doit pas en faire des silhouettes
uniform vec3 moon : source_color = vec3(0.45, 0.58, 0.72);        // liseré de lune sur l'eau qui coule
uniform float glow_power = 2.2;
uniform float glow_beat = 0.0;     // part de la lueur qui bat comme un cœur

instance uniform float wet = 1.0;      // 1 : il sort de l'eau, 0 : sec
instance uniform float strain = 0.0;   // 0 à 1 : la matière tremble avant de céder
instance uniform float dim = 0.0;      // 1 : la lumière l'a quitté

varying vec3 world_pos;
varying vec3 shape_pos;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}


float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}


void vertex() {
	shape_pos = VERTEX;
	VERTEX += NORMAL * strain * 0.006 * sin(TIME * 71.0 + VERTEX.y * 40.0 + VERTEX.x * 23.0);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec3 col = texture(albedo_texture, UV).rgb;
	vec4 m = texture(matter_texture, UV);
	// Filets d'eau : ils descendent, plus rapides sur les pentes raides.
	float around = atan(shape_pos.x, shape_pos.z) * 6.0;
	float run = soft_noise(vec2(around * 2.3, shape_pos.y * 3.0 + TIME * 2.6)) * soft_noise(vec2(around * 5.1 + 7.0, shape_pos.y * 7.0 + TIME * 4.1));
	run = smoothstep(0.30, 0.52, run) * wet;
	ALBEDO = col * (1.0 - 0.28 * wet) + moon * run * 0.10;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 + run * 0.6;
	ROUGHNESS = mix(m.r, min(m.r, 0.26), wet * 0.75) * (1.0 - 0.7 * run);
	METALLIC = m.g;
	SPECULAR = 0.5;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.3;
	RIM = 0.25 + 0.3 * wet;
	RIM_TINT = 0.35;
	float beat = 1.0 - glow_beat * (0.5 - 0.5 * sin(TIME * 3.4 + 1.2 * sin(TIME * 3.4)));
	EMISSION = col * night_lift * (0.30 + 0.70 * m.b) * 0.55 + col * m.a * glow_power * beat * (1.0 - dim) * (1.0 + strain * 1.5);
}
