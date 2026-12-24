shader_type spatial;
// Eau noire du passage. Le décor est posé une seconde fois, la tête en bas, sous cette nappe : elle le lit à l'écran et le
// brise en rides, avec la lune qui s'y étire et le sillage de la barque.
render_mode unshaded, depth_draw_opaque, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.02, 0.04, 0.05);
uniform vec3 mist_color : source_color = vec3(0.2, 0.26, 0.32);
uniform vec3 moon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 moon_dir = vec3(0.1, 0.35, -1.0);
uniform vec3 boat = vec3(0.0);
uniform vec2 heading = vec2(0.0, -1.0);

varying vec3 at;


void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


vec2 slope(vec2 p) {
	vec2 a = texture(ripple, p * 0.075 + vec2(TIME * 0.010, TIME * 0.016)).xy * 2.0 - 1.0;
	vec2 b = texture(ripple, p * 0.21 - vec2(TIME * 0.017, -TIME * 0.012)).xy * 2.0 - 1.0;
	return a * 0.6 + b * 0.4;
}


void fragment() {
	vec2 n = slope(at.xz) * 0.7;
	// Sillage : deux rides qui s'écartent derrière la barque.
	vec2 off = at.xz - boat.xz;
	float behind = -dot(off, heading);
	float across = dot(off, vec2(-heading.y, heading.x));
	float arm = abs(across) - behind * 0.30;
	float wake = exp(-arm * arm * 5.0) * smoothstep(-0.5, 1.2, behind) * exp(-behind * 0.13);
	n += vec2(-heading.y, heading.x) * sign(across) * wake * 1.6 * sin(arm * 7.0 - TIME * 3.0);
	float far = length(at - CAMERA_POSITION_WORLD);
	vec3 to = (at - CAMERA_POSITION_WORLD) / far;
	float grazing = pow(1.0 - clamp(-to.y, 0.0, 1.0), 4.0);
	vec3 seen = textureLod(screen, SCREEN_UV + vec2(n.x, n.y * 1.8) * 0.030 * clamp(9.0 / far, 0.25, 1.0), 0.6).rgb;
	vec3 up = normalize(vec3(n.x * 0.55, 1.0, n.y * 0.55));
	float glint = pow(clamp(dot(reflect(to, up), normalize(moon_dir)), 0.0, 1.0), 240.0);
	vec3 col = mix(deep, seen, 0.30 + 0.62 * grazing) + moon_color * glint * 0.42 + moon_color * wake * 0.05;
	ALBEDO = mix(col, mist_color, 1.0 - exp(-max(far - 6.0, 0.0) * 0.028));
}
