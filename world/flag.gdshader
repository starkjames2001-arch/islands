shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform float time = 0.0;
uniform float wind = 0.25;
instance uniform vec4 cloth : source_color = vec4(0.9, 0.9, 0.87, 1.0);

void vertex() {
	float k = VERTEX.x;
	VERTEX.z += sin(k * 1.1 - time * (4.0 + wind * 4.0)) * 0.11 * k;
	VERTEX.y -= k * k * 0.018 * (1.0 - wind);
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float s = step(0.66, UV.y) + step(UV.y, 0.34);
	ALBEDO = mix(vec3(0.75, 0.75, 0.7), cloth.rgb, clamp(s + step(cloth.r + cloth.g + cloth.b, 2.0), 0.0, 1.0));
	ROUGHNESS = 0.9;
	EMISSION = ALBEDO * 0.12;
	SPECULAR = 0.1;
}
