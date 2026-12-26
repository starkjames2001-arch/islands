shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 low = vec3(0.6); // colours are linear
uniform vec3 high = vec3(0.3);
uniform vec3 fog_col = vec3(0.6);
uniform vec3 sun_col = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.6);
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform float grey = 0.0;
uniform float cover = 0.2;
uniform float flash = 0.0;
uniform vec2 drift;
uniform float full = 1.0; // 0 for the simple sky
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 10.0, 1.0);
	POSITION.z = POSITION.w * 1e-7;
}

float dens(vec2 p) {
	float a = textureLod(noise, p * 0.05, 0.0).r;
	float b = textureLod(noise, p * 0.19 + 0.37, 0.0).r;
	return a * 0.72 + b * 0.28;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = max(d.y, 0.0);
	vec3 c = mix(low, high, pow(h, 0.5));
	float s = max(dot(d, sun_dir), 0.0);
	c = mix(c, sun_col * 0.9, pow(s, 6.0) * exp(-h * 5.0) * dusk * 0.8 * (1.0 - grey));
	float clear = 1.0 - grey * 0.92;
	// stars
	if (night > 0.05) {
		vec3 q = d * 190.0;
		vec3 i = floor(q);
		vec3 r = fract(sin(vec3(dot(i, vec3(12.9, 78.2, 37.7)), dot(i, vec3(39.3, 11.1, 71.7)), dot(i, vec3(73.1, 52.2, 9.7)))) * 43758.5);
		float st = smoothstep(0.32, 0.0, length(fract(q) - 0.3 - r * 0.4)) * step(0.985, r.x);
		c += st * night * clear * smoothstep(0.02, 0.25, h) * (0.4 + r.y * 1.6);
	}
	c += sun_col * (pow(s, 40.0) * 0.18 + pow(s, 400.0) * 0.5) * clear * mix(1.0, 0.25, night);
	c = mix(c, sun_col * mix(6.0, 1.6, night), smoothstep(mix(0.99925, 0.9996, night), mix(0.9995, 0.99972, night), s) * clear);
	// clouds: a flat layer, with a second look towards the sun for light and shade
	if (h > 0.012 && full > 0.5) {
		vec2 p = d.xz / (h + 0.10) * 1.9 + drift;
		float n = dens(p);
		float lim = mix(0.64, 0.30, cover);
		float a = smoothstep(lim, lim + 0.13, n);
		float n2 = dens(p + sun_dir.xz * 0.30);
		float lit = clamp(0.62 + (n - n2) * 4.2 - (n - lim) * 1.1, 0.0, 1.0);
		lit = mix(lit, floor(lit * 5.0 + 0.5) / 5.0, 0.55); // few clear steps, like painted
		vec3 cc = mix(cloud_dark, cloud_lit, lit) + sun_col * pow(s, 12.0) * 0.35 * clear * (1.0 - a * 0.6);
		c = mix(c, cc, a * smoothstep(0.012, 0.13, h) * 0.94);
	}
	c = mix(c, fog_col * (1.0 - 0.25 * pow(h, 0.6)), grey * (1.0 - smoothstep(0.0, 0.55, h) * 0.45));
	c = mix(fog_col, c, smoothstep(-0.01, 0.05 + grey * 0.12, d.y));
	c += vec3(0.5, 0.55, 0.65) * flash * (0.35 + h);
	ALBEDO = c;
}
