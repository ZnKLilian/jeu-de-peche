shader_type spatial;
// Le fond du gouffre : une clarté lointaine de la couleur de la zone, qui monte d'en bas ou tombe d'en haut,
// des nappes de brume qui dérivent, et des rais de lumière.
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;

uniform vec3 deep : source_color = vec3(0.02);
uniform vec3 light : source_color = vec3(0.1, 0.3, 0.35);
uniform float glow_height = 0.0;         // -1 : la lumière vient d'en bas, +1 : d'en haut
uniform float rays = 0.0;
uniform float drift = 0.0;
uniform float pulse = 0.0;
uniform sampler2D mist : filter_linear_mipmap, repeat_enable;


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(mist, UV * vec2(1.3, 0.8) + vec2(TIME * (0.006 + 0.03 * drift), TIME * 0.004)).r;
	float m = texture(mist, UV * vec2(2.7, 1.9) - vec2(TIME * (0.010 + 0.05 * drift), 0.0)).r;
	vec2 c = vec2(p.x * 0.85, p.y + glow_height * 0.75);
	float halo = exp(-dot(c, c) * 1.5);
	float veil = 0.55 + 0.75 * n * m * 2.0;
	float beam = 0.0;
	if (rays > 0.0) {
		float a = atan(p.x, 1.9 - p.y * -1.0) * 9.0;
		beam = pow(clamp(0.5 + 0.5 * sin(a * 2.3 + TIME * 0.13) * sin(a * 3.7 - TIME * 0.09), 0.0, 1.0), 2.2) * smoothstep(1.1, -0.9, p.y) * rays;
	}
	ALBEDO = deep + light * (halo * veil * (1.0 + 0.5 * pulse) + beam * 0.8);
}
