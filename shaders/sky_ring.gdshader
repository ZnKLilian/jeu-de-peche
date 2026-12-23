shader_type spatial;
// Onde de choc dans le ciel : un anneau de feu et de brume qui s'élargit.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.2);
uniform float grow : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float n = textureLod(smoke, vec2(a * 0.3183, grow * 0.3), 3.5).r;
	float r = length(p) + (n - 0.5) * 0.16;
	float at = 0.94 * (1.0 - pow(1.0 - grow, 2.6));
	float ring = exp(-pow((r - at) * mix(34.0, 11.0, grow), 2.0));
	float wake = smoothstep(at, at - 0.35, r) * smoothstep(at - 0.75, at, r) * 0.30 * n;
	float fade = pow(1.0 - grow, 1.4);
	ALBEDO = tint * (ring * 1.8 + wake);
	ALPHA = clamp(fade * smoothstep(1.0, 0.92, length(p)), 0.0, 1.0);
}
