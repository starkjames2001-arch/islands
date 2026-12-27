shader_type spatial;
render_mode shadows_disabled, specular_disabled;
// A round radar screen: rings, a beam that turns, and points that fade behind it. points: x, z from -1 to 1, 1 = enemy
uniform float power = 1.0;
uniform float turn = 0.0; // heading of the beam
uniform vec4 color : source_color = vec4(0.25, 1.0, 0.45, 1.0);
uniform int count = 0;
uniform vec3 points[16];
void fragment() {
	vec2 q = (UV - 0.5) * 2.1;
	float r = length(q), w = fwidth(r) * 1.4;
	float g = 0.0;
	for (int i = 1; i < 5; i++) g += (1.0 - smoothstep(0.0, w + 0.006, abs(r - float(i) * 0.25))) * 0.35;
	g += (1.0 - smoothstep(0.0, w + 0.004, min(abs(q.x), abs(q.y)))) * 0.22;
	float behind = fract((turn - atan(q.y, q.x)) / 6.28318);
	g += pow(1.0 - behind, 5.0) * 0.55 + 0.05;
	vec3 c = color.rgb * g;
	for (int i = 0; i < count; i++) {
		vec2 at = points[i].xy;
		float old = fract((turn - atan(at.y, at.x)) / 6.28318);
		float d = 1.0 - smoothstep(0.02, 0.055, length(q - at));
		c += mix(color.rgb, vec3(1.0, 0.25, 0.12), points[i].z) * d * (0.35 + 1.6 * pow(1.0 - old, 2.0));
	}
	float in_ = 1.0 - smoothstep(0.985, 1.0, r);
	ALBEDO = vec3(0.004, 0.007, 0.006);
	EMISSION = c * in_ * power + vec3(0.001, 0.004, 0.002);
	ROUGHNESS = 0.25;
	AO = 0.3;
}
