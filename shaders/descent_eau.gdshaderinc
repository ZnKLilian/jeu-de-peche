// Lumière d'un lieu sculpté sous l'eau : la lune qui descend de la surface (clarté calculée d'avance dans chaque point du
// décor), ses reflets mouvants, et un liseré froid qui détache les formes. Partagé par le sol, les pierres et les plantes.
uniform vec3 moon_color : source_color = vec3(0.62, 0.86, 0.92);
uniform vec3 moon_dir = vec3(-0.25, 0.92, -0.30);    // d'où vient la lune
uniform float moon = 1.0;                             // force
uniform float ripples = 1.0;                          // reflets mouvants
uniform float origin_y = 0.0;                         // hauteur de la surface de la carte
uniform float haste = 0.0;                           // frénésie : tout s'affole
uniform vec3 glow_color : source_color = vec3(1.0);   // lueur de la zone, peinte d'avance sur le décor
uniform float glow_power = 1.0;
uniform int glow_beat = 0;                            // 0 fixe, 1 respire, 2 bat comme un coeur, 3 vacille
global uniform vec3 abyss_deep;
global uniform vec3 abyss_light;
global uniform float abyss_height;
uniform vec3 rim_color : source_color = vec3(0.3, 0.6, 0.65);



// Brume : proche, elle voile ; loin, tout se perd dans la clarté du fond (même calcul que descent_abyss), sans bord visible.
vec4 mist(vec3 view) {
	float far = length(view);
	vec2 p = view.xy / max(-view.z, 0.1) * vec2(1.0545, -1.8125);
	vec2 c = vec2(p.x * 0.85, p.y + abyss_height * 0.75);
	vec3 back = abyss_deep + abyss_light * exp(-dot(c, c) * 1.5) * 0.92;
	return vec4(back, 1.0 - exp(-0.030 * far) * (1.0 - smoothstep(17.0, 33.0, far)));
}


float pulse(int kind, vec3 at, float own) {
	if (kind == 1) {
		return 0.72 + 0.28 * sin(TIME * (0.9 + 2.0 * haste) + at.y * 0.8 + at.x * 0.5 + own * 6.28);
	}
	if (kind == 2) {   // deux coups, puis un silence ; l'onde descend
		float t = fract(TIME * (0.55 + 0.7 * haste) + at.y * 0.045);
		return 0.42 + 1.1 * exp(-(t - 0.12) * (t - 0.12) * 196.0) + 0.7 * exp(-(t - 0.30) * (t - 0.30) * 144.0);
	}
	if (kind == 3) {
		return 0.86 + 0.10 * sin(TIME * 7.3 + own * 40.0 + at.x * 3.0) + 0.07 * sin(TIME * 13.1 + own * 70.0 + at.y * 5.0);
	}
	return 1.0;
}


float caustic(vec2 p) {
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		p += vec2(sin(p.y * 1.7 + TIME * 0.45 + k * 2.1), cos(p.x * 1.5 - TIME * 0.38 + k * 1.3)) * 0.55;
		a += 1.0 / (0.12 + abs(sin(p.x * 1.4 + k) + cos(p.y * 1.4 - k)));
	}
	return pow(clamp(a * 0.085, 0.0, 1.0), 2.6);
}


// `sky` : part de ciel vue d'ici ; `leaf` : 1 pour une feuille que la lumière traverse.
vec3 moonlight(vec3 at, vec3 n, float sky, float leaf) {
	float depth = origin_y + 2.6 - at.y;
	float fall = exp(-max(depth, 0.0) * 0.105);
	float d = dot(n, normalize(moon_dir));
	float lit = mix(clamp(d * 0.72 + 0.28, 0.0, 1.0), 0.40 + 0.60 * abs(d), leaf);
	float net = 0.0;
	if (ripples > 0.0) {
		net = caustic((at.xz + at.y * moon_dir.xz * 0.6) * 0.62) * ripples * exp(-max(depth, 0.0) * 0.16) * clamp(n.y * 0.7 + 0.45 + 0.3 * leaf, 0.0, 1.0);
	}
	return moon_color * moon * sky * fall * (lit + net * 2.4);
}
