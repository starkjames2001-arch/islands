// The same waves as Sea.wave() in sea.gd
uniform float time = 0.0;
uniform float swell = 1.0;

float wave(vec2 p) {
	return (sin(dot(p, vec2(0.052, 0.046)) + time * 0.75) * 0.34
		+ sin(dot(p, vec2(-0.061, 0.112)) + time * 1.05) * 0.25
		+ sin(dot(p, vec2(0.21, 0.09)) + time * 1.5) * 0.15
		+ sin(dot(p, vec2(-0.17, 0.33)) - time * 1.9) * 0.09) * swell;
}

float hash2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.1);
}

// Triangles on the water, always at the same place in the world.
// xy = middle of the triangle, z = its random number
vec3 facet(vec2 p, float s, out vec2 a, out vec2 b, out vec2 c) {
	p += vec2(sin(p.y * 0.31 / s * 5.0), sin(p.x * 0.27 / s * 5.0)) * s * 0.10;
	vec2 q = p / s;
	vec2 i = floor(q + (q.x + q.y) * 0.3660254);
	vec2 v = i - (i.x + i.y) * 0.2113249;
	vec2 f = q - v;
	vec2 o = f.x > f.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	a = v * s;
	b = (v + o - 0.2113249) * s;
	c = (v + 1.0 - 0.4226497) * s;
	return vec3((a + b + c) / 3.0, hash2(i * 1.7 + o.x * 17.3));
}
