shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Couronne d'eau soulevée par ce qui crève la surface : un voile strié qui monte, s'évase, se déchire en langues et retombe.

uniform float grow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.72, 0.82, 0.90);
uniform vec3 deep : source_color = vec3(0.10, 0.17, 0.22);
uniform float flare = 0.9;    // de combien elle s'évase
uniform float seed = 0.0;
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;

varying float high;


void vertex() {
	high = VERTEX.y;
	float up = sin(min(pow(grow, 0.75) * 1.12, 1.0) * PI);
	float a = atan(VERTEX.z, VERTEX.x);
	float lip = 0.70 + 0.18 * sin(a * 5.0 + seed) + 0.12 * sin(a * 11.0 - seed * 2.0);
	float r = 0.60 + 0.45 * sqrt(grow) + flare * high * high * (0.25 + grow);
	VERTEX = vec3(VERTEX.x * r, high * up * lip, VERTEX.z * r);
}


void fragment() {
	float x = UV.x * 4.0 + seed;
	float soft = texture(smoke, vec2(x, high * 0.22 - grow * 0.35)).r;
	float strand = texture(smoke, vec2(x * 1.9 + high * 0.10, high * 0.42 - grow * 0.70)).r;
	float hair = texture(smoke, vec2(x * 5.0, high * 1.3 - grow * 1.3)).r;
	float body = soft * 0.40 + strand * 0.34 + hair * 0.26;
	// Les langues : plus haut et plus tard, il ne reste que les filets les plus denses.
	float cut = mix(0.26, 0.62, high) + grow * 0.16;
	float veil = smoothstep(cut - 0.10, cut + 0.22, body);
	float crest = smoothstep(cut + 0.16, cut + 0.02, body) * veil * high;
	ALBEDO = mix(deep, tint, clamp(0.18 + strand * 0.55 * veil + hair * 0.25 + crest * 1.4, 0.0, 1.0));
	ALPHA = veil * mix(0.50, 0.26, high) * smoothstep(1.0, 0.62, grow) * smoothstep(0.0, 0.05, grow);
}
