shader_type spatial;
// Un banc de petits poissons, entièrement animé ici. Chacun suit le même chemin que le guide avec un peu de retard, tient sa
// place dans le banc sans s'y figer, bat de la queue, s'incline dans les virages et s'écarte de la lanterne.
render_mode cull_disabled;

uniform vec3 center = vec3(0.0);
uniform vec3 radii = vec3(4.0, 0.8, 1.6);
uniform float clock = 0.0;               // avancée sur le chemin (radians) ; plus vite quand le banc a peur
uniform float way = 1.0;                 // sens
uniform float phase = 0.0;
uniform vec3 hook = vec3(0.0);
uniform float fear = 0.0;
uniform vec3 back : source_color = vec3(0.20, 0.25, 0.20);
uniform vec3 flank : source_color = vec3(0.72, 0.76, 0.72);
uniform vec3 belly : source_color = vec3(0.90, 0.88, 0.80);
uniform vec3 water : source_color = vec3(0.2, 0.4, 0.45);
uniform float clarity = 0.5;             // lumière venue du dehors

varying vec3 body;
varying float own;


vec3 way_at(float s) {
	return center + vec3(cos(s) * radii.x * (0.90 + 0.10 * sin(s * 0.41 + phase * 3.0)),
		radii.y * (0.6 * sin(s * 2.0 + phase) + 0.4 * sin(s * 0.63 + phase * 2.0)), sin(s) * radii.z);
}


void vertex() {
	vec4 c = INSTANCE_CUSTOM;            // retard, place de côté, place en hauteur, hasard
	own = c.w;
	body = VERTEX;
	float s = (clock - c.x + 0.05 * sin(clock * 2.6 + own * 44.0)) * way;
	vec3 at = way_at(s);
	vec3 ahead = normalize(way_at(s + 0.05 * way) - at);
	vec3 later = normalize(way_at(s + 0.30 * way) - way_at(s + 0.25 * way));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	float loose = 1.0 + 0.28 * sin(clock * 1.7 + phase * 5.0) + 0.9 * fear;     // le banc se serre et s'ouvre, comme s'il respirait
	vec2 drift = vec2(sin(clock * 3.1 + own * 51.0), cos(clock * 2.7 + own * 37.0)) * 0.10;
	at += side * (c.y * loose + drift.x) + vec3(0.0, c.z * loose * 0.62 + drift.y, 0.0);
	vec3 off = at - hook;
	float d = length(off);
	float push = max(2.1 + 2.0 * fear - d, 0.0);
	vec3 out_ = off / max(d, 0.05);
	at += out_ * push * 0.85;
	ahead = normalize(ahead + out_ * push * 0.55 + vec3(0.0, 0.10 * sin(clock * 2.2 + own * 20.0), 0.0));
	side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	float turn = dot(later - ahead, side) * 1.6 + 0.16 * sin(clock * 2.0 + own * 60.0);     // il s'incline en tournant : le flanc s'allume
	vec3 up = normalize(cross(ahead, side) + side * turn);
	side = normalize(cross(up, ahead));
	float beat = TIME * (9.0 + 5.0 * own + 9.0 * fear) + own * 40.0;
	vec3 v = VERTEX;
	float bend = smoothstep(0.30, -0.62, v.x);
	v.z += sin(beat + v.x * 5.0) * 0.085 * bend;
	NORMAL = normalize(ahead * (NORMAL.x - cos(beat + v.x * 5.0) * 0.4 * bend * NORMAL.z) + up * NORMAL.y + side * NORMAL.z);
	float size = 0.40 * (0.72 + 0.5 * fract(own * 7.7));
	VERTEX = at + (ahead * v.x + up * v.y + side * v.z) * size;
}


void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float h = body.y / 0.15;
	float scales = 0.5 + 0.5 * sin(body.x * 95.0 + 3.14 * floor(body.y * 60.0)) * sin(body.y * 188.0);
	vec3 col = mix(flank, back, smoothstep(0.25, 0.70, h));
	col = mix(col, belly, smoothstep(-0.25, -0.75, h));
	float stripe = exp(-(h - 0.16) * (h - 0.16) * 49.0) * smoothstep(-0.42, -0.2, body.x);
	col *= (0.86 + 0.20 * scales) * mix(1.0, 0.55, stripe * 0.6);
	float fin = step(0.17, abs(body.y)) + step(body.x, -0.44);
	col = mix(col, mix(back, flank, 0.45), clamp(fin, 0.0, 1.0));
	float eye = length((body.xy - vec2(0.385, 0.028)) * vec2(1.0, 1.0));
	col = mix(col, vec3(0.85, 0.78, 0.55), smoothstep(0.036, 0.030, eye));
	col = mix(col, vec3(0.02), smoothstep(0.021, 0.016, eye));
	float shiny = (1.0 - clamp(fin, 0.0, 1.0)) * smoothstep(0.6, 0.1, abs(h));
	ALBEDO = col * (0.85 + 0.3 * own);
	METALLIC = 0.62 * shiny;
	ROUGHNESS = mix(0.55, 0.24, shiny);
	SPECULAR = 0.6;
	float top = clamp((INV_VIEW_MATRIX * vec4(n, 0.0)).y * 0.6 + 0.5, 0.0, 1.0);
	float rim = pow(clamp(1.0 - abs(dot(n, VIEW)), 0.0, 1.0), 2.5);
	EMISSION = col * water * clarity * (0.20 + 0.75 * top) + water * rim * 0.16 * clarity;
}
