shader_type spatial;
// Racine vivante : elle sort de la paroi et se tend vers la ligne quand le risque de casse monte.
// Le tube est modelé droit, le long de +Z local ; COLOR.r = place le long du tube (0 à la paroi, 1 à la pointe).
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 glow : source_color = vec3(1.0, 0.3, 0.1);
uniform float glow_energy = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
instance uniform float reach = 0.0;      // 0 rentrée, 1 tendue
instance uniform float seed = 0.0;


void vertex() {
	float u = COLOR.r;
	float stretch = mix(0.18, 1.0, reach);
	float curl = (1.0 - reach) * 2.4 + 0.35;
	float t = TIME * (0.7 + 0.9 * reach) + seed * 6.28;
	vec3 p = VERTEX;
	p.z *= stretch;
	p.x += u * u * (sin(t + u * 4.0) * 0.55 + sin(t * 0.6 + seed) * curl * 0.35);
	p.y += u * u * (cos(t * 0.8 + u * 3.2 + seed) * 0.55 + curl * 0.45 * sin(seed * 9.0));
	VERTEX = p;
}


void fragment() {
	vec4 c = texture(skin, UV);
	vec3 r = texture(relief, UV).xyz;
	ALBEDO = c.rgb * tint;
	ROUGHNESS = r.z;
	NORMAL_MAP = vec3(r.xy, 1.0);
	EMISSION = glow * c.a * glow_energy * (0.5 + 0.9 * reach) + glow * smoothstep(0.75, 1.0, COLOR.r) * 0.25 * reach;
}
