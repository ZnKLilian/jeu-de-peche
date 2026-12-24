shader_type spatial;
// Sol, racines, pierres et bois d'un lieu sculpté (tools/descente/). Trois matières peintes : ce qui est raide, ce qui est
// à plat, et la mousse qui gagne où il y a de la clarté. Masques portés par les sommets : creux, clarté, mousse, arêtes.
render_mode cull_back;

#include "res://shaders/descent_eau.gdshaderinc"

uniform sampler2D steep_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steep_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flat_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flat_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 4.2;                // mètres par motif
uniform bool along = false;              // la matière suit les uv (racines, bois) au lieu d'être projetée
uniform bool many = false;               // répété : creux et clarté viennent de chaque exemplaire
uniform float moss_amount = 1.0;
uniform float ember = 0.0;               // ce qui luit au fond des fentes (sève, sang)
uniform float breathe = 0.0;             // le sol se gonfle (m)
uniform float vary = 0.0;                // écart de teinte d'un exemplaire à l'autre
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 at;
varying vec3 face;
varying vec4 mask;
varying float lamp;                      // lueur reçue, calculée d'avance
varying float own;


void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX += NORMAL * 0.0001;   // sa propre passe de profondeur : sans elle, le sol disparaît quand l'anticrénelage est coupé
	if (breathe > 0.0) {
		VERTEX += NORMAL * breathe * (0.5 + 0.5 * haste) * sin(TIME * (0.9 + 2.0 * haste) - at.y * 0.5 + at.z * 0.3);
	}
	mask = COLOR;
	lamp = along ? COLOR.a : UV.x;
	own = 0.5;
	if (many) {
		lamp = floor(INSTANCE_CUSTOM.w) / 15.0;
		own = fract(INSTANCE_CUSTOM.w);
		mask = vec4(INSTANCE_CUSTOM.xy, 0.35 + 0.5 * INSTANCE_CUSTOM.z, 0.5);
		mask.x *= 0.72 + 0.28 * smoothstep(-0.5, 0.3, NORMAL.y);
	}
}


// Relief projeté sur l'axe porté par `n`, rendu dans le monde.
vec3 bump(vec3 t, vec3 n, vec3 right, vec3 up) {
	vec2 b = t.xy * 2.0 - 1.0;
	return right * b.x + up * b.y;
}


void fragment() {
	vec3 n = normalize(face + vec3(0.0, 1e-4, 1e-4));
	vec4 col;
	vec3 lean;
	float rough;
	vec3 side = pow(abs(n), vec3(4.0));
	vec2 uy = at.xz / tile;
	if (along) {
		col = texture(steep_c, UV);
		vec3 r = texture(steep_n, UV).xyz;
		vec3 px = dFdx(at);
		vec3 py = dFdy(at);
		vec2 tx = dFdx(UV);
		vec2 ty = dFdy(UV);
		vec3 T = normalize(px * ty.y - py * tx.y + vec3(1e-6));
		lean = bump(r, n, T, normalize(cross(n, T)));
		rough = r.z;
	} else {
		// On ne lit que les faces utiles : c'est ce que le sol coûte de plus cher.
		float w = smoothstep(0.15, 0.85, side.x / max(side.x + side.z, 0.001));
		col = vec4(0.0);
		lean = vec3(0.0);
		rough = 0.0;
		if (abs(n.y) < 0.90) {
			if (w > 0.0) {
				vec3 rx = texture(steep_n, vec2(at.z, -at.y) / tile).xyz;
				col += texture(steep_c, vec2(at.z, -at.y) / tile) * w;
				lean += bump(rx, n, vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 0.0)) * w;
				rough += rx.z * w;
			}
			if (w < 1.0) {
				vec3 rz = texture(steep_n, vec2(at.x, -at.y) / tile).xyz;
				col += texture(steep_c, vec2(at.x, -at.y) / tile) * (1.0 - w);
				lean += bump(rz, n, vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0)) * (1.0 - w);
				rough += rz.z * (1.0 - w);
			}
		}
		if (abs(n.y) > 0.20) {
			vec4 cy = n.y > 0.0 ? texture(flat_c, uy) : texture(steep_c, uy);     // un plafond garde la matière des parois
			vec3 ry = n.y > 0.0 ? texture(flat_n, uy).xyz : texture(steep_n, uy).xyz;
			float lying = abs(n.y) < 0.90 ? smoothstep(0.40, 0.60, abs(n.y) + (cy.a - col.a) * 0.16) : 1.0;
			col = mix(col, cy, lying);
			lean = mix(lean, bump(ry, n, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0)), lying);
			rough = mix(rough, ry.z, lying);
		}
	}
	col.rgb *= tint * mix(1.0 - vary, 1.0 + vary, own);
	vec2 um = (abs(n.y) > 0.55 ? at.xz : (side.x > side.z ? at.zy : at.xy)) / 2.6;
	vec4 cm = texture(moss_c, um);
	float moss = mask.z * 0.85 + n.y * 0.42 + (cm.a - 0.5) * 0.22 + (0.5 - col.a) * 0.16 - 0.50;
	moss = smoothstep(0.10, 0.26, moss) * moss_amount;
	col.rgb = mix(col.rgb, cm.rgb, moss);
	if (moss > 0.0) {
		lean = mix(lean, bump(texture(moss_n, um).xyz, n, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0)), moss);
	}
	rough = mix(rough, 0.92, moss);
	vec3 wn = normalize(n + (lean - n * dot(lean, n)) * 1.25);
	float ao = mask.x;
	vec3 paint = col.rgb * mix(vec3(0.46, 0.56, 0.66), vec3(1.0), ao);     // les creux sont froids
	float ridge = along || many ? 0.0 : (mask.w - 0.5) * 2.0;               // arêtes frottées de clair, plis plus sombres
	paint *= 1.0 + 0.55 * max(ridge, 0.0) + 0.45 * min(ridge, 0.0);
	paint += vec3(0.055, 0.05, 0.035) * smoothstep(0.25, 0.9, ridge);
	ALBEDO = paint;
	FOG = mist(VERTEX);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	AO = mix(0.25, 1.0, ao);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * (0.25 + 0.75 * mask.y);
	EMISSION = paint * moonlight(at, wn, mask.y, 0.0) + rim_color * rim * 0.055 * (moon + 0.4);
	float live = pulse(glow_beat, at, own);
	EMISSION += paint * glow_color * lamp * glow_power * live;
	if (ember > 0.0) {
		EMISSION += glow_color * smoothstep(0.24, 0.03, col.a) * (1.0 - moss) * ember * live * ao;
	}
}
