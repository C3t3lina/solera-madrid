shader_type spatial;
render_mode cull_back;
// Coche con textura de detalle. La máscara dice qué es pintura (R), luna (G), faro (B) y piloto (A):
// así el mismo modelo sale de cualquier color, de taxi o de la Guardia.

uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float light = 0.5; // Luminancia de la pintura original.
uniform vec3 paint : source_color = vec3(0.5, 0.1, 0.1);
uniform vec3 band : source_color = vec3(0.1, 0.3, 0.3);
uniform int livery = 0; // 0 liso, 1 taxi (banda diagonal), 2 Guardia (franja), 3 sanitarios (damero)
uniform float flake = 1.0;
uniform float dust = 0.35;
uniform float headlight = 0.0;
uniform float brake = 0.0;
uniform float cabin_light = 0.0;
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
	vec4 mask = texture(tex_mask, UV);
	vec3 photo = texture(tex_color, UV).rgb;
	vec3 orm = texture(tex_orm, UV).rgb;
	float glass = smoothstep(0.35, 0.65, mask.g);
	float coat = smoothstep(0.15, 0.6, mask.r) * (1.0 - glass);
	float lamp = mask.b * (1.0 - coat);
	float tail = mask.a;

	vec3 color = paint;
	if (livery == 1) {
		float d = local.z * 0.9 + local.y - 0.95;
		color = mix(color, band, smoothstep(-0.13, -0.12, d) * smoothstep(0.13, 0.12, d) * step(0.6, abs(local.x)) * step(local.y, 1.02));
	} else if (livery == 2) {
		color = mix(color, band, smoothstep(0.55, 0.56, local.y) * smoothstep(0.75, 0.74, local.y) * step(0.5, abs(local_normal.x)));
	} else if (livery == 3) {
		float row = step(0.62, local.y) * step(local.y, 0.98) * step(0.5, abs(local_normal.x));
		float check = mod(floor(local.z / 0.36) + floor((local.y - 0.62) / 0.18), 2.0);
		color = mix(color, band, row * check);
	}
	// De la foto se aprovechan juntas, tiradores y sombras finas; el brillo lo pone la luz del juego.
	float drawn = dot(photo, vec3(0.2126, 0.7152, 0.0722)) / max(light, 0.01);
	color *= mix(1.0, clamp(drawn, 0.12, 1.15), 0.72 * (1.0 - smoothstep(0.75, 1.1, drawn)));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Laca metalizada: de frente más clara, de canto más honda.
	color *= mix(0.72, 1.12, pow(facing, 1.6));

	float low = smoothstep(0.62, 0.22, local.y) * (0.5 + 0.5 * noise(local.zy * 9.0)) * dust;
	vec3 base = mix(photo, color, coat);
	float rough = mix(clamp(orm.g, 0.25, 1.0), 0.34, coat);
	float metal = mix(orm.b * 0.8, 0.22 * flake, coat);

	// Cristal tintado, con asientos y salpicadero apenas insinuados.
	float seat = smoothstep(0.02, 0.0, abs(abs(local.x) - 0.38) - 0.2) * smoothstep(1.16, 1.1, local.y) * step(0.3, abs(local_normal.z) + abs(local_normal.x));
	vec3 inside = mix(vec3(0.012, 0.015, 0.016), vec3(0.05, 0.05, 0.048), smoothstep(0.3, 0.95, facing) * (0.35 + 0.65 * seat));
	float webs = step(0.88, noise(local.xz * 34.0 + local.yy * 51.0)) * smoothstep(0.1, 0.4, bent);
	inside = mix(inside, vec3(0.55), webs * 0.8);
	base = mix(base, inside, glass);
	rough = mix(rough, 0.045, glass);
	metal *= 1.0 - glass;

	base = mix(base, photo * 1.25, lamp);
	rough = mix(rough, 0.1, lamp);
	metal = mix(metal, 0.35, lamp);
	base = mix(base, vec3(0.34, 0.012, 0.012) * mix(0.6, 1.3, clamp(photo.r * 1.5, 0.0, 1.0)), tail);
	rough = mix(rough, 0.13, tail);

	base = mix(base, vec3(0.32, 0.28, 0.23), low * 0.6 * (1.0 - glass));
	rough = mix(rough, 0.8, low);
	// Pintura saltada y faros sin luz donde ha pegado.
	float scrape = smoothstep(0.62, 1.0, bent * (0.55 + 0.75 * noise(local.zy * 23.0 + local.xx * 17.0))) * (1.0 - glass);
	base = mix(base, vec3(0.23, 0.22, 0.21) * (0.6 + 0.6 * noise(local.zy * 60.0)), scrape * 0.75);
	float works = 1.0 - smoothstep(0.25, 0.5, bent);
	if (bent > 0.02) {
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		facet *= sign(dot(facet, NORMAL) + 0.0001);
		NORMAL = normalize(mix(NORMAL, facet, clamp(bent * 1.6, 0.0, 0.9)));
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.9, glass);
	// Entera, sin rebajar: corrige las ondas de la malla. Con menos, los reflejos parecen derretidos.
	NORMAL_MAP = texture(tex_normal, UV).xyz;
	NORMAL_MAP_DEPTH = 1.0;
	float lacquer = coat * (1.0 - low) * (1.0 - scrape);
	CLEARCOAT = lacquer;
	CLEARCOAT_ROUGHNESS = 0.09;
	EMISSION = vec3(1.0, 0.95, 0.85) * lamp * mix(0.3, 1.0, smoothstep(0.02, 0.35, dot(photo, vec3(0.33)))) * headlight * 7.0 * works
		+ vec3(1.0, 0.03, 0.02) * tail * (0.45 * headlight + brake * 3.5) * works
		+ vec3(0.95, 0.9, 0.75) * glass * cabin_light * 0.55;
}
