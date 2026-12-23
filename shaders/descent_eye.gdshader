shader_type spatial;
// Prototype de la descente : œil de la Gueule, qui s'ouvre et suit l'hameçon.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform vec4 iris : source_color = vec4(1.0, 0.22, 0.08, 1.0);
uniform float seed = 0.0;


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y *= 1.35;
	float lid = 0.92 * open * (1.0 - p.x * p.x);
	float inside = smoothstep(0.0, 0.05, lid - abs(p.y));
	vec2 q = p - gaze * 0.28;
	float r = length(q);
	float a = atan(q.y, q.x);
	float fibre = 0.75 + 0.25 * sin(a * 23.0 + seed) * sin(a * 41.0 - seed);
	vec3 col = mix(iris.rgb * 1.7, iris.rgb * 0.18, smoothstep(0.08, 0.72, r)) * fibre;
	float slit = smoothstep(0.02, 0.07, abs(q.x) - 0.085 * (1.0 - smoothstep(0.0, 0.62, abs(q.y))));
	col *= slit;
	col *= smoothstep(0.0, 0.25, lid - abs(p.y));
	float halo = exp(-dot(p, p) * 2.2) * 0.35 * open;
	ALBEDO = mix(iris.rgb, col, inside);
	ALPHA = max(inside, halo * (1.0 - smoothstep(0.8, 1.0, length(UV * 2.0 - 1.0))));
}
