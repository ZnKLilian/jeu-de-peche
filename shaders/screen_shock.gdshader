shader_type canvas_item;
// Effets plein écran de la descente et de la remontée : onde qui déforme l'image, franges de couleur, voile teinté,
// bords assombris et traits de vitesse. Tout à zéro, l'image passe telle quelle (le rectangle est alors caché).
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 center = vec2(0.5);
uniform float wave = 0.0;                // avancée de l'onde (0 à 1)
uniform float push = 0.0;                // force de l'onde
uniform float fringe = 0.0;              // franges rouge et bleue
uniform vec4 veil : source_color = vec4(0.0);
uniform float vignette = 0.0;
uniform float streaks = 0.0;
uniform float gray = 0.0;


float hash(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}


void fragment() {
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (SCREEN_UV - center) * ratio;
	float r = length(d);
	vec2 dir = d / max(r, 0.0001) / ratio;
	float front = wave * 1.5;
	float ring = exp(-pow((r - front) * 9.0, 2.0)) * push * (1.0 - wave);
	vec2 uv = SCREEN_UV - dir * ring * 0.075;
	vec2 off = dir * (fringe * 0.012 * (0.3 + r) + ring * 0.012);
	vec3 col = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	col += ring * 0.35 * veil.rgb;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))), gray);
	if (streaks > 0.0) {
		float a = floor(atan(d.y, d.x) * 46.0);
		float s = step(0.80, hash(a + floor(TIME * 18.0))) * smoothstep(0.35, 1.0, r) * streaks;
		col += s * 0.45 * mix(vec3(1.0), veil.rgb, 0.6);
	}
	col = mix(col, veil.rgb * (0.35 + dot(col, vec3(0.5))), veil.a);
	vec2 e = SCREEN_UV * 2.0 - 1.0;
	col *= 1.0 - vignette * smoothstep(0.35, 1.7, dot(e, e));
	COLOR = vec4(col, 1.0);
}
