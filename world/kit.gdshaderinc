// All models, trees and islands. Vertex colour alpha: 1 = paint, 0.5 = window, 0 = lamp.
uniform float night = 0.0;
uniform float rough = 0.78;
instance uniform float flash = 0.0; // hit by a shell
instance uniform float burn = 0.0; // black after a fire
#ifdef CUT
instance uniform float cut = 1000.0; // a building that is not ready ends at this height
varying float ly;
#endif
#ifdef SWAY
uniform float wind = 0.25;
uniform float time = 0.0;
#endif
varying flat float lamp;
#ifdef MEN
#include "res://world/men.gdshaderinc"
#endif

void vertex() {
	lamp = COLOR.a;
#ifdef MEN
	pose(VERTEX, NORMAL, UV.x, INSTANCE_CUSTOM);
#endif
#ifdef CUT
	ly = VERTEX.y;
#endif
#ifdef SWAY
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(time * 1.6 + o.x * 0.09 + o.z * 0.07) * VERTEX.y * 0.02 * (0.3 + wind * 2.0);
#endif
}

void fragment() {
#ifdef CUT
	if (ly > cut) discard;
#endif
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float g = 1.0 - burn * 0.86;
	ALBEDO = c * g;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	AO = mix(0.5, 1.0, up.y * 0.5 + 0.5); // light from the sky
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = vec3(1.0, 0.72, 0.42) * flash;
	if (lamp < 0.25) {
		EMISSION += c * mix(1.3, 2.6, night) * g;
	} else if (lamp < 0.75) {
		EMISSION += c * night * 1.9 * g;
		ALBEDO *= mix(0.35, 0.6, night);
		ROUGHNESS = 0.25;
	}
}
