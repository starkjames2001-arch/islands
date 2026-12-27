shader_type spatial;
// Painted steel of the rooms: the colour of the vertex, dirt, rust, a tread plate where the material is 0.6, and dark corners.
// The same look as bridge/room.gdshader, for a room of any size. The alpha of the colour: 0 cloth, 0.5 paint, 0.6 tread plate, 1 bare metal.
uniform float sky = 0.5; // light without a lamp
uniform float rust = 0.5;
uniform vec3 fill = vec3(0.0); // light that comes back from the walls
uniform vec3 lo; // the corners of the room
uniform vec3 hi;
uniform int feet = 0;
uniform vec4 rects[28]; // the feet of the furniture, for soft shadows on the floor
uniform int burns = 0; // black places: middle, radius
uniform vec4 burn[4];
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
	float big = noise(p * 1.7 + 40.0) * 0.6 + noise(p * 5.3 + 40.0) * 0.4;
	float run = noise(vec3(p.x * 9.0, p.y * 0.9, p.z * 9.0) + 40.0); // water runs down the walls
	float wall = 1.0 - abs(n.y);
	bool paint = m > 0.4 && m < 0.65;
	c *= 0.84 + 0.28 * big - wall * 0.14 * smoothstep(0.55, 0.9, run);
	float rough = mix(0.88, 0.36, m) + (big - 0.5) * 0.22;
	if (paint) { // rust comes through the paint, most of all low on the walls
		float low = 1.0 - smoothstep(0.0, 1.6, p.y - lo.y);
		float r = smoothstep(0.71 - 0.11 * low * wall, 0.84, noise(p * 3.4 + 90.0) * 0.7 + run * wall * 0.3 + noise(p * 14.0) * 0.12) * rust;
		c = mix(c, vec3(0.105, 0.040, 0.017) * (0.6 + noise(p * 21.0)), r * 0.85);
		rough = mix(rough, 0.95, r);
	}
	if (m > 0.55 && m < 0.65 && n.y > 0.9) { // tread plate
		vec2 q = p.xz * 13.0; vec2 cell = floor(q); vec2 f = fract(q) - 0.5;
		float s = mod(cell.x + cell.y, 2.0) * 2.0 - 1.0; vec2 r = vec2(f.x + f.y * s, f.y - f.x * s) * 0.707;
		float w = fwidth(q.x) + fwidth(q.y);
		float bar = (1.0 - smoothstep(0.07, 0.07 + w, abs(r.x))) * (1.0 - smoothstep(0.33, 0.33 + w, abs(r.y))) * (1.0 - smoothstep(0.35, 0.9, w));
		c *= 1.0 + 0.55 * bar; rough -= 0.16 * bar;
	}
	float soot = 0.0;
	for (int i = 0; i < burns; i++) {
		float d = distance(p * vec3(1.0, 0.8, 1.0), burn[i].xyz * vec3(1.0, 0.8, 1.0)) / burn[i].w;
		soot = max(soot, 1.0 - smoothstep(0.45, 1.0, d + (noise(p * 2.3 + 7.0) - 0.5) * 0.55 + (noise(p * 7.0) - 0.5) * 0.25));
	}
	if (soot > 0.0) { // black, and grey ash where it lies flat
		float grey = noise(p * 3.1 + 3.0) * 0.55 + noise(p * 13.0) * 0.3 + noise(p * 37.0) * 0.15;
		vec3 ash = mix(vec3(0.016, 0.013, 0.011), vec3(0.060, 0.054, 0.050), smoothstep(0.3, 0.8, grey) * (0.5 + 0.5 * max(n.y, 0.0))) + c * 0.09;
		c = mix(c, ash, soot);
		rough = mix(rough, 0.95, soot);
		m *= 1.0 - soot;
	}
	// dark corners
	vec2 a = min(p.xz - lo.xz, hi.xz - p.xz);
	float corner = smoothstep(-0.1, 0.8, min(a.x, a.y)) * 0.45 + 0.55;
	float low = smoothstep(-0.1, 0.9, p.y - lo.y) * 0.35 + 0.65;
	float top = smoothstep(-0.1, 0.8, hi.y - p.y) * 0.3 + 0.7;
	if (n.y > 0.9 && p.y < lo.y + 0.1) {
		float s = 1.0;
		for (int i = 0; i < feet; i++) { vec2 d = max(max(rects[i].xy - p.xz, p.xz - rects[i].zw), vec2(0.0)); s *= 1.0 - 0.72 * exp(-dot(d, d) * 14.0); }
		low *= s;
	}
	float open = corner * low * top;
	c *= mix(1.0, open, 0.7);
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	METALLIC = smoothstep(0.7, 1.0, m) * 0.45;
	SPECULAR = 0.35;
	EMISSION = c * fill * open * (0.8 + 0.3 * n.y);
	AO = open * sky * (n.y < -0.5 ? 0.6 : 1.0);
	AO_LIGHT_AFFECT = 0.15;
}
