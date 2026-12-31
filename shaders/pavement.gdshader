shader_type spatial;
// Losas de la acera medidas en metros del mundo: casan entre tramos y no se estiran nunca.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/wet.gdshaderinc"

uniform sampler2D slabs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// R sombra de las juntas, G aspereza, B manchas grandes.
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float patch_m = 3.2;
uniform float bumps = 0.8;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(mat3(inverse(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.0));
	BINORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * vec3(0.0, 0.0, -1.0));
}

void fragment() {
	vec2 uv = spot.xz / patch_m;
	vec3 mask = texture(orm, uv).rgb;
	// En la acera el agua se queda menos que en la calzada.
	float pool = puddle_at(spot.xz + 40.0) * 0.7;
	vec3 normal = texture(relief, uv).rgb;
	if (pool > 0.0) {
		vec2 tilt = ripples(spot.xz, TIME) * smoothstep(30.0, 8.0, -VERTEX.z) * 0.22;
		normal.xy = mix(normal.xy, vec2(0.5) + vec2(tilt.x, -tilt.y), pool);
	}
	// Manchas de varios metros, para que no se note que la losa se repite.
	float stains = texture(orm, spot.xz / 23.0).b * 0.6 + texture(orm, spot.zx / 9.7 + 0.37).b * 0.4;
	ALBEDO = texture(slabs, uv).rgb * tint * mix(0.60, 1.0, stains) * mix(1.0, 0.6, wetness) * mix(1.0, 0.72, pool);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = bumps * mix(1.0, 0.6, wetness);
	AO = mask.r;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(mix(mask.g, 0.22 + mask.g * 0.15, wetness), 0.05, pool);
	SPECULAR = mix(0.35, 0.55, wetness);
}
