shader_type spatial;
render_mode cull_back;
// Un solo plano por hueco: dibuja carpintería, persiana, cortinas y una habitación con profundidad.
// INSTANCE_CUSTOM: azar, tipo, persiana bajada (0-1), tono.
// Tipos: 0 vivienda, 1 escaparate, 2 cierre metálico, 3 portal, 4 oficina.

uniform float night = 0.0;
uniform float lit_home = 0.44;
uniform float lit_office = 0.26;
uniform float lit_shop = 0.8;

varying flat vec4 inst;
varying flat vec2 size;
varying vec3 ray;

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	vec3 r = MODEL_MATRIX[0].xyz;
	vec3 u = MODEL_MATRIX[1].xyz;
	size = vec2(length(r), length(u));
	vec3 look = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	ray = vec3(dot(look, r / size.x), dot(look, u / size.y), -dot(look, normalize(MODEL_MATRIX[2].xyz)));
}

// 1 dentro de una franja centrada en c con semiancho w, con bordes suaves según la distancia.
float bar(float x, float c, float w, float soft) {
	return 1.0 - smoothstep(w - soft, w + soft, abs(x - c));
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * size;
	vec2 soft = max(fwidth(p), vec2(0.004));
	float seed = inst.x;
	int kind = int(inst.y + 0.5);
	float tone = inst.w;
	vec3 wood = mix(vec3(0.62, 0.6, 0.55), vec3(0.09, 0.075, 0.06), step(0.5, tone));
	wood = mix(wood, vec3(0.05, 0.1, 0.07), step(0.82, tone));
	vec3 frame_color = wood;
	float frame = 0.0;
	float edge = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y));
	float chance = lit_home;
	float depth = 3.2;
	float solid = 0.0;
	vec3 solid_color = vec3(0.0);
	float solid_rough = 0.7;
	float shade = 0.0;

	if (kind == 0) {
		frame = 1.0 - smoothstep(0.07 - soft.x, 0.07 + soft.x, edge);
		frame = max(frame, bar(p.x, size.x * 0.5, 0.05, soft.x));
		if (size.y > 1.9) {
			frame = max(frame, bar(p.y, size.y - 0.62, 0.035, soft.y));
			// Cuarterón ciego de las puertas de balcón.
			float panel = 1.0 - smoothstep(0.5 - soft.y, 0.5 + soft.y, p.y);
			frame = max(frame, panel);
		}
		float drop = inst.z * size.y;
		if (size.y - p.y < drop) {
			solid = 1.0;
			float slat = fract(p.y / 0.055);
			float fine = 1.0 - smoothstep(0.02, 0.06, soft.y);
			solid_color = mix(vec3(0.68, 0.66, 0.6), vec3(0.3, 0.36, 0.3), step(0.7, hash(seed * 7.0 + 2.0)));
			solid_color *= mix(0.86, 0.68 + 0.4 * slat, fine);
		}
	} else if (kind == 1) {
		chance = lit_shop;
		depth = 4.5;
		frame_color = vec3(0.07, 0.07, 0.075);
		frame = 1.0 - smoothstep(0.06 - soft.x, 0.06 + soft.x, edge);
		float parts = max(1.0, floor(size.x / 1.5 + 0.5));
		float cell = size.x / parts;
		float in_cell = mod(p.x + cell * 0.5, cell);
		frame = max(frame, bar(in_cell, cell * 0.5, 0.03, soft.x));
		frame = max(frame, bar(p.y, size.y - 0.55, 0.03, soft.y));
		frame = max(frame, 1.0 - smoothstep(0.28 - soft.y, 0.28 + soft.y, p.y));
	} else if (kind == 2) {
		solid = 1.0;
		float slat = fract(p.y / 0.1);
		float fine = 1.0 - smoothstep(0.03, 0.09, soft.y);
		solid_color = mix(vec3(0.42, 0.43, 0.43), vec3(0.3, 0.34, 0.36), hash(seed + 4.0)) * mix(0.85, 0.65 + 0.45 * slat, fine);
		solid_rough = 0.45;
	} else if (kind == 3) {
		chance = 1.0;
		depth = 5.0;
		frame = 1.0 - smoothstep(0.1 - soft.x, 0.1 + soft.x, edge);
		frame = max(frame, bar(p.x, size.x * 0.5, 0.06, soft.x));
		frame = max(frame, bar(p.y, size.y - 0.6, 0.05, soft.y));
		frame = max(frame, 1.0 - smoothstep(0.85 - soft.y, 0.85 + soft.y, p.y));
		// Reja del portal.
		float iron = bar(mod(p.x, 0.16), 0.08, 0.012, soft.x);
		frame = max(frame, iron * step(0.85, p.y));
		vec2 q = abs(vec2(mod(p.x, size.x * 0.5) - size.x * 0.25, p.y - 0.47));
		float panel = max(q.x - size.x * 0.14, q.y - 0.24);
		frame_color = wood * (1.0 - 0.35 * bar(panel, 0.0, 0.02, soft.x));
	} else {
		chance = lit_office;
		depth = 6.0;
		frame_color = vec3(0.16, 0.17, 0.18);
		frame = 1.0 - smoothstep(0.035 - soft.x, 0.035 + soft.x, edge);
		frame = max(frame, bar(p.y, 0.85, 0.025, soft.y));
	}

	// Habitación falsa: se corta el rayo de visión con las paredes de una caja.
	vec3 d = normalize(ray);
	d.z = max(d.z, 0.04);
	float side = 0.7;
	float tx = (d.x > 0.0 ? size.x + side - p.x : -side - p.x) / (abs(d.x) < 0.001 ? 0.001 : d.x);
	float head = kind == 0 ? 0.35 : 0.1;
	float ty = (d.y > 0.0 ? size.y + head - p.y : -0.2 - p.y) / (abs(d.y) < 0.001 ? 0.001 : d.y);
	float tz = depth / d.z;
	float hit = min(tz, min(tx, ty));
	vec3 at = vec3(p, 0.0) + d * hit;
	vec3 paint = mix(vec3(0.75, 0.66, 0.5), vec3(0.55, 0.62, 0.62), hash(seed * 3.0 + 1.0));
	vec3 room = paint;
	if (ty < tx && ty < tz) {
		room = d.y > 0.0 ? vec3(0.85) : vec3(0.32, 0.22, 0.14);
	} else if (tz <= tx) {
		// Muebles o estanterías al fondo.
		float unit = kind == 1 ? 0.13 : 0.9;
		vec2 cell_id = floor(vec2(at.x / unit, at.y / (kind == 1 ? 0.38 : 0.8)));
		float item = hash2(cell_id + seed * 31.0);
		float low = kind == 1 ? step(at.y, size.y - 0.9) * step(0.3, hash(seed * 41.0)) : step(at.y, 1.5) * step(0.45, item);
		// Baldas oscuras con género de tonos apagados; de lejos se funden en un color medio.
		vec3 stock = mix(vec3(0.5, 0.4, 0.28), vec3(item, fract(item * 7.3), fract(item * 13.7)) * 0.7 + 0.12, 0.5);
		float shelf = fract(at.y / 0.38);
		stock *= step(0.12, shelf) * (step(shelf, 0.45 + 0.5 * fract(item * 5.1)) * 0.75 + 0.25);
		stock = mix(stock, vec3(0.3, 0.24, 0.18), clamp(soft.x / 0.05, 0.0, 1.0));
		room = mix(paint * 0.9, kind == 1 ? stock : vec3(0.28, 0.19, 0.12), low);
	}
	room *= mix(1.0, 0.45, clamp(at.z / depth, 0.0, 1.0));

	// Cortinas a los lados.
	if (kind == 0 && hash(seed * 11.0) > 0.35) {
		float pull = 0.14 + 0.3 * hash(seed * 5.0);
		float from_side = min(p.x, size.x - p.x) / size.x;
		float cloth = 1.0 - smoothstep(pull - 0.02, pull + 0.02, from_side);
		float fold = 0.8 + 0.2 * sin(p.x * 60.0);
		room = mix(room, vec3(0.82, 0.8, 0.74) * fold, cloth * 0.85);
		shade = cloth;
	}
	float on = step(hash(seed * 17.0 + 3.0), chance);
	vec3 warm = mix(vec3(1.0, 0.72, 0.4), vec3(1.0, 0.88, 0.7), hash(seed * 23.0));
	if (kind == 4) {
		warm = vec3(0.85, 0.93, 1.0);
	}
	float glass = 1.0 - max(frame, solid);
	vec3 inside = room * mix(0.16, 0.42, shade);
	if (kind == 1) {
		inside = room * 0.4;
	}
	ALBEDO = mix(mix(inside * mix(1.0, 0.35, night), frame_color, frame), solid_color, solid);
	ROUGHNESS = mix(mix(0.06, 0.6, frame), solid_rough, solid);
	SPECULAR = mix(0.75, 0.35, max(frame, solid));
	// De día, un poco de luz en las tiendas; de noche, la que esté encendida.
	float power = on * (night * 2.1 + (kind == 1 ? 0.35 : 0.0) * (1.0 - night));
	EMISSION = room * warm * power * glass;
}
