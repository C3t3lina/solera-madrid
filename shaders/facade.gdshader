shader_type spatial;
render_mode cull_back;
// Muro con textura en metros reales, sin UV: el dibujo sale de la posición en el mundo.
// El color lo pone cada edificio en sus vértices, así toda la ciudad comparte material.

uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.2;
uniform float average = 0.2;
uniform float contrast = 0.6;
uniform float bump = 1.0;
uniform float grime = 0.35;

varying vec3 place;
varying vec3 facing;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	vec3 right;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec2 m;
	if (a.y > 0.7) {
		right = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, -1.0);
		m = vec2(place.x, -place.z);
	} else if (a.x > a.z) {
		right = vec3(0.0, 0.0, -sign(n.x));
		m = vec2(-place.z * sign(n.x), place.y);
	} else {
		right = vec3(sign(n.z), 0.0, 0.0);
		m = vec2(place.x * sign(n.z), place.y);
	}
	vec2 uv = vec2(m.x, -m.y) / tile;
	float light = dot(texture(tex_color, uv).rgb, vec3(0.3, 0.59, 0.11)) / average;
	float relief = mix(1.0, light, contrast);
	// Manchas amplias y churretes de lluvia: rompen la repetición.
	float patchy = noise(m * 0.35) * 0.6 + noise(m * 1.3) * 0.4;
	float drip = noise(vec2(m.x * 2.6, m.y * 0.22)) * noise(vec2(m.x * 9.0, m.y * 0.5));
	float splash = smoothstep(1.1, 0.0, place.y) * (0.5 + 0.5 * noise(m * 3.0));
	float dirt = clamp(patchy * 0.35 + drip * 0.9 + splash, 0.0, 1.0) * grime;
	ALBEDO = COLOR.rgb * relief * mix(vec3(1.0), vec3(0.52, 0.48, 0.43), dirt);
	vec3 t = texture(tex_normal, uv).xyz * 2.0 - 1.0;
	vec3 bent = normalize(right * t.x * bump + up * t.y * bump + n * max(t.z, 0.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ROUGHNESS = clamp(texture(tex_rough, uv).r * 0.5 + 0.45, 0.0, 1.0);
	SPECULAR = 0.3;
}
