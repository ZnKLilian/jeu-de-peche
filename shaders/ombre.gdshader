shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// L'ombre de poisson de la remontée : rien qu'une silhouette, où chaque chose arrachée au fond laisse sa trace en lumière.

#include "res://shaders/ombre_corps.gdshaderinc"

uniform float lit[22];              // éclat de chaque trace : vif quand elle arrive, puis il couve
uniform vec3 inks[22];              // sa couleur (linéaire)
uniform vec3 night : source_color = vec3(0.01, 0.014, 0.02);
uniform vec3 moon : source_color = vec3(0.45, 0.58, 0.72);
uniform vec3 aura = vec3(0.4);      // dernière couleur reçue
uniform float dim = 0.0;            // 1 : toutes les traces s'éteignent
uniform float sweep = 2.0;          // onde qui parcourt le corps quand il reçoit une trace (0 à 1)
uniform float heat = 0.0;           // tout s'embrase, juste avant l'apparition


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}


float fog(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}


float stroke(float d, float w) {
	float e = fwidth(d) + 0.0001;
	return 1.0 - smoothstep(w, w + e * 1.5, abs(d));
}


// Bords des cellules (pierre, éclats).
float cells(vec2 p) {
	vec2 i = floor(p);
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			float d = length(c + 0.15 + 0.7 * vec2(hash(c), hash(c + 17.0)) - p);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return b - a;
}


// Un œil à fente : r iris, g fente.
vec2 slit_eye(vec2 p, float opened) {
	float lid = 1.0 - smoothstep(0.86, 1.0, length(vec2(p.x, p.y / max(opened * (1.0 - 0.55 * p.x * p.x), 0.02))));
	float slit = 1.0 - smoothstep(0.7, 1.0, length(vec2(p.x / 0.15, p.y / 0.92)));
	return vec2(lid, slit * lid);
}


