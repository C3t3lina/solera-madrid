shader_type sky;
render_mode use_half_res_pass;
// Cielo de Solera: nubes con volumen, sierra al fondo, sol, luna y estrellas.
// Las nubes se calculan a media resolución. DayNight pone los colores según la hora y la lluvia.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 top = vec3(0.16, 0.4, 0.78);
uniform vec3 horizon = vec3(0.7, 0.8, 0.9);
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.2);
uniform vec3 moon_dir = vec3(-0.3, -0.8, -0.2);
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_light = vec3(1.0, 0.95, 0.86); // Color por fuerza, ya con la lluvia descontada.
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.4;
uniform vec2 drift = vec2(0.0); // Kilómetros que ha empujado el viento.
uniform int steps = 20; // 0: sin volumen (perfiles bajos y móvil).
uniform float snow : hint_range(0.0, 1.0) = 0.6;

const float EARTH = 6360.0;
const float BASE = 1.5;
const float DEPTH = 1.5;

float shell(float up, float height) {
	float b = EARTH * up;
	return sqrt(b * b + 2.0 * EARTH * height + height * height) - b;
}

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Cúmulos: base plana y cima que crece donde la masa es más densa.
float density(vec3 p, float h, bool fine) {
	vec2 at = p.xz + drift;
	float mass = textureLod(noise, at * 0.052, 0.0).r * 0.66 + textureLod(noise, at * 0.137 + 0.37, 0.0).r * 0.34;
	float body = (mass - (1.0 - cover)) / max(cover, 0.05);
	if (body <= 0.0) {
		return 0.0;
	}
	float shape = min(smoothstep(0.0, 0.09, h), 1.0) * body * 2.1 - h * mix(1.15, 0.75, overcast);
	if (shape <= -0.1) {
		return 0.0;
	}
	vec2 slide = at + h * vec2(0.9, 0.5);
	// Dos cortes del ruido, uno tumbado y otro de pie: con uno solo las cimas salen a rayas.
	float tall = h * DEPTH;
	float flat_cut = textureLod(noise, slide * 0.29, 0.0).g;
	float side_cut = textureLod(noise, vec2(at.x * 0.23 + at.y * 0.19, tall * 0.42 + at.y * 0.05), 0.0).g;
	shape -= (1.0 - mix(flat_cut, side_cut, 0.55)) * 0.62 * (0.45 + h);
	if (fine) {
		shape -= (1.0 - textureLod(noise, vec2(at.x * 0.8 - at.y * 0.7, tall * 1.3 + at.y * 0.2), 0.0).b) * 0.26;
	}
	return clamp(shape * 2.6, 0.0, 1.0);
}

float phase(float c) {
	float a = 0.72;
	float b = -0.22;
	float ahead = (1.0 - a * a) / pow(1.0 + a * a - 2.0 * a * c, 1.5);
	float back = (1.0 - b * b) / pow(1.0 + b * b - 2.0 * b * c, 1.5);
	return mix(back, ahead, 0.42);
}

