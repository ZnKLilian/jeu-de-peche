shader_type spatial;
// Plantes, coquilles et cordes d'un lieu sculpté : la couleur est peinte sur les sommets (gouache), leur alpha dit la
// souplesse. Elles ondulent avec l'eau et la lumière de la lune les traverse.
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/descent_eau.gdshaderinc"

uniform bool many = false;
uniform float sway = 0.22;               // balancement (m) au bout le plus souple
uniform float thin = 1.0;                // 1 : feuille traversée par la lumière ; 0 : objet plein
uniform float shade_foot = 0.55;         // pied assombri
uniform float shine = 0.0;               // lumière propre
uniform bool lit_alpha = false;          // l'alpha dit ce qui luit, et non ce qui plie
uniform float flow = 0.0;                // courant : tout se couche vers la droite (m)

varying vec3 at;
varying vec3 face;
varying vec4 info;                       // creux, clarté, hasard, teinte
varying float supple;
varying float lit;


void vertex() {
	info = many ? INSTANCE_CUSTOM : vec4(1.0, 0.75, 0.5, 0.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	supple = lit_alpha ? 0.0 : COLOR.a;
	lit = lit_alpha ? COLOR.a : 1.0;
	float t = TIME * (0.75 + 1.4 * haste) + w.x * 0.45 + w.z * 0.3 + info.z * 5.0;
	float s = supple * supple * sway;
	vec3 push = vec3(sin(t) + 0.35 * sin(t * 2.3 + w.y * 1.4), -0.12 * abs(sin(t)), 0.45 * cos(t * 0.8 + w.y * 0.5)) * s;
	push.xz += vec2(sin(TIME * 1.7 + w.y * 3.0 + info.z * 9.0), cos(TIME * 1.5 + w.y * 2.6)) * supple * sway * 0.10;
	push += vec3(1.0, -0.30, 0.0) * flow * pow(supple, 1.6) * (0.85 + 0.15 * sin(t * 1.9));
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	at = w + push;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
}


void fragment() {
	vec3 n = normalize(face + vec3(0.0, 1e-4, 1e-4)) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 col = COLOR.rgb;
	col *= mix(vec3(0.82, 0.92, 0.95), vec3(1.14, 1.05, 0.86), fract(info.w));
	float ao = info.x * mix(shade_foot, 1.0, lit_alpha ? 1.0 : smoothstep(0.0, 0.35, supple));
	col *= mix(vec3(0.42, 0.54, 0.62), vec3(1.0), ao);
	ALBEDO = col;
	FOG = mist(VERTEX);
	ROUGHNESS = mix(0.45, 0.62, thin);
	SPECULAR = 0.35;
	BACKLIGHT = col * 0.75 * thin;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0) * info.y;
	EMISSION = col * moonlight(at, n, info.y, thin) * (1.0 + 0.35 * thin) + rim_color * rim * 0.035 * (moon + 0.4);
	float live = pulse(glow_beat, at, info.z);
	EMISSION += col * glow_color * floor(info.w) / 15.0 * glow_power * live;
	EMISSION += COLOR.rgb * lit * shine * live;
}
