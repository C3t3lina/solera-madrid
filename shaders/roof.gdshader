shader_type spatial;
render_mode cull_back;
// Teja árabe o pizarra dibujadas en metros sobre cualquier faldón.

uniform bool slate = false;

varying vec3 place;
varying vec3 facing;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(facing);
	bool along_x = abs(n.x) > abs(n.z);
	float across = along_x ? place.z : place.x;
	float rise = max(length(n.xz), 0.15);
	float down = place.y / rise;
	vec3 right = along_x ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec2 cell = slate ? vec2(0.3, 0.22) : vec2(0.21, 0.36);
	float row = floor(down / cell.y);
	float shift = slate ? mod(row, 2.0) * 0.5 : 0.0;
	vec2 g = vec2(across / cell.x + shift, down / cell.y);
	vec2 id = floor(g);
	vec2 f = fract(g);
	float near = 1.0 - smoothstep(0.25, 0.8, max(fwidth(g.x), fwidth(g.y)));
	float vary = hash(id);
	vec3 bent = n;
	float cover;
	if (slate) {
		ALBEDO = COLOR.rgb * mix(1.0, 0.72 + 0.5 * vary, near);
		cover = smoothstep(0.0, 0.12, f.y) * smoothstep(0.0, 0.05, f.x);
		bent = normalize(n + right * (vary - 0.5) * 0.12 * near);
		ROUGHNESS = 0.5;
	} else {
		float wave = cos(f.x * TAU);
		bent = normalize(n + right * sin(f.x * TAU) * 0.75 * near);
		ALBEDO = COLOR.rgb * mix(0.85, (0.7 + 0.5 * vary) * (0.72 + 0.28 * (0.5 - 0.5 * wave)), near);
		cover = smoothstep(0.0, 0.14, f.y);
		ROUGHNESS = 0.85;
	}
	ALBEDO *= mix(1.0, 0.68 + 0.32 * cover, near);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	SPECULAR = 0.35;
}
