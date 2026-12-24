shader_type spatial;
// Hierba del suelo, en metros del mundo: verde donde se riega y pajiza donde no.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D blades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Canal B: manchas grandes (las mismas de la acera).
uniform sampler2D stains : filter_linear_mipmap, repeat_enable;
uniform vec3 lush : source_color = vec3(1.0);
uniform vec3 dry : source_color = vec3(1.0);
uniform float thirst : hint_range(0.0, 1.0) = 0.2;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	float wide = texture(stains, spot.xz / 61.0).b * 0.6 + texture(stains, spot.zx / 17.0 + 0.31).b * 0.4;
	// Dos escalas giradas entre sí, para que no se vea la cuadrícula.
	vec3 near = texture(blades, spot.xz / 2.5).rgb;
	vec3 far = texture(blades, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * spot.xz / 7.3).rgb;
	vec3 grass = mix(near, far, 0.4);
	float parched = smoothstep(0.0, 1.0, thirst * 1.6 - 0.3 + (wide - 0.5) * 1.4);
	float light = dot(grass, vec3(0.3, 0.6, 0.1));
	ALBEDO = mix(grass * lush, light * dry * 2.2, parched) * mix(0.8, 1.15, wide);
	NORMAL_MAP = texture(relief, spot.xz / 2.5).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
