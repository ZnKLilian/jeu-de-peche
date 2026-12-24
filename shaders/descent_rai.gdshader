shader_type spatial;
// Rai de lune dans l'eau trouble : un voile mince, inégal, qui naît sous la surface et se perd en descendant.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.62, 0.86, 0.92);
uniform float strength = 0.2;
uniform float seed = 0.0;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;


void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float strands = texture(ripple, vec2(UV.x * 0.55 + seed + TIME * 0.008, 0.31 + TIME * 0.012)).r * texture(ripple, vec2(UV.x * 1.7 - seed - TIME * 0.011, 0.72)).r;
	float dust = 0.65 + 0.7 * texture(ripple, vec2(UV.x * 0.8 + seed, UV.y * 1.4 - TIME * 0.02)).r;
	float shape = smoothstep(1.0, 0.25, abs(x)) * smoothstep(0.0, 0.06, UV.y) * pow(1.0 - UV.y, 1.5);
	ALBEDO = tint;
	ALPHA = clamp(smoothstep(0.10, 0.55, strands) * dust * shape * strength, 0.0, 1.0);
}