vec3 marks(vec3 p) {
	vec3 e = vec3(0.0);
	vec2 q = p.xy;
	float flank = smoothstep(0.47, 0.40, q.x) * smoothstep(-0.36, -0.28, q.x);
	if (lit[SCALES] > 0.01) {
		vec2 s = vec2(q.x * 38.0, q.y * 30.0);
		float row = floor(s.x);
		vec2 c = vec2(fract(s.x), fract(s.y + 0.5 * mod(row, 2.0)) - 0.5);
		e += inks[SCALES] * lit[SCALES] * flank * stroke(length(c * vec2(0.9, 1.25)) - 0.62, 0.035) * 0.8;
	}
	if (lit[PLATES] > 0.01) {
		e += inks[PLATES] * lit[PLATES] * flank * (1.0 - smoothstep(0.02, 0.09, cells(q * vec2(17.0, 22.0)))) * 0.8;
	}
	if (lit[HULL] > 0.01) {
		float plank = q.y * 38.0 + 1.2 * q.x * q.x * 20.0;
		float nail = smoothstep(0.16, 0.08, length(vec2(fract(q.x * 14.0) - 0.5, (fract(plank) - 0.5) * 0.4)));
		e += inks[HULL] * lit[HULL] * flank * (stroke(fract(plank) - 0.5, 0.05) * 0.7 + nail);
	}
	if (lit[TOLL] > 0.01) {
		float far = length(q - vec2(0.05, 0.0));
		float ring = pow(max(0.5 + 0.5 * sin(far * 70.0 - TIME * 9.0), 0.0), 7.0);
		e += inks[TOLL] * lit[TOLL] * ring * smoothstep(0.5, 0.05, far);
	}
	if (lit[RIBS] > 0.01) {
		float back = 0.050 - 0.35 * q.x * q.x;
		float bow = q.x + 0.9 * pow(max(back - q.y, 0.0), 1.5) * 3.0;
		float rib = stroke((fract(bow * 24.0) - 0.5) / 24.0, 0.0050) * step(q.y, back) * smoothstep(-0.095, -0.07, q.y) * smoothstep(-0.14, -0.10, q.x)
			* smoothstep(0.33, 0.29, q.x);
		float spine = stroke(q.y - back, 0.0055 + 0.0035 * sin(q.x * 150.0)) * smoothstep(0.36, 0.33, q.x);
		e += inks[RIBS] * lit[RIBS] * max(rib, spine) * 1.1;
	}
	if (lit[BELLY] > 0.01) {
		float seam = q.y + 0.030 + 0.012 * sin(q.x * 26.0);
		float span = smoothstep(-0.10, -0.08, q.x) * smoothstep(0.27, 0.25, q.x);
		float stitch = stroke((fract(q.x * 42.0) - 0.5) / 42.0, 0.0022) * step(abs(seam), 0.016);
		e += inks[BELLY] * lit[BELLY] * span * (stroke(seam, 0.0035) * 1.6 + stitch * 0.8 + 0.35 * exp(-abs(seam) * 60.0));
	}
	if (lit[CRACK] > 0.01) {
		float jag = q.y - 0.012 - 0.030 * (fog(vec2(q.x * 22.0, 3.0)) - 0.5) - 0.018 * (fog(vec2(q.x * 70.0, 9.0)) - 0.5);
		float wide = 0.012 * shape[CRACK] * smoothstep(-0.30, -0.05, q.x) * smoothstep(0.36, 0.14, q.x);
		e += inks[CRACK] * lit[CRACK] * (smoothstep(wide, wide * 0.4, abs(jag)) * 2.2 * step(0.0005, wide) + 0.55 * exp(-abs(jag) * 45.0) * step(0.0005, wide));
	}
	if (lit[RUNES] > 0.01) {
		vec2 s = vec2(q.x * 46.0 + TIME * 0.25, q.y * 40.0);
		vec2 c = floor(s);
		vec2 f = fract(s) - 0.5;
		float h = hash(c);
		float g = max(stroke(f.x + 0.22 * (h - 0.5), 0.055) * step(abs(f.y), 0.32), stroke(f.y - 0.5 * (hash(c + 5.0) - 0.5), 0.055) * step(abs(f.x), 0.28));
		g = max(g, stroke(f.x - f.y * (h * 2.0 - 1.0), 0.05) * step(length(f), 0.30) * step(0.45, hash(c + 9.0)));
		e += inks[RUNES] * lit[RUNES] * flank * g * step(0.22, h) * (0.6 + 0.4 * sin(TIME * 2.0 + h * 30.0));
	}
	if (lit[EYES] > 0.01) {
		vec2 s = q * vec2(11.0, 15.0) + vec2(0.0, 0.5);
		vec2 c = floor(s);
		float h = hash(c + 3.0);
		vec2 f = (fract(s) - 0.5 - 0.22 * (vec2(hash(c + 11.0), hash(c + 23.0)) - 0.5)) / (0.24 + 0.16 * h);
		float blink = smoothstep(0.0, 0.12, abs(fract(TIME * 0.21 + h * 7.0) - 0.5));
		vec2 o = slit_eye(f, 0.62 * shape[EYES] * blink);
		e += inks[EYES] * lit[EYES] * flank * step(0.34, h) * (o.x * 1.3 * (0.45 + 0.55 * length(f)) - o.y * 1.3 * 0.7);
	}
	if (lit[HEART] > 0.01) {
		float beat = pow(max(0.5 + 0.5 * sin(TIME * 5.2 + 1.3 * sin(TIME * 5.2)), 0.0), 2.0);
		float d = length((q - vec2(0.21, -0.030)) * vec2(1.0, 1.15));
		float web = 1.0 - smoothstep(0.0, 0.05, abs(fog(q * 26.0) - 0.5));
		e += inks[HEART] * lit[HEART] * (exp(-d * d * (1500.0 - 700.0 * beat)) * 2.4 + web * exp(-d * 11.0) * (0.25 + 0.9 * beat));
	}
	if (lit[SOURCE] > 0.01) {
		float flow = fog(q * vec2(9.0, 15.0) + vec2(TIME * 0.5, 0.0)) * 0.65 + fog(q * vec2(22.0, 34.0) + vec2(TIME * 0.9, 4.0)) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.055, abs(flow - 0.5));
		e += inks[SOURCE] * lit[SOURCE] * (vein * 1.5 + 0.22 * flow);
	}
	if (lit[GAZE] > 0.01) {
		vec2 f = (q - vec2(0.06, 0.004)) / vec2(0.125, 0.105);
		vec2 o = slit_eye(f, 0.80 * shape[GAZE]);
		float r = length(f * vec2(1.0, 0.84));
		float ray = 0.6 + 0.4 * sin(atan(f.y, f.x) * 34.0 + 3.0 * fog(f * 9.0));
		vec3 iris = inks[GAZE] * (0.55 + 1.5 * ray * smoothstep(0.62, 0.15, r)) * (1.0 - 0.75 * smoothstep(0.52, 0.66, r));
		e = mix(e, iris * (1.0 - o.y), o.x * min(lit[GAZE] * 1.6, 1.0));
	}
	// L'œil du poisson : un point mort, tant que la nacre ne l'a pas rempli.
	float d = length(q - vec2(0.405, 0.020));
	float pearl = lit[PEARL];
	e = mix(e, vec3(0.0), smoothstep(0.024, 0.018, d));
	e += moon * 0.35 * smoothstep(0.0065, 0.004, d) + inks[PEARL] * pearl * (smoothstep(0.017, 0.012, d) * 1.8 + 0.7 * exp(-d * 45.0));
	return e;
}


