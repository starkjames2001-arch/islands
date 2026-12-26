shader_type spatial;
render_mode shadows_disabled, specular_disabled; // no hot spots of the lamps on the glass
// A glowing tube behind glass
uniform sampler2D pic : source_color, filter_linear, repeat_disable;
uniform float power = 1.0;
uniform float curve = 1.0; // 0 for the flat map table
void fragment() {
	vec2 dx = dFdx(UV) * 0.33, dy = dFdy(UV) * 0.33;
	vec3 c = vec3(0.0); // the picture has no mipmaps: take 9 points when it is far away
	for (int i = -1; i < 2; i++) for (int j = -1; j < 2; j++) c += texture(pic, UV + dx * float(i) + dy * float(j)).rgb;
	c /= 9.0;
	vec2 e = abs(UV - 0.5) * 2.0;
	float vig = 1.0 - 0.45 * curve * pow(max(e.x, e.y), 6.0);
	float px = length(fwidth(UV * 170.0));
	float line = 1.0 - 0.10 * curve * (0.5 + 0.5 * sin(UV.y * 170.0 * 6.283)) * (1.0 - smoothstep(0.2, 0.6, px));
	ALBEDO = vec3(0.004, 0.006, 0.007);
	EMISSION = (c * 1.12 + vec3(0.002, 0.007, 0.0075)) * vig * line * power;
	ROUGHNESS = 0.22;
	SPECULAR = 0.35;
	AO = 0.35;
}
