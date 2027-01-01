shader_type spatial;
// Hojas: se recortan por la textura, se mecen con el viento y dejan pasar el sol por detrás.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 through : source_color = vec3(0.45, 0.6, 0.12);
uniform float wind = 0.055;
uniform float cut = 0.42;
uniform float clear_near = 1.6;
uniform float clear_far = 4.2;

varying float inside;
varying vec3 spot;
varying float each;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// La copa entera se inclina despacio y cada ramita tiembla a su aire.
	float sway = sin(TIME * 0.9 + root.x * 0.35 + root.z * 0.21) + 0.5 * sin(TIME * 1.7 + root.z);
	vec3 shake = vec3(sin(TIME * 3.1 + at.y * 2.3 + at.x * 1.7), sin(TIME * 2.6 + at.z * 2.1) * 0.5, cos(TIME * 2.8 + at.x * 1.9 + at.y));
	VERTEX += (vec3(sway, 0.0, sway * 0.6) * max(0.0, VERTEX.y - 1.5) * 0.18 + shake * COLOR.g * 0.45) * wind;
	inside = COLOR.r;
	each = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	spot = at;
}

void fragment() {
	vec4 tex = texture(leaves, UV);
	// De lejos el recorte se come las hojas finas: se compensa con el nivel de detalle.
	float level = max(0.0, textureQueryLod(leaves, UV).x);
	if (tex.a * (1.0 + level * 0.28) < cut) {
		discard;
	}
	// Pegada a la cámara, la hoja se deshace para no tapar la vista.
	float gap = length(VERTEX);
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (smoothstep(clear_near, clear_far, gap) < grain) {
		discard;
	}
	float patchy = 0.86 + 0.28 * fract(sin(dot(floor(spot * 1.7), vec3(7.1, 3.7, 5.3))) * 917.13);
	// La hoja de verdad es más oscura y apagada de lo que recuerda el ojo.
	vec3 leaf = mix(vec3(dot(tex.rgb, vec3(0.3, 0.6, 0.1))), tex.rgb, 0.72) * vec3(0.8, 0.78, 0.74);
	vec3 shade = leaf * tint * mix(vec3(0.93, 1.0, 0.86), vec3(1.1, 1.0, 0.92), each);
	ALBEDO = shade * patchy * mix(0.6, 1.15, inside);
	AO = mix(0.65, 1.0, inside);
	AO_LIGHT_AFFECT = 0.1;
	ROUGHNESS = 0.62;
	SPECULAR = 0.28;
	BACKLIGHT = through * leaf * inside * 1.7;
	// Las dos caras reciben la luz como parte de la copa.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