void vertex() {
	bit = int(UV2.x + 0.5);
	reach = UV2.y;
	rest = VERTEX;
	VERTEX = shadow_body(VERTEX, CUSTOM0.xyz, bit, reach, TIME);
}


void fragment() {
	// Aux bords des triangles, l'anticrénelage peut sortir de 0 à 1 : une puissance d'un nombre négatif ferait une tache blanche.
	float far = clamp(reach, 0.0, 1.0);
	vec3 n = NORMAL / max(length(NORMAL), 0.001);
	float edge = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	float haze = fog(rest.xy * 24.0 + vec2(TIME * 0.7, -TIME * 0.5));
	vec3 light = mix(moon * 0.55, aura, 0.55);
	vec3 col = night + light * edge * (0.25 + 0.9 * haze);
	vec3 e = vec3(0.0);
	float gone = 0.0;
	if (bit <= 2) {
		e = marks(rest);
		if (bit > 0) {
			// Le fond de la gueule rougeoie.
			e += inks[JAW] * lit[JAW] * smoothstep(0.012, 0.0, abs(rest.y + 0.018)) * 0.6;
		}
	} else if (bit <= 4) {
		float ray = pow(max(0.5 + 0.5 * cos(UV.x * TAU * 11.0), 0.0), 5.0);
		col += light * ray * 0.10 * (0.4 + far);
		e = inks[FINS] * lit[FINS] * ray * (0.35 + 0.65 * far) + inks[VEIL] * lit[VEIL] * (0.16 + 0.5 * far * haze);
		// Les bords se défont en fumée.
		gone = smoothstep(0.62, 1.0, far) * (0.55 + 0.25 * shape[VEIL]);
	} else if (bit == 5) {
		e = inks[CRYSTALS] * max(lit[CRYSTALS], 0.45) * (0.25 + 1.3 * edge + 0.55 * far) * step(0.02, shape[CRYSTALS]);
	} else if (bit == 6) {
		e = inks[TENDRILS] * max(lit[TENDRILS], 0.25) * (0.08 + 0.9 * pow(far, 5.0));
	} else if (bit == 7) {
		e = inks[MANE] * max(lit[MANE], 0.35) * (0.12 + 0.75 * far) * (0.6 + 0.4 * sin(UV.y * 40.0));
	} else if (bit == 8) {
		e = light * 0.10;
	} else if (bit == 9) {
		e = inks[LANTERN] * max(lit[LANTERN], 0.8) * (1.6 + 0.3 * sin(TIME * 7.0));
	} else {
		col = mix(col, moon * 0.75, 0.75 * shape[JAW]);
	}
	if (haze < gone) {
		discard;
	}
	float wave = bump((length(rest.xy - vec2(0.05, -0.08)) - sweep * 0.75) * 13.0) * step(sweep, 1.0) * (1.0 - sweep);
	ALBEDO = col + e * (1.0 - dim) * (1.0 + 0.8 * convulse) + aura * (wave * 1.5 + heat * (0.35 + 1.2 * smoothstep(0.55, 0.85, fog(rest.xy * 17.0 + 3.0))));
}
