shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Ce qui monte sous l'eau, vu de la surface : un gouffre noir au bord lumineux qui tourne. Pour la main du Guetteur, il
// s'élargit et des yeux s'y ouvrent.

uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.6, 0.8, 1.0);
uniform vec3 abyss : source_color = vec3(0.004, 0.006, 0.010);
uniform float eyes : hint_range(0.0, 1.0) = 0.0;       // part des yeux ouverts
uniform vec3 eye_tint : source_color = vec3(1.0, 0.12, 0.05);
uniform float whirl = 0.5;
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;


float hash(float n) {
	return fract(sin(n * 91.7) * 47453.5);
}


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float turn = a * 0.15915 + TIME * 0.02 * whirl + (1.0 - r) * 0.35 * whirl;
	float n = texture(smoke, vec2(turn * 3.0, r * 0.8 - TIME * 0.12)).r;
	float fine = texture(smoke, vec2(turn * 9.0, r * 2.2 - TIME * 0.31)).r;
	float dark = smoothstep(0.92, 0.45, r + (n - 0.5) * 0.30);
	float rim = exp(-pow((r - 0.70 + (n - 0.5) * 0.22) * 5.5, 2.0)) * (0.35 + 0.9 * fine);
	float core = exp(-r * r * 5.0) * (1.0 - eyes);
	float still = smoothstep(0.02, 0.30, r);   // au centre, le tourbillon se pince : on l'y éteint
	vec3 col = abyss + tint * (rim * 0.34 + core * 0.16) * mix(0.6, 1.0, still) * power;
	col *= 1.0 - 0.72 * eyes;
	vec3 seen = vec3(0.0);
	float cover = 0.0;
	for (int i = 0; i < 22; i++) {
		float k = float(i);
		if (k / 22.0 > eyes) {
			break;
		}
		float ra = 0.14 + 0.60 * sqrt(hash(k + 3.0));
		float an = k * 2.39996;
		vec2 c = vec2(cos(an), sin(an)) * ra;
		float s = mix(0.026, 0.072, hash(k + 11.0));
		vec2 q = (p - c) / s;
		float t = (hash(k + 5.0) - 0.5) * 0.7;
		q = vec2(q.x * cos(t) - q.y * sin(t), q.x * sin(t) + q.y * cos(t));
		q.y *= 0.62;   // vus de biais : étirés pour rester des yeux
		float open = smoothstep(k / 22.0, k / 22.0 + 0.06, eyes) * (0.12 + 0.88 * step(0.06, fract(TIME * 0.21 + hash(k))));
		// Amande : deux arcs qui se rejoignent aux coins.
		float lid = abs(q.y) / max((1.0 - q.x * q.x) * 0.60 * open, 0.001);
		float white = (1.0 - smoothstep(0.80, 1.0, lid)) * step(abs(q.x), 1.0);
		float ir = length(q * vec2(1.0, 0.92));
		float slit = 1.0 - smoothstep(0.05, 0.10, abs(q.x) + 0.10 * q.y * q.y);
		float iris = (1.0 - smoothstep(0.46, 0.56, ir)) * (1.0 - slit);
		float far = 0.45 + 0.55 * hash(k + 17.0);   // certains sont plus profonds que d'autres
		seen += (eye_tint * iris * (0.55 + 1.3 * (1.0 - ir * 1.6)) + eye_tint * vec3(0.16, 0.10, 0.10) * (1.0 - iris) * (1.0 - slit)) * white * far;
		seen += eye_tint * exp(-dot(q, q) * 0.9) * 0.10 * open * far;
		cover = max(cover, white * far);
	}
	col += seen;
	ALBEDO = col;
	ALPHA = clamp(max(dark * mix(0.90, 0.97, eyes), rim * 0.55) + cover, 0.0, 1.0) * smoothstep(0.0, 0.25, power) * smoothstep(1.0, 0.90, r);
}
