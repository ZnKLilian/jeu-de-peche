shader_type spatial;
// Ciel du passage : la nuit qui s'éclaircit vers l'horizon, la lune voilée, des nappes de brume, quelques étoiles. Sous
// l'horizon il se répète à l'envers, pour que l'eau le reflète.
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never;

uniform vec3 air : source_color = vec3(0.2, 0.26, 0.32);
uniform vec3 night : source_color = vec3(0.03, 0.04, 0.07);
uniform vec3 moon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 moon_dir = vec3(0.1, 0.35, -1.0);
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

varying vec3 dir;


void vertex() {
	dir = VERTEX;
}


void fragment() {
	vec3 d = normalize(vec3(dir.x, abs(dir.y), dir.z));
	float a = atan(d.x, d.z) * 0.1591549;
	float n = texture(noise_map, vec2(a * 3.0 + TIME * 0.002, d.y * 1.3)).r * 0.6 + texture(noise_map, vec2(a * 7.0 - TIME * 0.003, d.y * 3.1)).r * 0.4;
	float low = exp(-d.y * 3.4);
	vec3 col = mix(night, air, clamp(low + (n - 0.5) * 0.55 * (0.35 + low), 0.0, 1.0));
	float m = clamp(dot(d, normalize(moon_dir)), 0.0, 1.0);
	float disc = smoothstep(0.99925, 0.99955, m);
	col += moon_color * (pow(m, 900.0) * 0.55 + pow(m, 60.0) * 0.30 + pow(m, 9.0) * 0.12) * (0.55 + 0.7 * n);
	col = mix(col, moon_color * (0.95 + 0.35 * n), disc * (0.75 + 0.25 * n));
	vec2 cell = floor(vec2(a * 260.0, d.y * 90.0));
	float star = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(vec2(a * 260.0, d.y * 90.0)) - 0.5;
	col += moon_color * smoothstep(0.985, 1.0, star) * exp(-dot(f, f) * 26.0) * (1.0 - low) * (0.5 + 0.5 * sin(TIME * 1.3 + star * 700.0)) * 0.8;
	ALBEDO = col;
}
