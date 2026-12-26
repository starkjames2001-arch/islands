shader_type spatial;
render_mode unshaded, shadows_disabled;
// Switch lamps. The colour of the instance, and custom data: phase, part of the time that it is on, speed, 1 = never dark
uniform float power = 1.0;
varying flat vec4 d;
void vertex() { d = INSTANCE_CUSTOM; }
void fragment() {
	float t = fract(TIME * d.z + d.x);
	float on = max(d.w, step(t, d.y));
	ALBEDO = COLOR.rgb * mix(0.07, 1.5 * power, on);
}
