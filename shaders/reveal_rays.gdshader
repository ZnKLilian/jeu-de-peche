shader_type spatial;
// Gloire derrière le poisson présenté : rayons doux et inégaux qui tournent, halo, poussière d'étincelles.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.0;
uniform float richness : hint_range(0.0, 1.0) = 0.3;     // rang : plus de rayons, plus d'éclat
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;


varying float height;


void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float s1 = texture(smoke, vec2(a * 2.0 + TIME * 0.010, 0.13)).r;
	float s2 = texture(smoke, vec2(a * 5.0 - TIME * 0.017, 0.57)).r;
	float rays = pow(clamp(s1 * 1.25, 0.0, 1.0), 3.0) * 1.3 + pow(clamp(s2 * 1.2, 0.0, 1.0), 5.0) * 1.6 * richness;
	float reach = smoothstep(1.0, 0.12, r + (s1 - 0.5) * 0.25);
	float halo = exp(-r * r * 9.0) * 0.65;
	float mist = texture(smoke, p * 0.4 + vec2(TIME * 0.02, 0.0)).r;
	ALBEDO = tint * (rays * reach * (0.6 + 0.8 * mist) + halo) + vec3(1.0) * halo * 0.25 * richness;
	ALPHA = clamp(strength * smoothstep(1.0, 0.85, r) * smoothstep(0.0, 1.4, height), 0.0, 1.0);  // s'éteint avant l'eau, sans la couper
}
