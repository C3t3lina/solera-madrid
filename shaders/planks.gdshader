shader_type spatial;
// Tablas de madera en metros reales, sin texturas.
uniform vec3 tint : source_color = vec3(0.45, 0.3, 0.19);
uniform float width = 0.14;
uniform float length_m = 1.3;
uniform bool along_x = true;
varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 n = abs(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 p = n.y > 0.5 ? at.xz : (n.x > 0.5 ? vec2(at.z, at.y) : at.xy);
	if (!along_x) { p = p.yx; }
	float row = floor(p.y / width);
	float col = floor((p.x + hash(vec2(row, 3.0)) * length_m) / length_m);
	float tone = hash(vec2(row, col));
	float grain = noise(vec2(p.x * 5.0, p.y * 90.0) + tone * 40.0) * 0.6 + noise(vec2(p.x * 18.0, p.y * 240.0)) * 0.4;
	vec2 edge = vec2(fract((p.x + hash(vec2(row, 3.0)) * length_m) / length_m) * length_m, fract(p.y / width) * width);
	float gap = min(min(edge.x, length_m - edge.x), min(edge.y, width - edge.y));
	float seam = smoothstep(0.0, 0.004, gap);
	ALBEDO = tint * (0.72 + tone * 0.34 + (grain - 0.5) * 0.36) * mix(0.35, 1.0, seam);
	ROUGHNESS = 0.5 + grain * 0.25;
	SPECULAR = 0.35;
}
