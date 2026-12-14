// Estimated artwork. A stable angular grid lives in the ball's own frame.
// Screen-space derivatives fade the fine marks once they are sub-pixel.
shader_type spatial;
uniform bool scale_lit = false;
varying vec3 sphere;

void vertex() {
	sphere = VERTEX;
}

float stroke(float distance_deg, float half_width, float pixel) {
	float aa = max(0.02, pixel * 0.5);
	return 1.0 - smoothstep(half_width - aa, half_width + aa, distance_deg);
}

float interval(float angle, float step_deg) {
	return abs(fract(angle / step_deg + 0.5) - 0.5) * step_deg;
}

void fragment() {
	vec3 d = normalize(sphere);
	float pitch = degrees(asin(clamp(d.y, -1.0, 1.0)));
	float yaw = degrees(atan(d.x, d.z));
	float lat_scale = length(d.xz);
	float px = degrees(max(length(dFdx(d)), length(dFdy(d))));
	float meridian = interval(yaw, 30.0) * lat_scale;
	float parallel = interval(pitch, 30.0);
	float major = stroke(min(meridian, parallel), 0.48, px);
	float pitch_tick = max(stroke(interval(pitch, 10.0), 0.48, px) * stroke(meridian, 3.1, px),
			stroke(interval(pitch, 5.0), 0.30, px) * stroke(meridian, 1.6, px));
	float yaw_tick = stroke(interval(yaw, 10.0) * lat_scale, 0.4, px) * stroke(abs(pitch), 3.0, px);
	float fine = max(pitch_tick, yaw_tick) * (1.0 - smoothstep(1.3, 3.6, px));
	float grid = max(major, fine) * smoothstep(0.08, 0.27, lat_scale);
	float horizon = stroke(abs(pitch), 0.95, px);
	float upper = smoothstep(-px, px + 0.001, pitch);
	vec3 paint = mix(vec3(0.012, 0.013, 0.016), vec3(0.36, 0.37, 0.38), upper);
	vec3 ink = mix(vec3(0.83), vec3(0.022), upper);
	ALBEDO = mix(mix(paint, ink, grid), vec3(0.84), horizon);
	ROUGHNESS = 0.64;
	if (scale_lit) {
		EMISSION = ALBEDO * vec3(0.15, 0.134, 0.11);
	}
}
