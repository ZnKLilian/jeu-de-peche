shader_type spatial;
// Œil du Guetteur : globe humide, iris de braise, pupille ronde qui se dilate, paupières de peau, lueur autour.
// Données par œil (INSTANCE_CUSTOM) : rang d'ouverture, graine, part de l'œil dans le carré.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 iris : source_color = vec3(1.0, 0.2, 0.1);
uniform float eye_fill = 2.0;
uniform float eye_open = 0.6;
uniform float agitation = 0.0;
uniform vec2 gaze = vec2(0.0);
uniform float haze = 0.2;
uniform float dim = 1.0;

varying flat vec3 data;


void vertex() {
	data = INSTANCE_CUSTOM.xyz;
}


void fragment() {
	float seed = data.y;
	float on = clamp(eye_fill - data.x, 0.0, 1.0);
	// Chaque œil cligne à son rythme, et tressaille quand il s'agite.
	float period = mix(4.0, 11.0, seed);
	float blink = smoothstep(0.0, 0.025, abs(fract(TIME / period + seed * 7.0) - 0.5));
	float lid = on * eye_open * blink;
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * 3.2;
	float tilt = (seed - 0.5) * 1.1 * step(1.5, data.x);
	p = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * p;
	// Fente des paupières : ronde grande ouverte, en amande mi-close.
	float top = 0.95 * lid * sqrt(max(1.0 - p.x * p.x * 0.98, 0.0));
	float inside = smoothstep(0.0, 0.07, top - abs(p.y + 0.06 * (1.0 - lid))) * step(abs(p.x), 1.0) * step(0.01, lid);
	vec2 look = gaze * vec2(0.26, 0.20) + 0.05 * agitation * vec2(sin(TIME * 21.0 + seed * 40.0), cos(TIME * 17.0 + seed * 60.0));
	vec2 q = p - look;
	float r = length(q);
	float a = atan(q.y, q.x);
	float fibre = 0.72 + 0.28 * sin(a * 17.0 + seed * 30.0) * sin(a * 29.0 - seed * 20.0);
	float pupil = mix(0.30, 0.17, agitation) * (1.0 + 0.08 * sin(TIME * 1.3 + seed * 9.0));
	vec3 col = vec3(0.10, 0.012, 0.010) * (1.0 - 0.6 * length(p));                       // globe sombre et injecté
	float ring = smoothstep(0.80, 0.62, r) * smoothstep(pupil, pupil + 0.07, r);
	col = mix(col, iris * mix(3.4, 0.9, smoothstep(pupil, 0.75, r)) * fibre, ring);
	col += vec3(1.0, 0.8, 0.7) * 0.9 * smoothstep(0.13, 0.05, length(p - vec2(-0.26, 0.34))) * smoothstep(0.3, 0.6, lid);
	col *= smoothstep(0.0, 0.30, top - abs(p.y));                                          // ombre des paupières
	float d = length(p);
	float halo = (exp(-d * d * 0.9) * 0.26 + exp(-d * 1.4) * 0.14) * lid * smoothstep(3.2, 2.2, d);
	ALBEDO = mix(iris * 1.1, col, inside) * dim;
	ALPHA = clamp(max(inside, halo) * (1.0 - haze * 0.5), 0.0, 1.0);
}
