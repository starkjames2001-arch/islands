shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, blend_mix, fog_disabled, depth_draw_never;
// Matrix of the instance: x = way to the target, y = (thickness, length, arc), z = (start, time, 0), origin = start place
uniform float time = 0.0;
varying float a;

void vertex() {
	vec3 w = MODEL_MATRIX[0].xyz;
	vec3 s = MODEL_MATRIX[1].xyz;
	vec3 t = MODEL_MATRIX[2].xyz;
	float l = max(length(w), 0.01);
	float k = (time - t.x) / t.y;
	float on = step(0.0, k) * step(k, 1.0);
	float q = clamp(k - (0.5 - VERTEX.x) * min(s.y / l, 0.5), 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz + w * q + vec3(0.0, sin(q * PI) * s.z, 0.0);
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 d = (VIEW_MATRIX * vec4(w, 0.0)).xy;
	vec2 side = normalize(vec2(-d.y, d.x) + 1e-5);
	v.xy += side * VERTEX.y * max(s.x, -v.z * 0.0026) * on;
	VERTEX = v;
	a = UV.x * on;
}

void fragment() {
	float e = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * COLOR.rgb * mix(1.3, 3.0, smoothstep(0.35, 0.8, e) * a);
	ALPHA = clamp(a * a * 1.3, 0.0, 1.0) * smoothstep(0.0, 0.45, e);
}
