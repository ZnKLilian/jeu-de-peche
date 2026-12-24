// Fleurs des champs : pétales nervurés que la lumière traverse, qui ploient au vent et sous les rafales (Atmosphere).
// Formes et matières viennent de SmoothMesh : alpha des sommets = numéro de matière (feuille, cire pour le cœur).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float rafale;   // force du vent
global uniform vec2 derive;
uniform float height = 0.34;

varying vec3 tint;
varying float kind;

void vertex() {
	tint = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	kind = COLOR.a * 16.0;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = clamp(VERTEX.y / height, 0.0, 1.2);
	w *= w;
	float phase = world.x * 1.7 + world.z * 1.3;
	float front = rafale * (0.55 + 0.45 * sin(dot(world.xz - derive * 2.2, vec2(0.86, 0.51)) * 0.06));
	float swing = 0.016 * (0.6 + 3.2 * front) * w;
	VERTEX.x += (sin(TIME * 1.9 + phase) + 1.6 * front) * swing;
	VERTEX.z += (cos(TIME * 1.5 + phase * 1.3) * 0.6 + 0.9 * front) * swing;
	VERTEX.xz += sin(TIME * 9.0 + phase * 3.0) * 0.25 * swing * front;
}

void fragment() {
	bool heart = kind > 5.5 && kind < 6.5;
	float s = UV.x / 0.0042;
	float vein = 0.5 + 0.5 * cos(s * TAU) * (1.0 - smoothstep(0.25, 0.6, fwidth(s)));
	ALBEDO = tint * (heart ? 0.95 : 0.78 + 0.26 * vein);
	ROUGHNESS = heart ? 0.9 : 0.62;
	SPECULAR = 0.25;
	BACKLIGHT = heart ? vec3(0.0) : tint * 0.55;
}
