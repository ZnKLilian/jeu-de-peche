// Herbe dense autour de la caméra. Chaque touffe lit la hauteur et la couleur du sol sous elle :
// sa base se fond dans le terrain, sa pointe est plus claire. Elle rétrécit avant de disparaître au loin.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;

global uniform float rafale;   // force du vent (Atmosphere)
global uniform vec2 derive;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D tint_map : source_color, filter_linear, repeat_disable;  // rgb : sol, a : densité
uniform sampler2D path_map : filter_linear, repeat_disable;
uniform vec2 pond_center;
uniform vec2 pond_radii;
uniform float map_span = 380.0;
uniform float path_span = 160.0;
uniform vec3 walker = vec3(0.0, -100.0, 0.0);
uniform float reach_near = 15.0;
uniform float reach_far = 58.0;

varying vec3 v_color;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 p = origin.xz;
	vec2 uv = (p - pond_center) / map_span + 0.5;
	vec4 tint = textureLod(tint_map, uv, 0.0);
	float ground = textureLod(height_map, uv, 0.0).r;
	float trail = textureLod(path_map, (p - pond_center) / path_span + 0.5, 0.0).r;

	float rank = INSTANCE_CUSTOM.x;
	float reach = mix(reach_far, reach_near, sqrt(rank));
	float size = 1.0 - smoothstep(reach * 0.72, reach, distance(p, CAMERA_POSITION_WORLD.xz));
	size *= step(rank * 0.95, tint.a);
	size *= smoothstep(0.85, 1.25, trail);
	size *= smoothstep(0.4, 0.6, ground + (INSTANCE_CUSTOM.y - 0.5) * 0.2);

	vec3 rel = (VERTEX - origin) * size * (0.7 + 0.55 * tint.a);
	float up = COLOR.r * COLOR.r;
	// Les rafales couchent l'herbe par vagues qui courent dans le sens du vent.
	float wave = sin(dot(p - derive * 2.2, vec2(0.86, 0.51)) * 0.19 + sin(p.y * 0.05) * 1.5) * 0.5 + 0.5;
	float gust = wave * (0.5 + 2.6 * rafale);
	float sway = sin(TIME * 2.1 + p.x * 0.9 + p.y * 0.7 + INSTANCE_CUSTOM.z * 2.0);
	rel.xz += vec2(0.8, 0.5) * (gust * 0.09 + sway * 0.025) * up * size;
	// L'herbe s'écarte et se couche sous les pas.
	vec2 away = p - walker.xz;
	float near = (1.0 - smoothstep(0.15, 0.75, length(away))) * step(abs(walker.y - ground), 0.6);
	rel.xz += normalize(away + vec2(0.001)) * near * 0.2 * up;
	rel.y *= 1.0 - near * 0.65;

	VERTEX = vec3(p.x, ground - 0.03, p.y) + rel;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float variation = 0.94 + 0.12 * INSTANCE_CUSTOM.y + 0.06 * COLOR.g;
	vec3 tip = tint.rgb * vec3(1.3, 1.2, 0.95) * (0.95 + 0.17 * wave * (0.35 + rafale));
	v_color = mix(tint.rgb * 0.74, tip * variation, COLOR.r);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = v_color;
	ROUGHNESS = 1.0;
}
