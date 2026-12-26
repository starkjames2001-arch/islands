shader_type spatial;
render_mode cull_disabled, diffuse_lambert, depth_draw_never, shadows_disabled;
#include "res://world/waves.gdshaderinc"
uniform vec3 foam_color : source_color = vec3(0.90, 0.95, 0.95);
instance uniform float fast = 0.0; // for the white water along a hull: speed 0 to 1
varying vec3 wp;
varying float al;

void vertex() {
	VERTEX.z += UV.x * fast;
	al = COLOR.a + UV.y * fast;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(wp.xz) + 0.12;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(v.xyz * 0.993, 1.0); // a little nearer than the sea
}

void fragment() {
	vec2 a, b, c;
	vec3 f = facet(wp.xz, 1.7, a, b, c);
	float px = max(fwidth(wp.x), fwidth(wp.z));
	float t = step(f.z, al);
	ALBEDO = foam_color;
	NORMAL = normalize((VIEW_MATRIX * vec4((f.z - 0.5) * 0.4, 1.0, (fract(f.z * 7.0) - 0.5) * 0.4, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = mix(t * (0.55 + 0.4 * al), al, smoothstep(0.7, 2.5, px));
}
