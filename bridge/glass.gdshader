shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_schlick_ggx;
// Window glass: a little dirt, and drops of water when it rains. UV is in metres
uniform float rain = 0.0;
float hash(vec2 q) { vec3 r = fract(vec3(q.xyx) * 0.1031); r += dot(r, r.yzx + 33.33); return fract((r.x + r.y) * r.z); }
void fragment() {
	float a = 0.025, bright = 0.5;
	vec2 streak = UV * vec2(1.0, 0.45);
	a += 0.03 * smoothstep(0.35, 0.0, abs(fract(streak.x * 0.5 + streak.y) - 0.5)); // light on the glass
	vec3 nn = NORMAL;
	if (rain > 0.01) {
		for (int l = 0; l < 2; l++) { // drops that stand
			float s = l == 0 ? 17.0 : 29.0; vec2 q = UV * s + float(l) * 7.7; vec2 i = floor(q), f = fract(q) - 0.5;
			float h = hash(i); float life = fract(TIME * 0.13 + h * 9.0); vec2 o = (vec2(hash(i + 3.1), hash(i + 8.7)) - 0.5) * 0.5;
			float r = 0.06 + 0.22 * hash(i + 1.7); float d = length(f - o); float on = step(1.0 - rain * 0.55, h) * smoothstep(0.0, 0.05, life) * smoothstep(1.0, 0.6, life);
			float rim = smoothstep(r, r * 0.55, d) * on; float lite = smoothstep(r * 0.6, 0.0, length(f - o - vec2(-r, r) * 0.35)) * on;
			a += rim * 0.17; bright = mix(bright, 0.12, rim * 0.6); bright += lite * 1.2; a += lite * 0.35;
		}
		vec2 q = vec2(UV.x * 5.0, UV.y); float col = floor(q.x), h = hash(vec2(col, 5.0)); // drops that run
		float y = fract(UV.y * 0.55 + TIME * (0.12 + 0.3 * h) + h * 7.0); float x = fract(q.x) - 0.5 - (h - 0.5) * 0.4 + sin(UV.y * 9.0 + h * 30.0) * 0.06;
		float tail = smoothstep(0.05, 0.0, abs(x)) * smoothstep(0.0, 0.5, y) * step(0.985, 1.0 - 0.02 * (1.0 - y)) * step(h, rain);
		a += tail * 0.10 * smoothstep(0.55, 1.0, 1.0 - y);
	}
	ALBEDO = vec3(0.55, 0.66, 0.70) * bright;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	ALPHA = clamp(a, 0.0, 0.6);
}