vec4 clouds(vec3 dir, float jitter, int count) {
	float near = shell(dir.y, BASE);
	float far = shell(dir.y, BASE + DEPTH);
	far = min(far, near + 9.0);
	float stride = (far - near) / float(count);
	vec3 lit_from = night > 0.6 ? moon_dir : sun_dir;
	lit_from.y = max(lit_from.y, 0.06);
	lit_from = normalize(lit_from);
	float glow = phase(dot(dir, lit_from));
	vec3 beam = mix(sun_light * mix(1.35, 2.3, dusk), vec3(0.012, 0.015, 0.024), smoothstep(0.35, 0.9, night));
	vec3 shade_top = mix(top, vec3(dot(horizon, vec3(0.33))), 0.5) * 0.9 + mix(vec3(0.06), vec3(0.001), night);
	// De noche la ciudad ilumina las panzas.
	vec3 shade_low = mix(mix(top, vec3(dot(horizon, vec3(0.33))), 0.62) * 0.62 + horizon * 0.06, vec3(0.011, 0.009, 0.008), night);
	float clear = 1.0;
	vec3 sum = vec3(0.0);
	float t = near + stride * jitter;
	for (int i = 0; i < count; i++) {
		vec3 p = dir * t;
		float height = p.y + t * t * (1.0 - dir.y * dir.y) / (2.0 * EARTH);
		float h = clamp((height - BASE) / DEPTH, 0.0, 1.0);
		float d = density(p, h, true);
		if (d > 0.002) {
			float block = 0.0;
			float reach = 0.09;
			for (int k = 0; k < 4; k++) {
				float hh = h + lit_from.y * reach / DEPTH;
				if (hh < 1.0) {
					block += density(p + lit_from * reach, hh, false) * reach;
				}
				reach *= 2.0;
			}
			float through = max(exp(-block * 7.0), 0.45 * exp(-block * 1.6));
			float powder = 1.0 - 0.55 * exp(-d * 5.0);
			vec3 colour = beam * through * powder * (0.55 + glow * 0.55) + mix(shade_low, shade_top, h) * mix(1.15, 0.62, d);
			float soak = exp(-d * stride * 9.0);
			sum += colour * clear * (1.0 - soak);
			clear *= soak;
			if (clear < 0.02) {
				clear = 0.0;
				break;
			}
		}
		t += stride;
	}
	// A lo lejos las nubes se funden con la bruma.
	float haze = smoothstep(10.0, 62.0, near);
	return vec4(mix(sum, horizon * (1.0 - clear), haze), (1.0 - clear) * (1.0 - haze * 0.75));
}

// Perfil de una cresta en radianes. `turns` entero para que no haya costura al dar la vuelta.
float ridge(float turn, float turns, float row) {
	float a = textureLod(noise, vec2(turn * turns, row), 0.0).r;
	float b = textureLod(noise, vec2(turn * turns * 5.0, row + 0.31), 0.0).g;
	float c = textureLod(noise, vec2(turn * turns * 17.0, row + 0.57), 0.0).b;
	return a * 0.72 + b * 0.2 + c * 0.08;
}

