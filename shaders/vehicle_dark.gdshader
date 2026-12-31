shader_type spatial;
// Bajos y plásticos: se hunden con la carrocería.
#include "res://shaders/dents.gdshaderinc"

void vertex() {
	float bent;
	VERTEX += dent_move(VERTEX, bent);
}

void fragment() {
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.8;
}
