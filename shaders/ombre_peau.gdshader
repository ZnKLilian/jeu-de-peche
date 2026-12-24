shader_type spatial;
render_mode unshaded, cull_back;
// La peau d'ombre posée sur le vrai poisson : elle se déchire de la tête à la queue (`torn`, 0 à 1).
// Même ondulation que fish.gdshader, et mêmes variables d'instance dans le même ordre : à garder d'accord avec lui.

uniform float body_length = 1.0;
uniform float wave_amp = 0.075;
uniform float wave_count = 0.9;
uniform float wave_head = 0.06;
uniform float wave_speed = 6.0;
uniform vec3 night : source_color = vec3(0.01, 0.014, 0.02);
uniform vec3 aura = vec3(0.6);
uniform float torn = 0.0;

instance uniform float swim = 0.0;
instance uniform float swim_phase = -1.0;
instance uniform float self_light = 0.05;

varying vec3 local_pos;


float hash(vec3 p) {
	return fract(sin(dot(p, vec3(41.3, 289.1, 113.7))) * 43758.5453);
}


float fog(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)));
	i.z += 1.0;
	vec4 b = vec4(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)));
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}


void vertex() {
	local_pos = VERTEX / body_length;
	float k = clamp(0.5 - local_pos.x, 0.0, 1.3);
	float phase = (swim_phase < 0.0 ? TIME * wave_speed : swim_phase) - k * wave_count * TAU;
	VERTEX += NORMAL * body_length * 0.0035;
	VERTEX.z += wave_amp * swim * (wave_head + (1.0 - wave_head) * k * k) * body_length * sin(phase);
}


void fragment() {
	float grain = 0.65 * fog(local_pos * 11.0) + 0.35 * fog(local_pos * 31.0);
	float left = 0.55 * grain + 0.55 * clamp(0.5 - local_pos.x, 0.0, 1.0) + 0.12 - torn * 1.35;
	if (left < 0.0) {
		discard;
	}
	float ember = smoothstep(0.055, 0.0, left) * step(0.001, torn);
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = night + aura * (edge * 0.35 + ember * 3.0);
}
