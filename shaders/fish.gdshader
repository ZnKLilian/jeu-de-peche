shader_type spatial;
render_mode cull_disabled;
// Poisson peint : ondulation de la nage (du museau vers la queue) et robe des mutations.
// `swim` : force de la nage par instance ; `swim_phase` : phase imposée par un script (< 0 : suit le temps).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float body_length = 1.0;
uniform float wave_amp = 0.075;
uniform float wave_count = 0.9;
uniform float wave_head = 0.06;   // part du mouvement gardée au museau
uniform float wave_speed = 6.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float rim : hint_range(0.0, 1.0) = 0.0;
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


float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}


void vertex() {
	local_pos = VERTEX / body_length;
	float k = clamp(0.5 - local_pos.x, 0.0, 1.3);
	float phase = (swim_phase < 0.0 ? TIME * wave_speed : swim_phase) - k * wave_count * TAU;
	float amp = wave_amp * swim * (wave_head + (1.0 - wave_head) * k * k);
	VERTEX.z += amp * body_length * sin(phase);
	// Pente de la courbe (selon x) : la peau tourne avec le corps.
	float slope = amp * wave_count * TAU * cos(phase) - wave_amp * swim * (1.0 - wave_head) * 2.0 * k * sin(phase);
	float a = atan(slope);
	NORMAL = vec3(NORMAL.x * cos(a) - NORMAL.z * sin(a), NORMAL.y, NORMAL.x * sin(a) + NORMAL.z * cos(a));
}


void fragment() {
	vec3 col = texture(albedo_texture, UV).rgb;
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
	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.45;
	RIM = rim;
	RIM_TINT = 0.4;
	EMISSION = glow + col * self_light;
}
