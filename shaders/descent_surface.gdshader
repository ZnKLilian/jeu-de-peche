shader_type spatial;
// La surface vue d'en dessous. Au-dessus de soi, une fenêtre ronde sur la nuit et sa lune ; plus loin, l'eau reflète le
// fond comme un miroir sombre. Des rides la brisent en écailles de lumière.
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 sky : source_color = vec3(0.37, 0.61, 0.63);
uniform vec3 moon_color : source_color = vec3(0.85, 0.95, 0.97);
uniform vec3 deep : source_color = vec3(0.05, 0.18, 0.2);
uniform vec3 moon_at = vec3(-10.0, 15.5, -26.0);       // direction de la lune, depuis le milieu de la carte
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;

varying vec3 at;


void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


float swell(vec2 p) {
	return texture(ripple, p * vec2(0.018, 0.034) + vec2(TIME * 0.006, TIME * 0.004)).r * 0.66
		+ texture(ripple, p * vec2(0.055, 0.105) - vec2(TIME * 0.010, -TIME * 0.007)).r * 0.34;
}


void fragment() {
	float e = 0.30;
	float h = swell(at.xz);
	vec2 slope = vec2(swell(at.xz + vec2(e, 0.0)) - h, swell(at.xz + vec2(0.0, e)) - h) / e;
	vec3 n = normalize(vec3(-slope.x * 1.5, 1.0, -slope.y * 1.5));
	vec3 to = normalize(at - CAMERA_POSITION_WORLD);
	float c = dot(to, n);
	float window = smoothstep(0.34, 0.66, c);
	float m = pow(clamp(dot(normalize(to + vec3(slope.x, 0.0, slope.y) * 0.9), normalize(moon_at)), 0.0, 1.0), 60.0);
	float crest = smoothstep(0.60, 0.95, h);
	vec3 up = sky * (0.26 + 0.42 * h) + moon_color * (m * 0.75 + crest * (0.03 + 0.55 * m));
	vec3 mirror = mix(deep, sky, 0.10 + 0.24 * smoothstep(0.46, 0.76, h));
	ALBEDO = mix(mirror, up, max(window, m * 0.8));
	ALPHA = 1.0 - smoothstep(16.0, 44.0, length(at.xz - CAMERA_POSITION_WORLD.xz));   // au loin, elle se perd dans l'eau
}
