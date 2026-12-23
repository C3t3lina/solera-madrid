shader_type spatial;
render_mode cull_disabled;
// Toldo a rayas.
uniform vec3 color_a : source_color = vec3(0.6, 0.16, 0.14);
uniform vec3 color_b : source_color = vec3(0.93, 0.89, 0.8);
uniform float stripe = 0.24;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	ALBEDO = mix(color_a, color_b, step(0.5, fract(at.x / (stripe * 2.0))));
	ROUGHNESS = 0.92;
	BACKLIGHT = ALBEDO * 0.35;
}
