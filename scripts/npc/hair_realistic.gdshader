shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Pelo en láminas: dos brillos a lo largo del mechón (Kajiya-Kay) y contraluz en las puntas.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cut = 0.32;

varying vec3 strand;

void vertex() {
	strand = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// De lejos el recorte se come los mechones finos: se compensa con el nivel de detalle.
	float level = max(0.0, textureQueryLod(albedo_tex, UV).x);
	float alpha = tex.a * (1.0 + level * 0.25);
	// Borde tramado: funde las puntas en vez de cortarlas con tijera.
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (alpha < mix(cut * 0.6, cut * 1.5, dither)) {
		discard;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.5;
	SPECULAR = 0.3;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}

float ray(vec3 t, vec3 h, float power) {
	float th = dot(t, h);
	return smoothstep(-1.0, 0.0, th) * pow(sqrt(max(0.0, 1.0 - th * th)), power);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.35) / 1.35, 0.0, 1.0);
	float back = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0);
	// Entre mechones la sombra es porosa, no un corte negro.
	float shade = mix(ATTENUATION, 1.0, 0.45 * step(0.001, ATTENUATION + wrap));
	DIFFUSE_LIGHT += (wrap * 0.85 + back * 0.5) * shade * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	vec3 first = normalize(strand + NORMAL * 0.12);
	vec3 second = normalize(strand - NORMAL * 0.18);
	float shine = ray(first, h, 90.0) * 0.1 + ray(second, h, 22.0) * 0.07;
	SPECULAR_LIGHT += shine * clamp(ndl * 0.7 + 0.3, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR;
}
