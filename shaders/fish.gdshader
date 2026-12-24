shader_type spatial;
render_mode cull_back;
// Poisson sculpté (tools/poissons/) : ondulation de la nage, peau peinte avec son relief, reflets nacrés, nageoires que la
// lumière traverse, et robe des mutations.
// `swim` : force de la nage par instance ; `swim_phase` : phase imposée par un script (< 0 : suit le temps).
// Couleur de sommet : r flanc de droite ou de gauche, g nageoire, b normale lue dans la texture, a face externe.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;  // normale dans le repère du poisson
uniform sampler2D matter_texture : hint_default_black, filter_linear_mipmap, repeat_disable;  // r rugosité, g éclat d'argent, b lueur
uniform float body_length = 1.0;
uniform float wave_amp = 0.075;
uniform float wave_count = 0.9;
uniform float wave_head = 0.06;   // part du mouvement gardée au museau
uniform float wave_speed = 6.0;
uniform float roughness = -1.0;   // mutation : rugosité de toute la peau (négative : celle qui est peinte)
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float rim : hint_range(0.0, 1.0) = 0.0;
uniform vec3 pearl : source_color = vec3(0.62, 0.78, 0.86);  // teinte des reflets d'argent vus de biais
uniform float pearl_amount = 0.35;
uniform float glow_power = 1.0;   // force des lueurs peintes
uniform float glow_beat = 0.0;    // et part qui respire
// Mutation : la peinture est relue en trois tons, du creux des écailles aux reflets.
uniform float tint = 0.0;
uniform float tone_level = 0.4;   // clarté moyenne du flanc
uniform vec3 tint_low : source_color = vec3(0.2);
uniform vec3 tint_mid : source_color = vec3(0.5);
uniform vec3 tint_high : source_color = vec3(0.9);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float stars = 0.0;

instance uniform float swim = 0.0;
instance uniform float swim_phase = -1.0;
instance uniform float self_light = 0.05;  // pour ne pas devenir une silhouette noire la nuit

varying vec3 local_pos;
varying float turn;


float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}


vec3 turned(vec3 n, float a) {
	return vec3(n.x * cos(a) - n.z * sin(a), n.y, n.x * sin(a) + n.z * cos(a));
}


void vertex() {
	local_pos = VERTEX / body_length;
	float k = clamp(0.5 - local_pos.x, 0.0, 1.3);
	float phase = (swim_phase < 0.0 ? TIME * wave_speed : swim_phase) - k * wave_count * TAU;
	float amp = wave_amp * swim * (wave_head + (1.0 - wave_head) * k * k);
	VERTEX.z += amp * body_length * sin(phase);
	// Pente de la courbe (selon x) : la peau tourne avec le corps.
	float slope = amp * wave_count * TAU * cos(phase) - wave_amp * swim * (1.0 - wave_head) * 2.0 * k * sin(phase);
	turn = atan(slope);
	NORMAL = turned(NORMAL, turn);
}


void fragment() {
	vec4 skin = texture(albedo_texture, UV);
	vec3 matter = texture(matter_texture, UV).rgb;
	vec3 painted = texture(normal_texture, UV).rgb * 2.0 - 1.0;
	painted *= COLOR.a < 0.5 ? -1.0 : 1.0;
	painted.z *= COLOR.r < 0.5 ? -1.0 : 1.0;
	vec3 n = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * turned(painted, turn));
	NORMAL = normalize(mix(NORMAL, n, step(0.5, COLOR.b)));
	float fin = COLOR.g;

	vec3 col = skin.rgb;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722)) / max(tone_level, 0.01) * 0.5;
	vec3 robe = mix(mix(tint_low * 0.25, tint_low, smoothstep(0.0, 0.18, lum)), tint_mid, smoothstep(0.12, 0.5, lum));
	robe = mix(robe, tint_high, smoothstep(0.5, 1.0, lum));
	col = mix(col, robe, tint);
	vec3 glow = glow_color * glow_energy * (0.35 + 0.65 * clamp(lum, 0.0, 1.4));
	if (stars > 0.0) {
		vec3 p = local_pos * 46.0;
		vec3 cell = floor(p);
		float h = hash(cell);
		float d = length(fract(p) - 0.5 - 0.25 * (vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0)) - 0.5));
		float star = step(0.86, h) * smoothstep(0.30 * h, 0.02, d);
		glow += vec3(0.95, 0.9, 1.0) * star * stars * (0.75 + 0.25 * sin(TIME * 2.0 + h * 90.0));
	}
	// Écailles d'argent : elles prennent la teinte de l'eau quand on les voit de biais.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float silver = matter.g * (1.0 - fin);
	col = mix(col, col * mix(vec3(1.0), pearl * 1.6, 1.0 - facing), silver * pearl_amount * 2.0 * (1.0 - tint));
	ALBEDO = col;
	ROUGHNESS = clamp(roughness < 0.0 ? matter.r : mix(matter.r, roughness, 0.75), 0.05, 1.0);
	METALLIC = max(metallic * (1.0 - fin), silver * 0.55);
	SPECULAR = 0.5;
	RIM = max(rim, 0.18 * silver);
	RIM_TINT = 0.5;
	BACKLIGHT = col * fin * 0.5;
	EMISSION = glow + col * (self_light + matter.b * glow_power * mix(1.0, 0.65 + 0.35 * sin(TIME * 1.7 + local_pos.x * 5.0), glow_beat));
	ALPHA = skin.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
