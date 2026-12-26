shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://world/waves.gdshaderinc"

uniform sampler2D coast : filter_linear, repeat_disable, hint_default_black; // distance to the land, 0 = land, 1 = 80 m
uniform vec4 area = vec4(-200.0, -200.0, 2800.0, 2000.0);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.085, 0.205, 0.29);
uniform vec3 mid : source_color = vec3(0.135, 0.34, 0.41);
uniform vec3 shallow : source_color = vec3(0.32, 0.62, 0.58);
uniform vec3 foam_color : source_color = vec3(0.90, 0.95, 0.95);
uniform vec3 sky_low = vec3(0.6, 0.7, 0.75); // linear
uniform vec3 sky_high = vec3(0.2, 0.35, 0.5);
uniform float storm = 0.0;
uniform float cover = 0.2;
uniform float detail = 1.0;

varying vec3 wp;

float land(vec2 p) {
	vec2 q = (p - area.xy) / area.zw;
	vec2 e = step(vec2(0.0), q) * step(q, vec2(1.0));
	return mix(1.0, textureLod(coast, q, 0.0).r, e.x * e.y) * 80.0;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(VERTEX.xz);
	float k = smoothstep(0.0, 14.0, land(wp.xz)) * 0.75 + 0.25;
	VERTEX.y += wave(wp.xz) * k * (1.0 - smoothstep(250.0, 900.0, d));
	VERTEX.y -= d * d * 1.2e-6; // the edge of the world is a little lower
	wp.y = VERTEX.y;
}

vec3 slope(vec2 p, float s, float k, out vec3 f) {
	vec2 a, b, c;
	f = facet(p, s, a, b, c);
	// each corner moves a little, so that no two triangles look the same
	vec3 A = vec3(a.x, wave(a) + (hash2(floor(a * 3.0 + 0.5)) - 0.5) * k, a.y);
	vec3 B = vec3(b.x, wave(b) + (hash2(floor(b * 3.0 + 0.5)) - 0.5) * k, b.y);
	vec3 C = vec3(c.x, wave(c) + (hash2(floor(c * 3.0 + 0.5)) - 0.5) * k, c.y);
	vec3 n = normalize(cross(B - A, C - A));
	return n.y < 0.0 ? -n : n;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 fw = fwidth(p);
	float px = max(fw.x, fw.y);
	float dist = length(VERTEX);
	vec3 f1, f2;
	vec3 n2 = slope(p, 31.0, 1.7 * swell, f2);
	float w2 = 1.0 - smoothstep(5.0, 20.0, px);
	float w1 = 1.0 - smoothstep(0.9, 3.2, px);
	vec3 n = mix(vec3(0.0, 1.0, 0.0), n2, w2 * 0.8);
	float tint = (f2.z - 0.5) * 0.35 * w2;
	if (w1 > 0.01) {
		vec3 n1 = slope(p, 5.6, 0.42 * swell, f1);
		n = mix(n, n1, w1);
		tint += (f1.z - 0.5) * 0.45 * w1;
	} else {
		f1 = vec3(p, 0.5);
	}
	n = normalize(n);

	float d = land(p);
	float big = texture(noise, p * 0.0011 + time * 0.0006).r;
	float cloud = smoothstep(0.62 - cover * 0.35, 0.95 - cover * 0.25, texture(noise, p * 0.00022 + vec2(time * 0.0016, 0.0)).r);
	vec3 c = mix(deep, mid, clamp(big * 0.9 - 0.25 + tint * 0.8 + wp.y * 0.12, 0.0, 1.0));
	float sh = exp(-d / 9.0);
	c = mix(c, shallow * (1.0 + tint * 0.6), sh * 0.85);
	c = mix(c, vec3(0.52, 0.47, 0.33), exp(-d / 1.8) * 0.45);
	c *= 1.0 - cloud * 0.22 * (1.0 - storm);

	// foam: small white triangles. At the coast, and on high waves in a storm
	float foam = 0.0;
	if (px < 6.0) {
		vec2 a, b, e;
		vec3 g = facet(p + vec2(time * 0.12, 0.0), 1.9, a, b, e);
		float dd = mix(land(g.xy), d, smoothstep(0.6, 2.0, px));
		float beat = sin(time * 0.7 + g.x * 0.035 + g.y * 0.028);
		float edge = 1.0 - smoothstep(0.5, 3.6 + beat * 1.3, dd + g.z * 2.6);
		float ring = smoothstep(0.86, 1.0, sin(dd * 0.55 + time * 0.55 + texture(noise, p * 0.012).r * 9.0)) * smoothstep(17.0, 5.0, dd) * step(0.35, g.z);
		foam = max(step(0.3, edge), ring * 0.55);
		float crest = wave(g.xy) / swell;
		foam = max(foam, step(0.985 - storm * 0.10 - 0.012 * swell, g.z * 0.55 + crest * 0.62 + texture(noise, p * 0.004 - time * 0.004).r * 0.22) * storm * 0.75);
		foam *= 1.0 - smoothstep(3.0, 6.0, px);
	}
	foam = max(foam, (1.0 - smoothstep(0.5, 5.0, d)) * smoothstep(2.0, 5.0, px) * 0.8);

	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	fr = min(fr, 0.75) * (1.0 - foam);
	vec3 rv = reflect(-VIEW, NORMAL);
	float up = clamp((INV_VIEW_MATRIX * vec4(rv, 0.0)).y, 0.0, 1.0);
	vec3 sky = mix(sky_low, sky_high, pow(up, 0.6));
	ALBEDO = mix(c, foam_color, foam) * (1.0 - fr * 0.7);
	EMISSION = sky * fr * 0.85;
	SPECULAR = 0.5 * (1.0 - foam) * (1.0 - 0.95 * smoothstep(0.2, 0.7, px) * smoothstep(0.1, 0.6, nv));
	ROUGHNESS = mix(mix(0.16, 0.42, smoothstep(0.3, 6.0, px)), 1.0, foam);
}
