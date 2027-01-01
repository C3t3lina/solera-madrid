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
uniform vec3 scatter_color : source_color = vec3(1.0, 0.64, 0.5);
uniform float translucency : hint_range(0.0, 1.0) = 0.25;

// 1 = la textura mezcla piel, pelo y ropa: la piel se reconoce por su tono.
uniform float auto_mask : hint_range(0.0, 1.0) = 0.0;
uniform float cloth_roughness : hint_range(0.0, 1.0) = 0.85;
varying float skin;
varying float fuzz;
varying float depth;

group_uniforms Ojos;
// 0 = piel, 1 = ojo: superficie húmeda, brillo pequeño e intenso y sin dispersión.
uniform float eye_mode : hint_range(0.0, 1.0) = 0.0;
// Centro y radio del ojo dentro de la textura de la cabeza. Radio cero: no hay.
uniform vec3 eye_spot = vec3(0.0);
varying float eye;

// Cada persona: claridad de la ropa, giro de su color, moreno de la piel y viveza de la ropa.
instance uniform vec4 person = vec4(1.0, 0.0, 0.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Trama fina: poros en la piel, tejido en la ropa. Solo de cerca; de lejos sería ruido.
float grain(vec2 uv, float is_skin) {
	float pores = value(uv * 620.0) * 0.6 + value(uv * 1250.0) * 0.4;
	vec2 thread = uv * 900.0;
	float weave = 0.5 + 0.25 * (sin(thread.x * 2.0) * sin(thread.y) + sin(thread.y * 2.0) * sin(thread.x));
	return mix(weave, pores, is_skin);
}

// Gira el color alrededor del gris sin cambiar lo claro u oscuro que es.
vec3 turn_hue(vec3 color, float angle) {
	vec3 axis = vec3(0.57735);
	float c = cos(angle);
	return max(color * c + cross(axis, color) * sin(angle) + axis * dot(axis, color) * (1.0 - c), vec3(0.0));
}

void fragment() {
	vec2 uv = UV;
	eye = eye_mode;
	float iris = 0.0;
	float ring = 0.0;
	if (eye_spot.z > 0.0) {
		vec2 from = UV - eye_spot.xy;
		float gap = length(from);
		eye = max(eye, 1.0 - step(eye_spot.z, gap));
		iris = 1.0 - smoothstep(0.0165, 0.0185, gap);
		ring = smoothstep(0.012, 0.0172, gap) * (1.0 - smoothstep(0.0172, 0.0205, gap));
		// La córnea desplaza el iris al mirarlo de lado: parece hundido, no pintado.
		uv += vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) * 0.0035 * iris * eye;
	}
	vec4 base = texture(albedo_tex, uv) * albedo_color;
	base.rgb *= mix(1.0, 1.55 - ring * 1.15, iris * eye) * mix(1.0, 1.0 - ring * 0.35, eye);
	float high = max(base.r, max(base.g, base.b));
	float low = min(base.r, min(base.g, base.b));
	float chroma = (high - low) / max(high, 0.001);
	float warm = smoothstep(0.0, 0.05, base.r - base.g) * smoothstep(-0.01, 0.03, base.g - base.b);
	float tone = warm * smoothstep(0.22, 0.36, chroma) * (1.0 - smoothstep(0.82, 0.94, chroma)) * smoothstep(0.035, 0.11, high);
	skin = mix(1.0, tone, auto_mask) * (1.0 - eye);
	float close = (1.0 - smoothstep(1.2, 4.5, length(VERTEX))) * (1.0 - eye);
	float fine = close > 0.01 ? grain(UV, skin) : 0.5;
	// Solo se cambia lo que es claramente ropa: el pelo y la piel pintados en la misma textura se respetan.
	float dress = (1.0 - skin) * (1.0 - eye) * auto_mask * (1.0 - smoothstep(0.0, 0.001, eye_spot.z));
	vec3 dyed = turn_hue(base.rgb, person.y);
	dyed = max(mix(vec3(dot(dyed, vec3(0.3, 0.59, 0.11))), dyed, person.w), vec3(0.0)) * person.x;
	base.rgb = mix(base.rgb, dyed, dress);
	// La sangre no se reparte por igual: unas zonas de la cara van algo más rojas que otras.
	float blood = value(UV * 9.0 + 3.7) * 0.6 + value(UV * 23.0) * 0.4 - 0.5;
	base.rgb *= mix(vec3(1.0), vec3(1.0 + blood * 0.04, 1.0 - blood * 0.05, 1.0 - blood * 0.05), skin * step(0.001, eye_spot.z));
	base.rgb *= mix(vec3(1.0), vec3(0.84, 0.74, 0.65), person.z * skin);
	ALBEDO = base.rgb * mix(1.0, 0.93 + fine * 0.14, close);
	// Pliegues y poros anchos oscurecen un poco: se leen en el propio relieve.
	vec3 bump = texture(normal_tex, UV).xyz;
	float cavity = clamp(length(bump.xy * 2.0 - 1.0), 0.0, 1.0);
	AO = 1.0 - cavity * 0.4 * (1.0 - eye);
	AO_LIGHT_AFFECT = 0.25;
	// La frente y la nariz brillan más que las mejillas; la ropa, casi nada.
	float oily = roughness - 0.1 * smoothstep(0.35, 0.8, high) * skin + (fine - 0.5) * 0.22 * close;
	float rough = mix(cloth_roughness, oily, skin) * dot(texture(roughness_tex, UV), roughness_channel);
	ROUGHNESS = mix(clamp(rough, 0.08, 1.0), 0.09, eye);
	if (close > 0.01) {
		// Los poros y el hilo también tienen relieve: la luz rasante los descubre.
		vec2 push = vec2(grain(UV + vec2(0.0005, 0.0), skin), grain(UV + vec2(0.0, 0.0005), skin)) - fine;
		bump.xy = clamp(bump.xy - push * mix(0.16, 0.2, skin) * close, 0.0, 1.0);
	}
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - eye);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.3, 0.42, skin), 0.75, eye);
	// Pelusa del tejido: un borde suave que separa la ropa del fondo.
	// En la cara, barba y sombras del párpado también son piel: si dispersaran menos, la penumbra haría manchas.
	depth = max(skin, 0.85 * step(0.001, eye_spot.z));
	fuzz = (1.0 - skin) * (1.0 - eye);
}

float lobe(float ndh, float alpha) {
	float a2 = alpha * alpha;
	float d = ndh * ndh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = clamp(ndl, 0.0, 1.0);
	float soft = sss_strength * (1.0 - eye) * depth;

	// Penumbra más ancha en rojo que en azul. Dividir por (1 + w)² conserva la energía.
	// Con más diferencia entre canales, el borde de la sombra salía rojo sangre a pleno sol.
	vec3 w = scatter_color * soft * 0.45;
	vec3 diffuse = clamp((vec3(ndl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);

	// Contraluz en orejas, nariz y dedos.
	float back = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 4.0);
	diffuse += scatter_color * back * translucency * soft;
	diffuse += fuzz * 0.16 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * clamp(ndl + 0.3, 0.0, 1.0);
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
	float f0 = mix(0.028, 0.045, eye);
	float fresnel = f0 + (1.0 - f0) * pow(1.0 - vdh, 5.0);
	// Punto de luz de la córnea, algo más ancho que el del sol: sin él la mirada parece muerta.
	spec += eye * pow(ndh, 260.0) * 6.0;
	SPECULAR_LIGHT += vec3(spec * visibility * fresnel * lit) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
