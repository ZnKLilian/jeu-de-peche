shader_type spatial;
// La ligne : un fil d'os qui vibre et rougit quand la casse approche.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 calm : source_color = vec3(0.9);
uniform vec3 danger : source_color = vec3(1.0, 0.3, 0.2);
uniform float strain : hint_range(0.0, 1.0) = 0.0;
uniform float shake = 0.0;
uniform float span = 9.0;                // longueur du fil (m)

varying float v;


void vertex() {
	v = VERTEX.y + 0.5;                      // 0 en bas (lanterne), 1 en haut
	float belly = sin(v * PI);
	float amp = (0.018 + 0.05 * strain * strain + 0.10 * shake) * belly;
	VERTEX.x += amp * sin(TIME * 47.0 + v * span * 2.2) + 0.03 * belly * sin(TIME * 1.3 + v * 3.0);
	VERTEX.z += amp * 0.6 * cos(TIME * 39.0 + v * span * 2.7);
}


void fragment() {
	float run = 0.5 + 0.5 * sin(TIME * (6.0 + 14.0 * strain) - v * span * 1.4);   // des éclats courent vers la lanterne
	vec3 col = mix(calm, danger, smoothstep(0.12, 0.40, strain));
	ALBEDO = col * (0.55 + 0.45 * smoothstep(1.0, 0.0, v)) * (1.0 + strain * 1.8 * run);
}
