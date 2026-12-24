// Corps de l'ombre de poisson (HaulShade) : ce que chaque trace déforme, puis la nage. Partagé par `ombre` et `ombre_double`.
// Numéros des traces : HaulTreasureData.Trace. UV2.x : morceau (HaulShade.Bit). CUSTOM0.xyz : attache du morceau.

const int SCALES = 0;
const int PLATES = 1;
const int FINS = 2;
const int VEIL = 3;
const int HULL = 4;
const int TOLL = 5;
const int RIBS = 6;
const int LANTERN = 7;
const int TENDRILS = 8;
const int EYES = 9;
const int JAW = 10;
const int CRACK = 11;
const int BELLY = 12;
const int MANE = 13;
const int PEARL = 14;
const int RUNES = 15;
const int CRYSTALS = 16;
const int HEART = 17;
const int GHOSTS = 18;
const int STRINGS = 19;
const int GAZE = 20;
const int SOURCE = 21;

uniform float shape[22];            // la trace dans la chair : elle reste
uniform float swim = 0.6;
uniform float convulse = 0.0;       // 0 à 1 : la peau ne tient plus

varying vec3 rest;                  // place au repos, pour les dessins de la peau
varying flat int bit;
varying float reach;                // 0 à l'attache, 1 au bout


// Bosse douce autour de 0 (`pow` d'un nombre négatif n'est pas défini).
float bump(float x) {
	return exp(-x * x);
}


vec3 swell(vec3 p) {
	float bell = bump((p.x - 0.05) / 0.20);
	p.yz *= 1.0 + 0.20 * shape[HULL] * bell + 0.10 * shape[PLATES] * bell;
	p.y *= 1.0 + (p.y < 0.0 ? 0.48 : 0.06) * shape[BELLY] * bump((p.x - 0.08) / 0.13);
	p.z *= 1.0 + 0.55 * shape[BELLY] * bell;
	return p;
}


vec3 shadow_body(vec3 v, vec3 root, int part, float along, float time) {
	float grow = 1.0;
	if (part == 3 || part == 4) {
		grow = 0.82 + 0.50 * shape[FINS] + (part == 3 ? 1.15 : 0.85) * shape[VEIL];
	} else if (part == 5) {
		grow = shape[CRYSTALS];
	} else if (part == 6) {
		grow = shape[TENDRILS];
	} else if (part == 7) {
		grow = shape[MANE];
	} else if (part == 8 || part == 9) {
		grow = shape[LANTERN];
	} else if (part == 10 || part == 11) {
		grow = shape[JAW];
	}
	vec3 p = swell(root) + (v - root) * grow;
	// La mâchoire du bas s'ouvre autour de sa charnière.
	if (part == 2 || part == 11) {
		float a = -(0.05 + 0.60 * shape[JAW] + 0.10 * shape[JAW] * sin(time * 2.1) + 0.25 * convulse);
		vec2 q = p.xy - vec2(0.385, -0.020);
		p.xy = vec2(0.385, -0.020) + vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
	}
	// Ce qui pend et ce qui flotte.
	if (part == 6 || part == 7 || part == 3 || part == 4) {
		float loose = part == 6 ? 0.055 : (part == 7 ? 0.022 : 0.020 + 0.055 * shape[VEIL]);
		float t = time * (part == 6 ? 2.1 : 3.2) + root.x * 23.0 + root.z * 60.0;
		p += vec3(0.35 * sin(t - along * 3.0), 0.55 * cos(t * 0.8 - along * 3.4), sin(t * 1.1 - along * 4.0)) * loose * along * along * grow;
	}
	float k = clamp(0.5 - p.x, 0.0, 1.3);
	p.z += 0.085 * swim * (0.06 + 0.94 * k * k) * sin(time * 4.6 - k * 5.6);
	p += convulse * 0.012 * vec3(sin(time * 43.0 + p.y * 60.0), sin(time * 51.0 + p.x * 40.0), sin(time * 37.0 + p.x * 55.0));
	return p;
}
