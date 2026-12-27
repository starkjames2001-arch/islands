// Soldiers: one mesh for each person, moved here and not by a skeleton. UV.x of each corner is the number of its part:
// 0 body, 1 and 2 left leg (upper, lower), 3 and 4 right leg, 5 arms with the weapon, 6 head.
// INSTANCE_CUSTOM: x = place in the step (radians), y = how fast it runs (0 to 1),
// z = -1 lies, 0 stands, 1 kneels, 2 sits, w = the weapon: 0 carried low, 1 aimed, 2 over the head to throw.
const float MEN_SIZE = 1.35;
const vec2 HIP = vec2(0.0, 0.92);
const vec2 KNEE = vec2(0.0, 0.47);
const vec2 SHOULDER = vec2(0.02, 1.38);
const vec2 NECK = vec2(0.0, 1.5);

void turn_part(inout vec3 v, inout vec3 n, vec2 at, float a) {
	float c = cos(a);
	float s = sin(a);
	v.xy = at + vec2((v.x - at.x) * c - (v.y - at.y) * s, (v.x - at.x) * s + (v.y - at.y) * c);
	n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c);
}

void pose(inout vec3 v, inout vec3 n, float part, vec4 how) {
	float run = how.y;
	float lie = clamp(-how.z, 0.0, 1.0);
	float sit = clamp(how.z - 1.0, 0.0, 1.0);
	float kneel = clamp(how.z, 0.0, 1.0) - sit;
	if (part > 0.5 && part < 4.5) {
		bool left = part < 2.5;
		float step_at = how.x + (left ? 0.0 : PI);
		float hip = sin(step_at) * 0.85 * run + 0.18 * run;
		float knee = run * (0.35 + 1.15 * max(0.0, cos(step_at)));
		hip += kneel * (left ? 1.42 : -0.12) + sit * 1.35;
		knee += kneel * (left ? 1.42 : 1.45) + sit * 1.25;
		if (part > 3.5 || (left && part > 1.5)) {
			turn_part(v, n, KNEE, -knee);
		}
		turn_part(v, n, HIP, hip);
		v.z += (left ? -0.10 : 0.10) * lie;
	} else {
		if (part > 5.5) {
			turn_part(v, n, NECK, lie * 1.15 + run * 0.12);
		} else if (part > 4.5) {
			float aim = min(how.w, 1.0);
			float up = max(how.w - 1.0, 0.0);
			float low = (1.0 - aim) * (1.0 - lie * 0.75);
			turn_part(v, n, SHOULDER, -0.75 * low + sin(how.x) * 0.12 * run + up * 2.0 + lie * 1.38);
		}
		turn_part(v, n, HIP, -0.24 * run - 0.12 * kneel - 0.05 * sit);
	}
	turn_part(v, n, HIP, -1.42 * lie);
	v.y -= (kneel + sit) * 0.40 + lie * 0.72 - abs(sin(how.x)) * 0.07 * run;
	v *= MEN_SIZE;
}
