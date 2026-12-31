// Abolladuras: posición y hondura, y hacia dónde se hunde la chapa. Las pone CarDamage.
uniform vec4 dents[6];
uniform vec3 pushes[6];

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Cuánto se mueve este punto de la carrocería y, en `bent`, cuánto ha sufrido (0 a 1).
vec3 dent_move(vec3 local, out float bent) {
	bent = 0.0;
	vec3 move = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float deep = dents[i].w;
		if (deep <= 0.0) {
			continue;
		}
		float reach = 0.42 + deep * 1.7;
		float near = smoothstep(reach, reach * 0.15, distance(local, dents[i].xyz));
		// La chapa no se hunde lisa: se arruga.
		float fold = 0.65 + 0.7 * noise(local.xy * 6.5 + local.zz * 5.0 + float(i) * 3.7);
		move += pushes[i] * deep * near * fold;
		move.y += deep * near * (noise(local.xz * 8.0 + 4.0) - 0.45) * 0.55;
		bent = max(bent, near * smoothstep(0.03, 0.2, deep));
	}
	return move;
}
