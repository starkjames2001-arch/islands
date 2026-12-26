shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Glowing points. COLOR.rgb = colour. INSTANCE_CUSTOM: size, light by day, place in the running row, blink
uniform float glow_night = 0.0;
uniform float far = 2000.0;
uniform float time = 0.0;
varying vec3 c;

void vertex() {
	vec4 m = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float d = length(m.xyz);
	vec4 k = INSTANCE_CUSTOM;
	float s = max(k.x, d * 0.0016);
	float a = max(glow_night, k.y) * (1.0 - smoothstep(far * 0.35, far, d)) * clamp(k.x / (d * 0.0016), 0.25, 1.0);
	if (k.z > 0.0) a *= 0.22 + 0.78 * smoothstep(0.75, 1.0, fract(k.z * 0.09 - time * 0.9));
	if (k.w > 0.0) a *= step(fract(time * 0.9 + k.w + MODEL_MATRIX[3].x * 0.01), 0.12);
	m.xyz += normalize(-m.xyz) * 0.6;
	m.xy += VERTEX.xy * s * step(0.01, a);
	POSITION = PROJECTION_MATRIX * m;
	c = COLOR.rgb * COLOR.rgb * a;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float g = max(0.0, 1.0 - r);
	ALBEDO = c * (g * g * 0.8 + smoothstep(0.42, 0.18, r)) * 1.6;
}
