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

// Campo sin regar: calvas de tierra, más junto a caminos y muros (canal G del mapa del prado).
uniform sampler2D mask : filter_linear, repeat_disable, hint_default_white;
uniform vec2 field_size = vec2(640.0);
uniform float wild = 0.0;
uniform vec3 soil : source_color = vec3(0.47, 0.37, 0.25);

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
	vec3 skin = mix(grass * lush, light * dry * 2.2, parched) * mix(0.8, 1.15, wide);
	if (wild > 0.0) {
		vec2 at = spot.xz / field_size + 0.5;
		float edge = texture(mask, at).g;
		edge = max(edge, step(0.499, max(abs(at.x - 0.5), abs(at.y - 0.5))));
		edge = max(edge, smoothstep(0.1, 0.3, spot.y)); // Cerros y lomas: fuera del mapa plano.
		float bits = texture(stains, spot.xz / 7.0).b * 0.55 + light * 1.1;
		float bare = smoothstep(0.62, 0.38, bits + edge * 0.42 - (1.0 - wide) * 0.28);
		skin = mix(skin, soil * mix(0.7, 1.35, light * 1.6), bare * 0.85 * wild);
		// Lejos, bancales de distinto cultivo en las lomas.
		float out_there = smoothstep(330.0, 420.0, length(spot.xz));
		vec2 plot = floor(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * spot.xz / vec2(95.0, 62.0));
		float crop = fract(sin(dot(plot, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 field = mix(vec3(0.17, 0.2, 0.07), vec3(0.4, 0.29, 0.17), step(0.55, crop)) * mix(0.8, 1.25, fract(crop * 7.3)) * mix(0.75, 1.2, wide);
		skin = mix(skin, field, out_there * 0.7);
	}
	ALBEDO = skin;
	NORMAL_MAP = texture(relief, spot.xz / 2.5).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
