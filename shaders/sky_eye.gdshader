shader_type spatial;
// Un oeil du Guetteur ouvert dans le ciel : une déchirure de fumée noire, des paupières, un globe injecté, un iris
// de braise qui tourne, une pupille cernée de feu. Il porte un multiplicateur ; sa couleur dit sa rareté.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 iris : source_color = vec3(1.0, 0.25, 0.1);
uniform vec3 ember : source_color = vec3(1.0, 0.75, 0.4);
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float power = 1.0;               // éclat, bref sursaut quand il s'ouvre
uniform float dilate = 0.0;              // pupille qui se dilate
uniform vec2 gaze = vec2(0.0);
uniform float seed = 0.0;
// Yeux spéciaux (0 ou 1, `drip` monte avec le temps) :
uniform float twin = 0.0;                // deux iris dans le même œil
uniform float drip = 0.0;                // le sang coule de la paupière
uniform float coin = 0.0;                // pupille carrée, comme une vieille monnaie percée
uniform float blind = 0.0;               // globe laiteux, sans pupille
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;


void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * 2.4;
	float n1 = texture(smoke, p * 0.13 + vec2(TIME * 0.021, -TIME * 0.034) + seed).r;
	float n2 = texture(smoke, p * 0.31 - vec2(TIME * 0.045, TIME * 0.02) + seed * 1.7).r;

	// Déchirure : l'air noircit autour, en lambeaux.
	float d = length(p * vec2(0.62, 1.0));
	float torn = smoothstep(1.55, 0.35, d + (n1 - 0.5) * 1.5) * smoothstep(0.0, 0.25, open);

	// Paupières.
	float lid = open * (0.90 + 0.10 * sin(TIME * 0.7 + seed * 9.0));
	float upper = lid * 0.92 * pow(max(1.0 - p.x * p.x * 0.62, 0.0), 0.85) + (n2 - 0.5) * 0.05;
	float lower = lid * 0.70 * pow(max(1.0 - p.x * p.x * 0.62, 0.0), 1.10);
	float edge = min(upper - p.y, p.y + lower);
	float inside = smoothstep(0.0, 0.05, edge) * step(abs(p.x), 1.27);

	// Globe et veines.
	vec2 q = p - gaze * vec2(0.30, 0.22);
	q.x = mix(q.x, (abs(q.x) - 0.40) * 1.45, twin);
	q.y *= 1.0 + 0.45 * twin;
	float r = length(q);
	float a = atan(q.y, q.x);
	float hole = mix(r, max(abs(q.x), abs(q.y)) * 1.25, coin);   // distance au bord de la pupille
	float vein = pow(1.0 - abs(texture(smoke, vec2(a * 0.32 + seed, r * 0.25)).r - 0.5) * 2.0, 9.0);
	vec3 col = vec3(0.045, 0.006, 0.007) + iris * 0.22 * vein * smoothstep(0.55, 1.1, r);

	// Iris : trois anneaux de fibres qui tournent en sens contraires.
	float f1 = texture(smoke, vec2(a * 0.955 + TIME * 0.02 + seed, r * 0.35)).r;
	float f2 = texture(smoke, vec2(a * 2.228 - TIME * 0.035, r * 0.6 + seed)).r;
	float fibre = pow(clamp(f1 * 0.75 + f2 * 0.65, 0.0, 1.4), 2.4);
	float pupil = mix(0.20, 0.36, dilate);
	float ring = smoothstep(0.66, 0.56, r) * smoothstep(pupil, pupil + 0.03, hole);
	vec3 fire = mix(ember * 1.7, iris * 0.95, smoothstep(pupil, 0.50, r));
	col = mix(col, fire * (0.12 + 1.35 * fibre), ring);
	col += ember * 1.8 * exp(-pow((hole - pupil - 0.012) * 42.0, 2.0));                    // couronne de feu
	col += iris * 0.9 * exp(-pow((r - 0.60) * 20.0, 2.0));                                 // cerne
	col *= 1.0 - smoothstep(pupil, pupil - 0.05, hole) * 0.97;
	col += ember * coin * ring * 2.2 * pow(max(cos(a * 2.0 - TIME * 1.6), 0.0), 24.0);     // éclat qui tourne sur le métal
	vec3 milk = mix(vec3(0.20, 0.22, 0.22), vec3(0.72, 0.74, 0.70), smoothstep(0.75, 0.1, r + (n1 - 0.5) * 0.5));
	col = mix(col, milk * (0.55 + 0.5 * n2) + iris * 0.10 * vein, blind);
	col += vec3(1.0, 0.9, 0.8) * 1.4 * smoothstep(0.075, 0.02, length(p - vec2(-0.20, 0.27) - gaze * 0.1));   // reflet humide
	col *= smoothstep(0.0, 0.24, edge) * 0.85 + 0.15;                                        // ombre des paupières

	// Lueur : halo, et un trait de lumière à l'horizontale.
	float halo = exp(-d * d * 1.1) * 0.55 + exp(-d * 2.1) * 0.35;
	float flare = exp(-abs(p.y) * 15.0) * exp(-abs(p.x) * 0.95) * 0.75;
	float border = smoothstep(2.35, 1.5, length(p));
	vec3 light = iris * (halo * (0.55 + 0.6 * n1) + flare * clamp(power - 0.6, 0.0, 3.0)) * open * power;
	float rim = exp(-abs(edge) * 24.0) * open;

	vec3 outside = light + ember * rim * 1.1 * power;
	ALBEDO = mix(outside, col * power, inside);
	float veil = clamp(torn * 0.80, 0.0, 1.0);
	// Larmes de sang : des filets inégaux sous la paupière, une goutte au bout.
	if (drip > 0.0) {
		float cell = floor(p.x * 5.5);
		float h = fract(sin(cell * 12.9 + seed * 78.2) * 43758.5);
		float cx = (cell + 0.5) / 5.5;
		float lip = -open * 0.66 * pow(max(1.0 - cx * cx * 0.62, 0.0), 1.10);
		float tip = lip - drip * (0.15 + 1.15 * h * h);
		float wide = mix(0.020, 0.040, smoothstep(tip + 0.22, tip + 0.03, p.y));
		float run = smoothstep(wide, wide * 0.4, abs(p.x - cx)) * step(tip, p.y) * step(p.y, lip + 0.05) * step(abs(cx), 1.05) * step(0.25, h);
		ALBEDO = mix(ALBEDO, iris * (0.55 + 0.6 * n2) + vec3(0.5) * smoothstep(0.012, 0.0, abs(p.x - cx + 0.008)) * 0.4, run);
		inside = max(inside, run);
	}
	ALPHA = clamp(max(inside, max(veil, max(light.r, max(light.g, light.b)) * 0.9 + rim)) * border, 0.0, 1.0);
}
