shader_type spatial;
// Regard d'un oeil : une colonne de lumière brumeuse, de l'oeil (UV.y = 0) jusqu'à l'eau (UV.y = 1).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.3, 0.15);
uniform float strength = 0.0;
uniform float seed = 0.0;
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;


void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float core = exp(-x * x * 26.0) * 0.55;
	float body = exp(-x * x * 5.0) * smoothstep(1.0, 0.7, abs(x));
	float n = texture(smoke, vec2(UV.x * 0.5 + seed, UV.y * 1.6 - TIME * 0.16)).r * texture(smoke, vec2(UV.x * 1.1 - TIME * 0.03, UV.y * 3.0 - TIME * 0.27 + seed)).r;
	float shaft = 0.6 + 0.4 * sin(x * 17.0 + seed * 20.0 + sin(TIME * 0.6) * 2.0);
	ALBEDO = tint * (body * (0.35 + 1.9 * n) * shaft + core);
	ALPHA = clamp(strength * smoothstep(0.0, 0.04, UV.y) * mix(1.0, 0.45, UV.y), 0.0, 1.0);
}
