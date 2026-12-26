shader_type spatial;
render_mode diffuse_lambert, cull_disabled, shadows_disabled, skip_vertex_transform;
// Birds that circle over an island. The CPU writes a bird again only when a blast frightens it.
// Matrix of the instance: x = (time of the blast, how high it flees, place in the row), y = (size, height of its wave, 0), origin = middle of the circle
// INSTANCE_CUSTOM: x = radius, y = turns (radians each second, less than 0 = the other way), z = start angle, w = own rhythm
uniform float time = 0.0;

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec4 o = INSTANCE_CUSTOM;
	float age = max(0.0, time - a.x);
	float fear = a.y * smoothstep(0.0, 5.0, age) * (1.0 - smoothstep(18.0, 45.0, age));
	float t = time * o.y + o.z;
	float r = o.x * (1.0 + 0.22 * sin(t * 0.37 + o.w)) + fear * 1.4 + a.z;
	vec3 c = MODEL_MATRIX[3].xyz;
	c += vec3(cos(t), 0.0, sin(t)) * r;
	c.xz += vec2(sin(time * 0.05 + o.z), cos(time * 0.043 + o.z)) * 14.0;
	c.y += sin(time * 0.31 + o.w) * b.y + fear;
	vec3 f = vec3(-sin(t), 0.0, cos(t)) * sign(o.y);
	vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
	float bank = 0.35 * sign(o.y);
	vec3 u = normalize(vec3(0.0, 1.0, 0.0) + s * bank);
	s = cross(f, u);
	// they beat the wings for some time, then they glide
	float work = max(smoothstep(-0.2, 0.5, sin(time * 0.6 + o.w * 3.0)), step(0.5, fear));
	float beat = sin(time * 9.0 + o.w * 5.0) * 0.75 * work + 0.18 * (1.0 - work);
	vec3 v = VERTEX;
	v.y += abs(v.z) * beat;
	VERTEX = (VIEW_MATRIX * vec4(c + (f * v.x + u * v.y + s * v.z) * b.x, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(u, 0.0)).xyz);
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
