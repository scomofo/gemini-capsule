// NASA Blue Marble / cloud composite + NASA SVS J2000 star map.
// See docs/EARTH_AND_MISSION_AUDIO.md for dates, provenance and limits.
// All positions below are kilometres. EYEDIR remains in the cabin frame.
shader_type sky;
render_mode disable_fog;

uniform sampler2D earth_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D star_map : source_color, filter_linear_mipmap, repeat_enable;
uniform mat3 eci_from_cabin = mat3(1.0);
uniform mat3 ecef_from_eci = mat3(1.0);
uniform vec3 observer_eci_km = vec3(6578.137, 0.0, 0.0);
uniform vec3 sun_eci = vec3(1.0, 0.0, 0.0);
uniform vec3 moon_eci = vec3(0.0, 1.0, 0.0);
uniform float moon_angular_radius = 0.0045;
uniform float earth_radius_km = 6378.137;

vec2 earth_uv(vec3 n) {
	return vec2(0.5 + atan(n.y, n.x) / TAU, clamp(0.5 - asin(clamp(n.z, -1.0, 1.0)) / PI, 0.0001, 0.9999));
}

vec2 sphere_interval(vec3 o, vec3 d, float radius) {
	float b = dot(o, d);
	float h = b * b - dot(o, o) + radius * radius;
	if (h < 0.0) { return vec2(-1.0); }
	float s = sqrt(h);
	return vec2(-b - s, -b + s);
}

vec3 atmosphere(vec3 o, vec3 d, float surface_distance, vec3 background) {
	vec2 interval = sphere_interval(o, d, earth_radius_km + 80.0);
	float begin = max(interval.x, 0.0);
	float end = min(interval.y, surface_distance);
	if (end <= begin) { return background; }
	float step_km = (end - begin) / 8.0;
	vec3 beta = vec3(0.0058, 0.0135, 0.0331);
	float optical_depth = 0.0;
	vec3 scattered = vec3(0.0);
	float mu = dot(d, sun_eci);
	float phase = 0.75 * (1.0 + mu * mu);
	for (int i = 0; i < 8; i++) {
		vec3 p = o + d * (begin + (float(i) + 0.5) * step_km);
		float density = exp(-max(length(p) - earth_radius_km, 0.0) / 8.0);
		float layer = density * step_km;
		optical_depth += layer * 0.5;
		float sun_height = dot(normalize(p), sun_eci);
		// Earth shadow, including samples above the night-side limb.
		vec2 shadow = sphere_interval(p, sun_eci, earth_radius_km);
		float lit = shadow.x > 0.0 ? 0.0 : 1.0;
		float sun_depth = density * 8.0 / max(sun_height, 0.08);
		scattered += exp(-beta * (optical_depth + sun_depth)) * beta * layer * phase * lit;
		optical_depth += layer * 0.5;
	}
	return background * exp(-beta * optical_depth) + scattered;
}

void sky() {
	vec3 d = normalize(eci_from_cabin * EYEDIR);
	vec3 o = observer_eci_km;
	vec2 sky_uv = earth_uv(d);
	sky_uv.x = 1.0 - sky_uv.x;
	// Qualitative eye/exposure adaptation, not catalogue photometry. Keep
	// daytime space black and suppress stars entirely in the daytime air.
	float daylight = smoothstep(-0.15, 0.15, dot(normalize(o), sun_eci));
	float air = 1.0 - smoothstep(20.0, 80.0, length(o) - earth_radius_km);
	float star_gain = mix(0.12, 0.003, daylight) * (1.0 - air * daylight);
	vec3 col = texture(star_map, sky_uv).rgb * star_gain;
	float sun_disc = smoothstep(cos(0.0048), cos(0.0045), dot(d, sun_eci));
	col += vec3(8.0, 7.6, 7.0) * sun_disc;
	// Preserve the existing ephemeris Moon, with a smooth phase-lit disc.
	float moon_dot = dot(d, moon_eci);
	if (moon_dot > cos(moon_angular_radius)) {
		vec3 side = (d - moon_eci * moon_dot) / sin(moon_angular_radius);
		vec3 normal = side - moon_eci * sqrt(max(0.0, 1.0 - dot(side, side)));
		col = vec3(0.45, 0.44, 0.42) * (max(dot(normal, sun_eci), 0.0) + 0.008);
	}
	vec2 hit = sphere_interval(o, d, earth_radius_km);
	float ground = hit.x > 0.0 ? hit.x : 1e8;
	if (ground < 1e8) {
		vec3 p = o + d * ground;
		vec3 normal = normalize(p);
		vec2 uv = earth_uv(normalize(ecef_from_eci * p));
		vec3 surface = texture(earth_map, uv).rgb;
		float day = max(dot(normal, sun_eci), 0.0);
		// Blue-dominant ocean mask; avoids inventing a modern night-light map.
		float water = smoothstep(0.015, 0.08, surface.b - max(surface.r, surface.g));
		vec3 half_vector = normalize(sun_eci - d);
		float glint = pow(max(dot(normal, half_vector), 0.0), 180.0) * water * day;
		float cloud_shadow = texture(cloud_map, uv + vec2(0.0003, 0.0002)).r;
		col = surface * (0.003 + day * 1.6) * (1.0 - 0.24 * cloud_shadow) + vec3(0.65) * glint;
	}
	vec2 clouds = sphere_interval(o, d, earth_radius_km + 6.0);
	float cloud_hit = clouds.x > 0.0 ? clouds.x : clouds.y;
	if (cloud_hit > 0.0 && cloud_hit < ground) {
		vec3 p = o + d * cloud_hit;
		float cover = texture(cloud_map, earth_uv(normalize(ecef_from_eci * p))).r;
		float light = max(dot(normalize(p), sun_eci), 0.0);
		col = mix(col, vec3(0.94, 0.97, 1.0) * (0.004 + light * 1.6), smoothstep(0.08, 0.85, cover));
	}
	COLOR = atmosphere(o, d, ground, col);
}
