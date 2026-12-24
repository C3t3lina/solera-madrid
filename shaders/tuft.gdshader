shader_type spatial;
// Matas de hierba de los parques. El viento mueve sólo la punta.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec3 root_tone : source_color = vec3(0.1, 0.17, 0.05);
uniform vec3 tip_tone : source_color = vec3(0.36, 0.5, 0.16);

varying float up;
varying float each;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	up = UV.y;
	each = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float sway = sin(TIME * 1.6 + at.x * 0.6 + at.z * 0.4) * 0.05 + sin(TIME * 3.7 + each * 6.0) * 0.015;
	VERTEX.xz += vec2(sway, sway * 0.5) * up * up;
	// Recibe la luz como el suelo, sin caras negras.
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(root_tone, tip_tone * mix(0.8, 1.15, each), up);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = tip_tone * 0.25 * up;
}
