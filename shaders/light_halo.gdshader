// Halo d'une lampe dans l'air humide de la nuit : disque additif toujours tourné vers la caméra,
// tiré un peu vers elle pour ne pas se couper dans le verre ou le mur, fondu au contact des surfaces
// et effacé au loin (le brouillard ne s'applique pas à un mélange additif).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform vec4 halo_color : source_color;
uniform float intensity = 0.0;
uniform float radius = 0.8;
uniform float fade_end = 80.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist = length(center);
	center += normalize(-center) * min(radius * 0.6, dist * 0.5);
	VERTEX = center + vec3(VERTEX.xy * radius, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r2 = dot(uv, uv);
	// Large lueur douce, cœur plus vif : la lampe « brille » sans éblouir.
	float glow = exp(-r2 * 4.5) * (1.0 - smoothstep(0.7, 1.0, r2));
	float core = exp(-r2 * 38.0);

	float depth_raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth_raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	scene.xyz /= scene.w;
	float soft = clamp((VERTEX.z - scene.z) / max(radius * 0.5, 0.05), 0.0, 1.0);

	float dist = length(VERTEX);
	float fade = (1.0 - smoothstep(fade_end * 0.6, fade_end, dist)) * smoothstep(0.3, 1.2, dist);
	ALBEDO = halo_color.rgb * (1.0 + 1.5 * core);
	ALPHA = clamp(intensity * (glow * 0.75 + core * 0.5) * soft * fade, 0.0, 1.0);
}