vec3 backdrop(vec3 dir) {
	float up = max(dir.y, 0.0);
	vec3 col = mix(horizon, top, 1.0 - pow(1.0 - up, 3.6));
	// Resplandor alrededor del sol, ancho y anaranjado cuando está bajo.
	float c = max(dot(dir, sun_dir), 0.0);
	float low = 1.0 - smoothstep(0.0, 0.45, sun_dir.y);
	float shown = (1.0 - overcast) * smoothstep(-0.12, 0.04, sun_dir.y);
	col += sun_light * shown * (pow(c, 5.0) * 0.12 * (0.4 + low * 1.6) + pow(c, 48.0) * 0.22 + pow(c, 400.0) * 0.5);
	return col;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = vec3(0.0);
		ALPHA = 0.0;
		if (steps > 0 && dir.y > 0.006) {
			float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.6;
			vec4 cloud = clouds(dir, jitter, AT_CUBEMAP_PASS ? 5 : steps);
			COLOR = cloud.rgb;
			ALPHA = cloud.a;
		}
	} else {
		vec3 col = backdrop(dir);
		float turn = atan(dir.x, dir.z) / TAU + 0.5;
		if (!AT_CUBEMAP_PASS) {
			// Estrellas: una por celda, con brillo y tono propios.
			if (night > 0.05 && dir.y > 0.0) {
				vec3 grid = dir * 190.0;
				vec3 cell = floor(grid);
				float seed = hash(cell);
				float star = smoothstep(0.985, 1.0, seed) * smoothstep(0.42, 0.05, length(fract(grid) - 0.5));
				col += mix(vec3(1.0, 0.86, 0.7), vec3(0.75, 0.86, 1.0), hash(cell + 7.0)) * star * night * (1.0 - overcast) * smoothstep(0.02, 0.35, dir.y) * 0.8;
			}
			float disc = smoothstep(0.99994, 0.99998, dot(dir, sun_dir));
			col += sun_light * disc * 14.0 * (1.0 - overcast);
			float moon = dot(dir, moon_dir);
			if (moon > 0.99985 && moon_dir.y > 0.0) {
				float spots = textureLod(noise, dir.xz * 11.0, 0.0).g;
				col = mix(col, vec3(0.92, 0.93, 0.88) * (0.45 + 0.4 * spots), smoothstep(0.99985, 0.99989, moon) * night * (1.0 - overcast));
			}
			col += vec3(0.5, 0.6, 0.8) * pow(max(moon, 0.0), 350.0) * 0.05 * night * (1.0 - overcast);
		}
		// Hebras altas de hielo, muy finas.
		if (dir.y > 0.02) {
			vec2 high = dir.xz * shell(dir.y, 8.0) + drift * 1.6;
			float veil = smoothstep(0.55, 1.0, textureLod(noise, high * 0.017, 0.0).a * 0.7 + textureLod(noise, high * 0.06, 0.0).a * 0.3);
			float seen = veil * smoothstep(0.02, 0.2, dir.y) * 0.42 * (1.0 - overcast);
			col = mix(col, mix(horizon, vec3(1.0), 0.35) * (0.25 + sun_light * 0.75), seen * (1.0 - night * 0.93));
		}
		if (steps > 0) {
			vec4 cloud = HALF_RES_COLOR;
			col = col * (1.0 - cloud.a) + cloud.rgb;
		}
		// La sierra. Al norte es alta y nevada; hacia el sur, lomas.
		vec3 day = sun_light * (0.35 + 0.5 * max(sun_dir.y, 0.0)) + horizon * 0.22;
		float north = 0.5 + 0.5 * cos((turn - 0.0) * TAU);
		for (int i = 0; i < 3; i++) {
			float f = float(i);
			float grow = mix(0.018, 0.085, north * north) * (1.0 - f * 0.31);
			float row = 0.13 + f * 0.27;
			float top_line = ridge(turn, 2.0 + f, row) * grow + 0.004;
			if (dir.y < top_line) {
				// Laderas en diagonal: barrancos que bajan, no rayas verticales.
				vec2 flank = vec2(turn * 13.0 + (top_line - dir.y) * 1.7, dir.y * 3.1 - turn * 4.0 + f * 0.4);
				float slope = (textureLod(noise, flank + vec2(0.008, 0.0), 1.0).r - textureLod(noise, flank - vec2(0.008, 0.0), 1.0).r) * 3.2;
				vec3 side = vec3(dir.z, 0.0, -dir.x);
				float lit = clamp(0.62 + slope * (dot(side, sun_dir) + 0.35), 0.25, 1.1);
				float rock = textureLod(noise, vec2(turn * 24.0, dir.y * 4.5 + turn * 9.0 + f * 0.3), 0.0).b;
				vec3 ground = mix(vec3(0.20, 0.22, 0.17), vec3(0.34, 0.31, 0.27), rock * smoothstep(0.01, 0.045, dir.y));
				float white = smoothstep(0.034, 0.05, dir.y + (rock - 0.5) * 0.016) * snow * (1.0 - f);
				ground = mix(ground, vec3(0.86, 0.9, 0.97), clamp(white, 0.0, 1.0));
				vec3 air = mix(horizon, top, 0.18);
				float far = mix(0.5, 0.3, f / 2.0) + 0.16 * smoothstep(0.02, 0.0, dir.y) + overcast * 0.2;
				vec3 hill = mix(ground * lit * day, air, clamp(far, 0.0, 0.97));
				float edge = AT_CUBEMAP_PASS ? 1.0 : smoothstep(top_line, top_line - 0.0009, dir.y);
				col = mix(col, hill, edge);
			}
		}
		// Bajo el horizonte, llanura con bruma que enlaza con el borde del mapa.
		if (dir.y < 0.0) {
			vec3 plain = mix(vec3(0.40, 0.35, 0.21) * day * 1.5, horizon, 0.3 * exp(dir.y * 60.0) + 0.05);
			if (AT_CUBEMAP_PASS) {
				// En los reflejos, lo de abajo es calle: con el campo dorado, los bajos de los coches salían ocres.
				plain = vec3(0.15, 0.148, 0.142) * dot(day, vec3(0.33));
			}
			col = mix(col, plain, smoothstep(0.0, -0.004, dir.y));
		}
		COLOR = col;
	}
}
