shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 box = vec3(70.0, 44.0, 70.0);
uniform vec3 off;
uniform vec3 vel = vec3(0.0, -1.0, 0.0);
uniform float amount = 0.0;
uniform float inside = 0.0; // free space around the camera
uniform vec3 color = vec3(0.7);
varying float al;

void vertex() { // UV: end of the drop, side. UV2.x: random
	vec3 p = (fract(VERTEX + off) - 0.5) * box;
	float d = length(p.xz);
	vec3 q = p + vel * UV.x * (0.7 + UV2.x * 0.7);
	vec4 m = VIEW_MATRIX * vec4(q + CAMERA_POSITION_WORLD, 1.0);
	vec2 w = (VIEW_MATRIX * vec4(vel, 0.0)).xy;
	m.xy += normalize(vec2(-w.y, w.x) + 1e-4) * UV.y * (0.004 + 0.0008 * -m.z);
	POSITION = PROJECTION_MATRIX * m;
	al = step(UV2.x, amount) * smoothstep(box.x * 0.5, box.x * 0.3, d) * smoothstep(2.0, 6.0, d) * step(inside, d) * (1.0 - UV.x * 0.7);
}

void fragment() {
	if (al < 0.01) discard;
	ALBEDO = color;
	ALPHA = al * 0.42;
}
