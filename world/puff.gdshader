shader_type spatial;
render_mode diffuse_lambert, cull_back, shadows_disabled, skip_vertex_transform;
// Pieces that fly. The graphics card moves them, the CPU writes each one only once.
// Matrix of the instance: x = speed, y = (size, growth, gravity), z = (start, life, turn), origin = start place
// COLOR = colour, INSTANCE_CUSTOM: x = glow, y = flat on the water, z = drag, w = drift with the wind
uniform float time = 0.0;
uniform vec3 wind_v = vec3(0.0);
varying flat vec3 em;
varying flat float hot;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 s = MODEL_MATRIX[1].xyz;
	vec3 t = MODEL_MATRIX[2].xyz;
	vec4 o = INSTANCE_CUSTOM;
	float age = time - t.x;
	float k = age / t.y;
	float on = step(0.0, age) * step(k, 1.0);
	float move = o.z > 0.0 ? (1.0 - exp(-o.z * age)) / o.z : age;
	vec3 c = MODEL_MATRIX[3].xyz + v * move + vec3(0.0, -0.5 * s.z * age * age, 0.0) + wind_v * o.w * age;
	float size = s.x * (1.0 + k * s.y) * (k < 0.55 ? 1.0 : (1.0 - k) / 0.45) * min(1.0, 0.45 + age * 9.0);
	float a = t.z + age * (1.5 - o.y * 1.5) * (fract(t.z) - 0.5) * 3.0;
	mat3 r = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	float b = t.z * 3.1 * (1.0 - o.y);
	r = r * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(b), sin(b)), vec3(0.0, -sin(b), cos(b)));
	vec3 q = r * VERTEX * vec3(1.0, mix(1.0, 0.06, o.y), 1.0);
	VERTEX = (VIEW_MATRIX * vec4(c + q * size * on, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(r * NORMAL, 0.0)).xyz);
	hot = clamp(o.x, 0.0, 1.0);
	em = pow(COLOR.rgb, vec3(2.6)) * o.x * (1.0 - k * 0.6);
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb * (1.0 - hot * 0.85);
	EMISSION = em;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
