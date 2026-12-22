shader_type canvas_item;
render_mode unshaded;
// Posprocesado de Solera. Grano y viñeta siempre; líneas de barrido y
// aberración cromática solo mientras HILO está abierto (hilo_active de 0 a 1).

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float hilo_active : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform float vignette : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_start : hint_range(0.0, 1.0) = 0.42;
uniform float scanlines : hint_range(0.0, 0.5) = 0.1;
uniform float aberration_px : hint_range(0.0, 8.0) = 2.2;

// Ruido sin textura (hash de Dave Hoskins). Estable también con precisión móvil.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 centre = SCREEN_UV - 0.5;
	float edge = length(centre) * 1.4142; // 0 en el centro, 1 en la esquina
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;

	// HILO: las dos lecturas extra solo se pagan con el móvil abierto.
	if (hilo_active > 0.001) {
		vec2 shift = centre * 2.0 * edge * aberration_px * SCREEN_PIXEL_SIZE * hilo_active;
		col.r = textureLod(screen_tex, SCREEN_UV + shift, 0.0).r;
		col.b = textureLod(screen_tex, SCREEN_UV - shift, 0.0).b;
		// Tres líneas de pantalla por franja: legible en 1080p y en Retina.
		float line = 0.5 + 0.5 * sin(FRAGCOORD.y * 2.0944);
		col *= 1.0 - scanlines * line * hilo_active;
	}

	// Viñeta suave hacia las esquinas.
	col *= 1.0 - vignette * smoothstep(vignette_start, 1.0, edge);

	// Grano a 24 imágenes por segundo, más visible en medios tonos.
	float frame = mod(floor(TIME * 24.0), 512.0);
	float noise = hash(FRAGCOORD.xy + vec2(frame * 7.13, frame * 3.71)) - 0.5;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col += noise * grain * mix(1.0, 0.45, luma);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
