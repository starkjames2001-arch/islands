shader_type spatial;
// Painted steel: the colour of the vertex, dirt, a tread plate on the floor, and less sky light inside the room.
uniform float sky = 1.0; // light of the sky in the room
uniform vec4 rects[11]; // the feet of the furniture, for soft shadows on the floor
varying vec3 p;
varying vec3 n;

float hash(vec3 q) { q = fract(q * vec3(0.1031, 0.1130, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec3 q) {
	vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	vec3 c = COLOR.rgb;
	float m = COLOR.a;
	float big = noise(p * 1.7) * 0.6 + noise(p * 5.3) * 0.4;
	float run = noise(vec3(p.x * 9.0, p.y * 0.9, p.z * 9.0)); // water runs down the walls
	float wall = 1.0 - abs(n.y);
	c *= 0.82 + 0.30 * big - wall * 0.16 * smoothstep(0.55, 0.9, run);
	float rough = mix(0.88, 0.36, m) + (big - 0.5) * 0.22;
	// tread plate
	if (n.y > 0.9 && p.y > -0.02 && p.y < 0.006 && abs(p.x) < 7.95) {
		vec2 q = p.xz * 13.0; vec2 cell = floor(q); vec2 f = fract(q) - 0.5;
		float s = mod(cell.x + cell.y, 2.0) * 2.0 - 1.0; vec2 r = vec2(f.x + f.y * s, f.y - f.x * s) * 0.707;
		float w = fwidth(q.x) + fwidth(q.y);
		float bar = (1.0 - smoothstep(0.07, 0.07 + w, abs(r.x))) * (1.0 - smoothstep(0.33, 0.33 + w, abs(r.y))) * (1.0 - smoothstep(0.35, 0.9, w));
		c *= 1.0 + 0.55 * bar; rough -= 0.16 * bar;
		float path = smoothstep(1.1, 0.2, abs(abs(p.z) - 2.6)) * 0.12; c *= 1.0 + path; // worn by feet
	}
	// dark corners
	float open = 1.0;
	if (abs(p.x) < 8.6 && abs(p.z) < 6.02 && p.y > -0.05 && p.y < 3.25) {
		float side = min(6.0 - abs(p.z), p.x + 8.0);
		float corner = smoothstep(-0.1, 0.8, min(side, 9.0)) * 0.45 + 0.55;
		float low = smoothstep(-0.1, 0.9, p.y) * 0.4 + 0.6;
		float top = smoothstep(3.3, 2.5, p.y) * 0.2 + 0.8;
		float glass = 0.34 + 0.46 * smoothstep(-7.0, 7.5, p.x); // more sky near the windows
		if (n.y > 0.9 && p.y < 0.1) {
			float s = 1.0;
			for (int i = 0; i < 11; i++) { vec2 d = max(max(rects[i].xy - p.xz, p.xz - rects[i].zw), vec2(0.0)); s *= 1.0 - 0.72 * exp(-dot(d, d) * 14.0) ; }
			low *= s;
		}
		open = glass * corner * low * top * sky * (n.y < -0.5 ? 0.55 : 1.0);
		c *= mix(1.0, corner * low, 0.7);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	METALLIC = smoothstep(0.7, 1.0, m) * 0.45;
	SPECULAR = 0.35;
	AO = open;
	AO_LIGHT_AFFECT = 0.15;
}
