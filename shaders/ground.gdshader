shader_type spatial;
// Suelo horizontal con textura (asfalto, plaza, bordillo) que se moja con la lluvia.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/wet.gdshaderinc"

uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float repeat = 2.4;
uniform float bumps = 1.05;
uniform float polish = 1.0; // Multiplica la aspereza en seco.
uniform float puddles = 1.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(mat3(inverse(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.0));
	BINORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * vec3(0.0, 0.0, -1.0));
}

void fragment() {
	vec2 uv = UV * repeat;
	float pool = puddle_at(spot.xz) * puddles;
	vec3 normal = texture(relief, uv).rgb;
	float dry = texture(rough, uv).g * polish;
	if (pool > 0.0) {
		vec2 tilt = ripples(spot.xz, TIME) * smoothstep(30.0, 8.0, -VERTEX.z) * 0.22;
		normal.xy = mix(normal.xy, vec2(0.5) + vec2(tilt.x, -tilt.y), pool);
	}
	ALBEDO = texture(skin, uv).rgb * tint * mix(1.0, 0.52, wetness) * mix(1.0, 0.6, pool);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = bumps * mix(1.0, 0.45, wetness);
	ROUGHNESS = mix(mix(dry, 0.2 + dry * 0.12, wetness), 0.07, pool);
	SPECULAR = mix(0.5, 0.65, wetness);
}
