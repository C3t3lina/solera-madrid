shader_type spatial;
// Losas de la acera medidas en metros del mundo: casan entre tramos y no se estiran nunca.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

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
	// Manchas de varios metros, para que no se note que la losa se repite.
	float stains = texture(orm, spot.xz / 23.0).b * 0.6 + texture(orm, spot.zx / 9.7 + 0.37).b * 0.4;
	ALBEDO = texture(slabs, uv).rgb * tint * mix(0.60, 1.0, stains);
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = bumps;
	AO = mask.r;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mask.g;
	SPECULAR = 0.35;
}
