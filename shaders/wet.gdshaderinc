// Suelo mojado: película de agua, charcos y ondas de las gotas. Lo mueve el autoload Weather.
global uniform float wetness;
global uniform float rainfall;

float wet_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wet_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wet_hash(i), wet_hash(i + vec2(1.0, 0.0)), f.x), mix(wet_hash(i + vec2(0.0, 1.0)), wet_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// De 0 (sin agua encima) a 1 (charco). Crece con lo mojado que esté el suelo.
float puddle_at(vec2 at) {
	float low = wet_noise(at * 0.23) * 0.65 + wet_noise(at * 0.71 + 7.3) * 0.35;
	return smoothstep(0.52, 0.62, low + (wetness - 1.0) * 0.3) * smoothstep(0.1, 0.5, wetness);
}

// Inclinación del agua por las gotas que caen: un anillo por celda que crece y se apaga.
vec2 ripples(vec2 at, float now) {
	vec2 tilt = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = at * (2.6 + float(layer) * 1.3) + float(layer) * 11.7;
		vec2 cell = floor(p);
		float seed = wet_hash(cell);
		float age = fract(now * 1.3 + seed);
		vec2 middle = vec2(0.3) + 0.4 * vec2(wet_hash(cell + 3.1 + floor(now * 1.3 + seed)), wet_hash(cell + 8.7));
		vec2 away = fract(p) - middle;
		float far = length(away);
		float ring = sin((far - age * 0.3) * 60.0) * smoothstep(0.06, 0.0, abs(far - age * 0.3)) * (1.0 - age);
		tilt += away / max(far, 0.001) * ring * step(seed, rainfall);
	}
	return tilt;
}
