shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Piel y ojos para Forward+ y Mobile. La luz que entra en la piel sale algo más
// lejos y más roja: aquí se aproxima ensanchando la penumbra por canal, sin pasadas extra.

group_uniforms Superficie;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 roughness_channel = vec4(0.0, 1.0, 0.0, 0.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.58;

group_uniforms Dispersion;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.6;
uniform vec3 scatter_color : source_color = vec3(1.0, 0.42, 0.28);
uniform float translucency : hint_range(0.0, 1.0) = 0.25;

// 1 = la textura mezcla piel, pelo y ropa: la piel se reconoce por su tono.
uniform float auto_mask : hint_range(0.0, 1.0) = 0.0;
uniform float cloth_roughness : hint_range(0.0, 1.0) = 0.85;
varying float skin;

group_uniforms Ojos;
// 0 = piel, 1 = ojo: superficie húmeda, brillo pequeño e intenso y sin dispersión.
uniform float eye_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(albedo_tex, UV) * albedo_color;
	ALBEDO = base.rgb;
	float high = max(base.r, max(base.g, base.b));
	float low = min(base.r, min(base.g, base.b));
	float chroma = (high - low) / max(high, 0.001);
	float warm = smoothstep(0.0, 0.05, base.r - base.g) * smoothstep(-0.01, 0.03, base.g - base.b);
	float tone = warm * smoothstep(0.22, 0.36, chroma) * (1.0 - smoothstep(0.82, 0.94, chroma)) * smoothstep(0.035, 0.11, high);
	skin = mix(1.0, tone, auto_mask);
	float rough = mix(cloth_roughness, roughness, skin) * dot(texture(roughness_tex, UV), roughness_channel);
	ROUGHNESS = mix(clamp(rough, 0.08, 1.0), 0.07, eye_mode);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - eye_mode);
	METALLIC = 0.0;
	SPECULAR = mix(0.4, 0.6, eye_mode);
}

float lobe(float ndh, float alpha) {
	float a2 = alpha * alpha;
	float d = ndh * ndh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = clamp(ndl, 0.0, 1.0);
	float soft = sss_strength * (1.0 - eye_mode) * skin;

	// Penumbra más ancha en rojo que en azul. Dividir por (1 + w)² conserva la energía.
	vec3 w = scatter_color * soft * 0.55;
	vec3 diffuse = clamp((vec3(ndl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);

	// Contraluz en orejas, nariz y dedos.
	float back = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 4.0);
	diffuse += scatter_color * back * translucency * soft;
	DIFFUSE_LIGHT += diffuse * ATTENUATION * LIGHT_COLOR / PI;

	// Dos lóbulos: uno ancho de piel y otro fino de grasa. Evita el brillo único del plástico.
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float vdh = clamp(dot(VIEW, h), 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.001, 1.0);
	float alpha = max(ROUGHNESS * ROUGHNESS, 0.004);
	float spec = mix(lobe(ndh, alpha), lobe(ndh, max(alpha * 0.45, 0.004)), 0.25);
	float k = alpha * 0.5;
	float visibility = 0.25 / ((lit * (1.0 - k) + k) * (ndv * (1.0 - k) + k));
	float f0 = mix(0.028, 0.045, eye_mode);
	float fresnel = f0 + (1.0 - f0) * pow(1.0 - vdh, 5.0);
	SPECULAR_LIGHT += vec3(spec * visibility * fresnel * lit) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
