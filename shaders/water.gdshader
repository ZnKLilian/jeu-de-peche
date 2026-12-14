// Eau stylisée et mate : vagues à facettes, couleur selon la profondeur,
// écume nette au contact des objets, reflets quasi absents.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

uniform vec4 shallow_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 foam_color : source_color;
uniform float depth_range = 3.0;
uniform float foam_width = 0.07;
uniform float alpha_shallow : hint_range(0.0, 1.0) = 0.5;
uniform float alpha_deep : hint_range(0.0, 1.0) = 0.93;
uniform float wave_height = 0.06;
uniform float wave_scale = 0.35;
uniform float wave_speed = 0.8;
uniform float u_time = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

// Même formule que WaterSurface.wave() côté GDScript (bouchon, nénuphars).
float waves(vec2 p, float t) {
	return sin(p.x * wave_scale + t * wave_speed) * 0.5
		+ sin((p.x * 0.6 + p.y * 0.8) * wave_scale * 1.7 - t * wave_speed * 1.3) * 0.35
		+ sin((p.y * 0.9 - p.x * 0.4) * wave_scale * 2.6 + t * wave_speed * 0.7) * 0.15;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(world.xz, u_time) * wave_height;
}

void fragment() {
	// Facettes : une normale plate par triangle.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) {
		n = -n;
	}
	NORMAL = n;

	// Épaisseur d'eau verticale entre la surface et ce qui est derrière.
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	view_scene.xyz /= view_scene.w;
	vec3 world_scene = (INV_VIEW_MATRIX * vec4(view_scene.xyz, 1.0)).xyz;
	vec3 world_surface = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float thickness = max(world_surface.y - world_scene.y, 0.0);

	float deep = smoothstep(0.0, depth_range, thickness);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, deep);

	// Écume : bande nette qui respire doucement.
	float wobble = sin(world_surface.x * 2.3 + u_time * 1.4) * sin(world_surface.z * 1.9 - u_time * 1.1);
	float foam_edge = foam_width * (1.0 + 0.25 * wobble);
	float foam = 1.0 - step(foam_edge, thickness);

	ALBEDO = mix(col, foam_color.rgb, foam);
	ALPHA = mix(mix(alpha_shallow, alpha_deep, smoothstep(0.0, depth_range * 0.5, thickness)), 1.0, foam);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
