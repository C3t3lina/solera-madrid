shader_type spatial;
// Hierba del campo. Toma el color del suelo en cada punto, se mece y se aparta al pisarla.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 field_size = vec2(640.0);
uniform sampler2D blades : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stains : filter_linear_mipmap, repeat_enable;
uniform vec3 lush : source_color = vec3(1.0);
uniform vec3 dry : source_color = vec3(1.0);
uniform float thirst = 0.5;
uniform vec3 walker = vec3(0.0, -100.0, 0.0);
instance uniform float near_edge = 0.0;
instance uniform float far_edge = 30.0;

varying float up;
varying vec3 tone;
varying float side_way;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 at = root.xz / field_size + 0.5;
	vec2 grow = textureLod(mask, at, 0.0).rg;
	float each = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float gap = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	// Las matas entran y salen de una en una, sin corte a la vista.
	float shown = step(near_edge - 3.0 + each * 5.0, gap + 0.001) * (1.0 - smoothstep(far_edge * 0.72, far_edge, gap + each * far_edge * 0.12));
	shown *= step(0.98, grow.r) * step(each * 0.8, grow.g + 0.12);
	shown *= step(0.0, 1.0 - max(abs(at.x - 0.5), abs(at.y - 0.5)) * 2.0);

	float wide = textureLod(stains, root.xz / 61.0, 2.0).b * 0.6 + textureLod(stains, root.zx / 17.0 + 0.31, 1.0).b * 0.4;
	float parched = smoothstep(0.0, 1.0, thirst * 1.6 - 0.3 + (wide - 0.5) * 1.4);
	vec3 skin = textureLod(blades, vec2(0.5), 9.0).rgb;
	float light = dot(skin, vec3(0.3, 0.6, 0.1));
	vec3 ground = mix(skin * lush, light * dry * 2.2, parched) * mix(0.8, 1.15, wide);
	up = UV.y;
	// Unas briznas verdes y otras pajizas en la misma mata.
	vec3 own = mix(skin * lush * vec3(1.05, 1.15, 0.8), light * dry * 2.4, clamp(parched * 0.75 + (UV2.x - 0.5) * 0.7, 0.0, 1.0));
	tone = mix(ground * 0.62, own * mix(1.0, 1.4, each), smoothstep(0.0, 0.8, up));

	// De lejos una brizna mide menos de un píxel: se ensancha para que no parpadee.
	float thick = (1.0 - up * 0.55) * (0.0052 + gap * 0.0004);
	VERTEX += NORMAL * UV.x * thick;
	side_way = UV.x;
	// Mechones altos y calvas, por zonas.
	VERTEX.y *= mix(0.55, 1.35, textureLod(stains, root.xz / 9.0, 0.0).b);

	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.8 + root.x * 0.11 + root.z * 0.07) * 0.5 + 0.5;
	float sway = (sin(TIME * 2.1 + root.x * 0.7 + root.z * 0.5) * 0.35 + sin(TIME * 4.3 + each * 6.28) * 0.12) * (0.25 + gust);
	world.xz += vec2(0.9, 0.45) * sway * 0.13 * up * up;
	vec2 away = root.xz - walker.xz;
	float push = (1.0 - smoothstep(0.15, 0.75, length(away))) * step(abs(walker.y - root.y), 1.5) * up;
	world.xz += normalize(away + 0.001) * push * 0.22;
	world.y -= push * 0.16;
	world = mix(root, world, shown);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	ALBEDO = tone * mix(0.9, 1.08, side_way * 0.5 + 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(side_way * 0.35, 0.0, 0.0));
	AO = mix(0.45, 1.0, up);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = tone * 0.45 * up;
}
