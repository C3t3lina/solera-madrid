shader_type spatial;
// Azulejo cortado a mano: estrellas de ocho puntas con junta hundida, cada pieza con su tono y su inclinación.
// Con `woven` el mismo dibujo es una alfombra de nudo.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tone_a : source_color = vec3(0.9);
uniform vec3 tone_b : source_color = vec3(0.1, 0.3, 0.6);
uniform vec3 tone_c : source_color = vec3(0.2, 0.55, 0.75);
uniform float scale = 1.1;
uniform float rough = 0.16;
uniform float woven = 0.0;
uniform float wear = 0.35;

varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = VERTEX;
	face = NORMAL;
}

float octagram(vec2 q) {
	q = abs(q);
	return min(max(q.x, q.y), (q.x + q.y) * 0.70710678);
}

// x: distancia a la junta más cercana. y: qué pieza (0 fondo, 1 tono b, 2 tono c, 3 mezcla). zw: identidad.
vec4 piece(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 q = fract(uv) * 2.0 - 1.0;
	float star = octagram(q);
	vec2 k = 1.0 - abs(q);
	float corner = octagram(k);
	vec2 node = floor(uv + 0.5);
	if (star < 0.29) {
		return vec4(0.29 - star, 2.0, cell);
	}
	if (star < 0.62) {
		// La corona de la estrella se parte en ocho puntas.
		float turn = atan(q.y, q.x) / TAU * 8.0;
		float cut = abs(fract(turn) - 0.5) * star * 0.7;
		return vec4(min(min(star - 0.29, 0.62 - star), 0.35 * star - cut + 0.02), 1.0, cell * 8.0 + vec2(floor(turn), 3.0));
	}
	if (corner < 0.34) {
		return vec4(0.34 - corner, 2.0, node + 0.5);
	}
	float split = abs(abs(q.x) - abs(q.y)) * 0.7;
	float gap = min(min(star - 0.62, corner - 0.34), split);
	return vec4(gap, abs(q.x) > abs(q.y) ? 0.0 : 3.0, cell * 4.0 + sign(q) * step(abs(q.yx), abs(q)));
}

float height(vec2 uv, float joint) {
	return smoothstep(joint * 0.4, joint * 2.2, piece(uv).x);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(face);
	vec3 a = abs(n);
	vec2 at;
	vec3 run;
	vec3 rise;
	if (a.y > a.x && a.y > a.z) {
		at = spot.xz;
		run = vec3(1.0, 0.0, 0.0);
		rise = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		at = spot.zy;
		run = vec3(0.0, 0.0, 1.0);
		rise = vec3(0.0, 1.0, 0.0);
	} else {
		at = spot.xy;
		run = vec3(1.0, 0.0, 0.0);
		rise = vec3(0.0, 1.0, 0.0);
	}
	vec2 uv = at * scale;
	float gap = length(VERTEX);
	// Lejos la junta se funde, para que no parpadee.
	float joint = 0.02;
	float blur = fwidth(uv.x) + fwidth(uv.y);
	float seen = 1.0 - smoothstep(0.06, 0.3, blur);
	vec4 tile = piece(uv);
	vec4 stain = texture(noise, at * 0.23);
	vec4 fine = texture(noise, at * 2.3);
	float luck = hash(tile.zw);
	vec3 tone = tile.y < 0.5 ? tone_a : tile.y < 1.5 ? tone_b : tile.y < 2.5 ? tone_c : mix(tone_a, mix(tone_b, tone_c, 0.5), 0.85);
	vec3 flat_mix = tone_a * 0.34 + tone_b * 0.4 + tone_c * 0.26;
	if (woven > 0.5) {
		vec2 knot = at * vec2(170.0, 130.0);
		float thread = 0.5 + 0.5 * sin(knot.x) * sin(knot.y + floor(knot.x / PI) * PI);
		float fade = 1.0 - smoothstep(2.0, 7.0, gap);
		ALBEDO = mix(flat_mix, tone, seen) * mix(0.86, mix(0.55, 1.1, thread), fade) * mix(0.8, 1.15, stain.r);
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n + (run * cos(knot.x) + rise * cos(knot.y)) * 0.22 * fade, 0.0)).xyz);
	} else {
		float soft = max(joint, blur * 0.7);
		float body = smoothstep(joint * 0.5, joint * 0.5 + soft, tile.x);
		tone *= mix(0.74, 1.22, luck) * mix(0.9, 1.08, fine.r);
		// Esmalte saltado en los bordes de algunas piezas.
		float chip = smoothstep(0.74, 0.8, fine.g * 0.6 + (1.0 - smoothstep(0.0, 0.09, tile.x)) * 0.42 * step(1.0 - wear, luck));
		tone = mix(tone, vec3(0.5, 0.33, 0.22), chip * 0.9);
		vec3 grout = vec3(0.47, 0.43, 0.37) * mix(0.55, 1.1, stain.g);
		vec3 near_col = mix(grout, tone, body);
		ALBEDO = mix(flat_mix * 0.92, near_col, seen) * mix(0.84, 1.06, stain.r);
		vec2 e = vec2(0.004, 0.0);
		float h = height(uv, joint);
		vec2 slope = vec2(height(uv + e.xy, joint) - h, height(uv + e.yx, joint) - h);
		// Ninguna pieza queda a nivel con la de al lado: por eso el reflejo sale roto.
		vec2 tilt = (vec2(luck, hash(tile.zw + 9.0)) - 0.5) * 0.075;
		vec3 local = n + (run * (tilt.x - slope.x * 0.55) + rise * (tilt.y - slope.y * 0.55)) * seen;
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(local, 0.0)).xyz);
		float shine = mix(0.95, rough * mix(0.7, 1.7, stain.b), body * (1.0 - chip));
		ROUGHNESS = mix(rough + 0.25, clamp(shine, 0.05, 1.0), seen);
		SPECULAR = 0.55;
		AO = mix(0.6, 1.0, mix(1.0, body, seen));
	}
}
