shader_type spatial;
// Superficie con uso: textura de foto, manchas, chorretones, salpicaduras del suelo, desconchones y cantos gastados.
// Trabaja en coordenadas de la pieza, así no «resbala» en lo que se mueve. COLOR.r marca los cantos (ver Mason._block).
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_rough : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.8);
uniform vec3 under : source_color = vec3(0.62, 0.55, 0.46); // Lo que asoma donde falta la pintura.
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float scale = 0.5; // Repeticiones de la foto por metro.
uniform float relief = 1.0;
uniform float photo = 0.8; // Cuánto pesa el dibujo de la foto sobre el color.
uniform float mottle = 0.25; // Diferencias de tono grandes, como la cal dada a brocha.
uniform float streaks = 0.35;
uniform float splash = 0.5;
uniform float peel = 0.15;
uniform float edge_wear = 0.6;
uniform float fibre = 0.0; // Veta de madera a lo largo de Y.

varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 dx = dFdx(spot);
	vec3 dy = dFdy(spot);
	vec3 stretch = mix(vec3(1.0), vec3(1.0, 0.16, 1.0), fibre);
	vec3 p = spot * scale * stretch;
	vec3 px = dx * scale * stretch;
	vec3 py = dy * scale * stretch;
	vec3 skin = vec3(0.0);
	vec3 bump = vec3(0.0);
	float coarse = 0.0;
	// Solo se leen las caras que se ven: en una caja, una.
	if (w.x > 0.02) {
		vec2 uv = vec2(p.z, -p.y);
		vec2 a = vec2(px.z, -px.y);
		vec2 b = vec2(py.z, -py.y);
		skin += textureGrad(grain_color, uv, a, b).rgb * w.x;
		coarse += textureGrad(grain_rough, uv, a, b).g * w.x;
		vec2 t = textureGrad(grain_normal, uv, a, b).xy * 2.0 - 1.0;
		bump += vec3(0.0, t.y, t.x) * w.x;
	}
	if (w.y > 0.02) {
		vec2 a = px.xz;
		vec2 b = py.xz;
		skin += textureGrad(grain_color, p.xz, a, b).rgb * w.y;
		coarse += textureGrad(grain_rough, p.xz, a, b).g * w.y;
		vec2 t = textureGrad(grain_normal, p.xz, a, b).xy * 2.0 - 1.0;
		bump += vec3(t.x, 0.0, -t.y) * w.y;
	}
	if (w.z > 0.02) {
		vec2 uv = vec2(p.x, -p.y);
		vec2 a = vec2(px.x, -px.y);
		vec2 b = vec2(py.x, -py.y);
		skin += textureGrad(grain_color, uv, a, b).rgb * w.z;
		coarse += textureGrad(grain_rough, uv, a, b).g * w.z;
		vec2 t = textureGrad(grain_normal, uv, a, b).xy * 2.0 - 1.0;
		bump += vec3(t.x, t.y, 0.0) * w.z;
	}
	vec3 mean = textureLod(grain_color, vec2(0.5), 12.0).rgb;
	vec3 drawn = mix(vec3(1.0), clamp(skin / max(mean, vec3(0.02)), 0.0, 2.4), photo);

	// Plano de la cara: `along` corre por la pared, `high` es la altura.
	float along = abs(n.x) > abs(n.z) ? spot.z + n.x * 3.7 : spot.x + n.z * 5.3;
	float upright = 1.0 - smoothstep(0.4, 0.8, abs(n.y));
	vec2 wall = mix(spot.xz, vec2(along, spot.y), upright);
	vec4 big = texture(noise, wall * 0.09);
	vec4 mid = texture(noise, wall * 0.43 + 0.37);
	vec4 fine = texture(noise, wall * 1.9 + 0.11);

	vec3 col = tint * drawn;
	// Cal: cada mano deja un tono.
	col *= mix(1.0, mix(0.72, 1.24, big.r * 0.6 + mid.r * 0.4), mottle * 2.0);
	col = mix(col, col * 0.8 + vec3(dot(tint, vec3(0.33))) * 0.3, smoothstep(0.55, 0.95, mid.g) * mottle);
	// Chorretones que la lluvia baja por la pared.
	float drip = texture(noise, vec2(along * 0.9, spot.y * 0.035 + 0.2)).b * 0.6 + texture(noise, vec2(along * 3.1, spot.y * 0.06)).b * 0.4;
	float stained = smoothstep(0.58, 0.9, drip) * smoothstep(0.2, 0.75, big.g) * upright * streaks;
	col *= mix(vec3(1.0), vec3(0.52, 0.47, 0.4), stained);
	// Barro y humedad al pie.
	float foot = (1.0 - smoothstep(0.02, 0.32 + mid.r * 0.55, spot.y)) * upright * splash;
	col = mix(col, col * vec3(0.5, 0.42, 0.33) + vec3(0.035, 0.028, 0.02), foot * (0.55 + 0.45 * fine.g));

	// Desconchones: mapa de alturas y su pendiente, para que el borde haga sombra.
	float side = COLOR.r * (1.0 - COLOR.g);
	float worn = mid.r * 0.5 + fine.r * 0.28 + big.b * 0.22;
	float limit = 1.0 - peel * 0.62 - foot * 0.14 - side * edge_wear * 0.42;
	float gone = smoothstep(limit, limit + 0.025, worn);
	vec2 e = vec2(0.006, 0.0);
	float wu = texture(noise, (wall + e.xy) * 0.43 + 0.37).r * 0.5 + texture(noise, (wall + e.xy) * 1.9 + 0.11).r * 0.28 + big.b * 0.22;
	float wv = texture(noise, (wall + e.yx) * 0.43 + 0.37).r * 0.5 + texture(noise, (wall + e.yx) * 1.9 + 0.11).r * 0.28 + big.b * 0.22;
	vec2 lip = vec2(smoothstep(limit, limit + 0.025, wu) - gone, smoothstep(limit, limit + 0.025, wv) - gone);
	float near = 1.0 - smoothstep(9.0, 26.0, length(VERTEX));
	vec3 bare = under * mix(vec3(1.0), drawn, 0.9) * mix(0.75, 1.15, fine.g);
	col = mix(col, bare, gone * (metal > 0.5 ? 0.6 : 0.92));

	vec3 run = abs(n.x) > abs(n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 rise = mix(vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 0.0), upright);
	vec3 local = n + bump * relief * mix(1.0, 1.5, gone) + (run * lip.x + rise * lip.y) * 0.9 * near;
	// Ninguna pared es plana del todo.
	local += (run * (mid.r - 0.5) + rise * (mid.g - 0.5)) * 0.07 * (1.0 - metal);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(local, 0.0)).xyz);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = clamp(rough * mix(0.75, 1.15, coarse) + gone * 0.15 - stained * 0.1, 0.05, 1.0);
	METALLIC = metal * (1.0 - gone * 0.5);
	SPECULAR = 0.4;
	AO = 1.0 - foot * 0.2 - length(lip) * 0.25 * near;
	AO_LIGHT_AFFECT = 0.3;
}
