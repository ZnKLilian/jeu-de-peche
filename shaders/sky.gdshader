// Ciel peint : dégradé franc, horizon clair, disque solaire doux et halo chaud.
shader_type sky;

uniform vec4 top_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 horizon_color : source_color;
uniform vec4 sun_color : source_color;
uniform float sun_size = 0.045;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon_color.rgb, mid_color.rgb, smoothstep(0.0, 0.2, h));
	col = mix(col, top_color.rgb, smoothstep(0.12, 0.75, h));
	if (LIGHT0_ENABLED) {
		float a = acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0));
		col += sun_color.rgb * 0.28 * exp(-a * 3.2);
		col = mix(col, sun_color.rgb * 1.9, 1.0 - smoothstep(sun_size, sun_size * 1.25, a));
	}
	COLOR = col;
}
