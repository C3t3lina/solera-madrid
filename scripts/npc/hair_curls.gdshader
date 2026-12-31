shader_type spatial;
render_mode cull_back, depth_draw_opaque, shadows_disabled;
// Una capa de pelo rizado. Cada capa sube un poco y conserva menos pelo: juntas hacen volumen.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float height = 0.5;
uniform float reach = 0.022;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	VERTEX += NORMAL * height * reach;
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float light = dot(base, vec3(0.3, 0.6, 0.1));
	// Hay pelo donde la textura es oscura, fuera de la cara, la barba y el interior de la boca.
	float dark = 1.0 - smoothstep(0.05, 0.12, light);
	float side = abs(UV.x - 0.5);
	float scalp = 1.0 - smoothstep(0.40, 0.44, UV.y);
	float face = smoothstep(0.135, 0.15, UV.y) * (1.0 - smoothstep(0.15, 0.185, side));
	float jaw = smoothstep(0.28, 0.32, UV.y) * (1.0 - smoothstep(0.23, 0.26, side));
	float hair = dark * scalp * (1.0 - max(face, jaw));
	// El rizo da vueltas al subir.
	vec2 spot = UV * 150.0;
	vec2 turn = vec2(sin(height * 9.0 + value(spot * 0.4) * 6.0), cos(height * 9.0 + value(spot * 0.4 + 7.0) * 6.0)) * 0.55;
	float curl = value(spot + turn) * 0.65 + value(spot * 2.3 - turn) * 0.35;
	float clump = value(UV * 38.0);
	if (hair < 0.5 || curl < 0.26 + height * 0.42 - clump * 0.14) {
		discard;
	}
	// Más oscuro en la raíz: es lo que da profundidad.
	ALBEDO = mix(base * 0.35, base * 1.5 + 0.006, height * (0.6 + curl * 0.6));
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	AO = 0.35 + 0.65 * height;
}
