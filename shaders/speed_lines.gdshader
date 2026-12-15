shader_type canvas_item;
// Course ninja : traits de vitesse qui filent depuis le centre de l'écran, et onde de choc au déclenchement.

uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform float ring : hint_range(0.0, 1.0) = 1.0; // 0 = l'onde part du centre, 1 = plus d'onde
uniform float flicker = 16.0; // renouvellements des traits par seconde
uniform float aspect = 1.778;
uniform vec4 tint : source_color = vec4(1.0);

const float LANES = 110.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 d = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(d);
	float lane = (atan(d.y, d.x) / TAU + 0.5) * LANES;
	float id = mod(floor(lane), LANES);
	// Chaque trait change à son propre rythme, pour que l'écran ne clignote pas d'un bloc.
	float tick = floor(TIME * flicker * (0.7 + 0.6 * hash(vec2(id, 3.0))) + hash(vec2(id, 7.0)));
	float rnd = hash(vec2(id, tick));
	float start = mix(0.36, 0.62, hash(vec2(id, tick + 19.0)));
	float grow = smoothstep(start, start + 0.45, r);
	float across = abs(fract(lane) - 0.5) * 2.0;
	float streak = step(0.55, rnd) * grow * (1.0 - smoothstep(grow * 0.6, grow * 0.6 + 0.2, across));
	float halo = smoothstep(0.55, 1.1, r) * 0.16;
	float wave_r = ring * 1.15;
	float wave = (1.0 - smoothstep(0.0, 0.07, abs(r - wave_r))) * (1.0 - ring) * 0.6;
	float a = (streak * 0.6 + halo) * power + wave;
	COLOR = vec4(tint.rgb, clamp(a, 0.0, 0.85) * tint.a);
}
