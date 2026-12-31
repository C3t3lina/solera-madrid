shader_type spatial;
render_mode cull_back;
// Carrocería: pintura lacada, cristal, plástico, juntas y luces a partir de dos máscaras.

uniform sampler2D mask_a : filter_linear_mipmap_anisotropic, repeat_disable; // cristal, plástico, juntas
uniform sampler2D mask_b : filter_linear_mipmap_anisotropic, repeat_disable; // faro, piloto, cromado
uniform vec3 paint : source_color = vec3(0.5, 0.1, 0.1);
uniform vec3 band : source_color = vec3(0.1, 0.3, 0.3);
uniform int livery = 0; // 0 liso, 1 taxi (banda diagonal), 2 Guardia (franja), 3 sanitarios (damero), 4 autobús (faldón)
uniform float flake = 1.0;
uniform float dust = 0.35;
uniform float headlight = 0.0;
uniform float brake = 0.0;
uniform float cabin_light = 0.0;
uniform vec2 axles = vec2(-1.38, 1.28);
uniform float arch = 0.41;
uniform float hub = 0.34;
uniform float inner = 0.6;
#include "res://shaders/dents.gdshaderinc"

varying vec3 local;
varying vec3 local_normal;
varying float bent;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	float hurt;
	VERTEX += dent_move(local, hurt);
	bent = hurt;
}

void fragment() {
	// Pasos de rueda recortados de verdad.
	vec2 to_front = vec2(local.z - axles.x, local.y - hub);
	vec2 to_rear = vec2(local.z - axles.y, local.y - hub);
	float gap = min(length(to_front), length(to_rear));
	if (gap < arch && abs(local.x) > inner) {
		discard;
	}
	vec3 a = texture(mask_a, UV).rgb;
	vec3 b = texture(mask_b, UV).rgb;
	float glass = a.r;
	float trim = max(a.g * (1.0 - glass), 1.0 - smoothstep(arch + 0.02, arch + 0.035, gap) * 1.0);
	trim *= step(0.2, abs(local.x)) + a.g * (1.0 - step(0.2, abs(local.x)));
	float seam = a.b;
	float lamp = b.r;
	float tail = b.g;
	float chrome = b.b;

	vec3 color = paint;
	if (livery == 1) {
		float d = local.z * 0.9 + local.y - 0.95;
		color = mix(color, band, smoothstep(-0.13, -0.12, d) * smoothstep(0.13, 0.12, d) * step(0.6, abs(local.x)) * step(local.y, 0.99));
	} else if (livery == 2) {
		color = mix(color, band, smoothstep(0.55, 0.56, local.y) * smoothstep(0.75, 0.74, local.y) * step(0.5, abs(local_normal.x)));
	} else if (livery == 3) {
		float row = step(0.62, local.y) * step(local.y, 0.98) * step(0.5, abs(local_normal.x));
		float check = mod(floor(local.z / 0.36) + floor((local.y - 0.62) / 0.18), 2.0);
		color = mix(color, band, row * check);
	} else if (livery == 4) {
		float wave = 1.0 + 0.32 * smoothstep(-1.5, 4.5, local.z);
		color = mix(color, band, smoothstep(wave + 0.01, wave - 0.01, local.y) + smoothstep(2.62, 2.63, local.y));
	}
	// Polvo de calle en los bajos.
	float low = smoothstep(0.62, 0.22, local.y) * (0.5 + 0.5 * noise(local.zy * 9.0)) * dust;
	color = mix(color, vec3(0.32, 0.28, 0.23), low * 0.7);
	float line = clamp(seam, 0.0, 1.0);
	color *= 1.0 - 0.88 * line;

	vec3 v = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Cristal tintado: se intuye el interior y refleja el cielo.
	vec3 inside = mix(vec3(0.015, 0.018, 0.02), vec3(0.06, 0.062, 0.06), smoothstep(0.25, 0.9, facing) * (0.4 + 0.6 * step(local.y, 1.12)));
	vec3 lens = mix(vec3(0.62, 0.66, 0.7), vec3(0.95), noise(local.xy * 40.0) * 0.6);
	vec3 red = vec3(0.36, 0.012, 0.012);

	// Pintura saltada, cristal astillado y faros sin luz donde ha pegado.
	float scrape = smoothstep(0.62, 1.0, bent * (0.55 + 0.75 * noise(local.zy * 23.0 + local.xx * 17.0)));
	float webs = step(0.88, noise(local.xz * 34.0 + local.yy * 51.0)) * smoothstep(0.1, 0.4, bent);
	color = mix(color, vec3(0.23, 0.22, 0.21) * (0.6 + 0.6 * noise(local.zy * 60.0)), scrape * 0.75);
	inside = mix(inside, vec3(0.55), webs * 0.8);
	lens *= 1.0 - 0.75 * bent;
	if (bent > 0.02) {
		// Facetas de chapa doblada.
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		facet *= sign(dot(facet, NORMAL) + 0.0001);
		NORMAL = normalize(mix(NORMAL, facet, clamp(bent * 1.6, 0.0, 0.9)));
	}

	vec3 base = color;
	float metal = 0.0;
	float rough = mix(0.42, 0.75, low);
	base = mix(base, vec3(0.028), trim);
	rough = mix(rough, 0.72, trim);
	base = mix(base, vec3(0.75), chrome);
	metal = mix(metal, 1.0, chrome);
	rough = mix(rough, 0.16, chrome);
	base = mix(base, inside, glass);
	rough = mix(rough, 0.04, glass);
	base = mix(base, lens, lamp);
	rough = mix(rough, 0.08, lamp);
	metal = mix(metal, 0.55, lamp);
	base = mix(base, red, tail);
	rough = mix(rough, 0.12, tail);
	float lacquer = (1.0 - trim) * (1.0 - glass) * (1.0 - low) * (1.0 - line) * (1.0 - scrape);
	ALBEDO = base;
	METALLIC = metal + 0.22 * flake * lacquer * (1.0 - max(chrome, max(lamp, tail)));
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.9, glass);
	CLEARCOAT = lacquer;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = vec3(1.0, 0.95, 0.85) * lamp * headlight * 5.0 * (1.0 - smoothstep(0.25, 0.5, bent)) + vec3(1.0, 0.03, 0.02) * tail * (0.35 * headlight + brake * 3.5) * (1.0 - smoothstep(0.25, 0.5, bent)) + vec3(0.95, 0.9, 0.75) * glass * cabin_light * 0.55;
}
