// NASA Blue Marble / cloud composite + NASA SVS J2000 star map.
// See docs/EARTH_AND_MISSION_AUDIO.md for dates, provenance and limits.
// Distances in km except for the local water waves. EYEDIR is cabin-relative.
shader_type sky;
render_mode disable_fog;

uniform sampler2D earth_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D star_map : source_color, filter_linear_mipmap, repeat_enable;
uniform mat3 eci_from_cabin = mat3(1.0);
uniform mat3 ecef_from_eci = mat3(1.0);
uniform vec3 observer_eci_km = vec3(6578.137, 0.0, 0.0);
uniform vec3 sun_eci = vec3(1.0, 0.0, 0.0);
uniform float sun_angular_radius = 0.00465;
uniform float solar_visibility = 1.0;
uniform vec3 moon_eci = vec3(0.0, 1.0, 0.0);
uniform float moon_angular_radius = 0.0045;
uniform float earth_radius_km = 6378.137;
uniform float altitude_km = 200.0;
uniform mat3 wave_vectors = mat3(1.0);
uniform vec3 wave_phase = vec3(0.0);

const float CLOUD_HEIGHT = 6.0;
const float SPACE = 1e8;

vec2 earth_uv(vec3 n) {
	return vec2(0.5 + atan(n.y, n.x) / TAU, clamp(0.5 - asin(clamp(n.z, -1.0, 1.0)) / PI, 0.0001, 0.9999));
}

// Use the short derivative across the longitude seam so the mip level
// doesn't jump to the blurriest texture when a view crosses the dateline.
vec4 map_sample(sampler2D tex, vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	dx.x -= round(dx.x);
	dy.x -= round(dy.x);
	return textureGrad(tex, uv, dx, dy);
}

// Ray from the same observer through concentric spherical shells. Keep
// small differences (especially at splashdown) out of the large squares.
vec2 shell_interval(float b, float height) {
	float c = (altitude_km - height) * (2.0 * earth_radius_km + altitude_km + height);
	float h = b * b - c;
	if (h < 0.0) { return vec2(-1.0); }
	float q = -b - (b < 0.0 ? -sqrt(h) : sqrt(h));
	if (q == 0.0) { return vec2(0.0); }
	float other = c / q;
	return vec2(min(q, other), max(q, other));
}

vec3 atmosphere(vec3 d, float b, float surface_distance, vec3 background, bool coarse) {
	vec2 interval = shell_interval(b, 80.0);
	float start = max(interval.x, 0.0);
	float end = min(interval.y, surface_distance);
	if (end <= start) { return background; }
	// Concentrate the extra work at the long tangent paths through the limb.
	int samples = coarse ? 4 : ((end - start > 300.0) ? 16 : 8);
	float step_km = (end - start) / float(samples);
	vec3 beta = vec3(0.0058, 0.0135, 0.0331);
	float optical_depth = 0.0;
	vec3 scattered = vec3(0.0);
	float mu = dot(d, sun_eci);
	float phase = 0.75 * (1.0 + mu * mu);
	float disc = sun_angular_radius * earth_radius_km;
	for (int i = 0; i < samples; i++) {
		vec3 p = observer_eci_km + d * (start + (float(i) + 0.5) * step_km);
		float r = length(p);
		float h = max(r - earth_radius_km, 0.0);
		float density = exp(-h / 8.0);
		float layer = density * step_km;
		optical_depth += layer * 0.5;
		// Each air sample can still see the Sun after the observer enters shadow.
		float along_sun = dot(p, sun_eci);
		float limb = sqrt(h * (r + earth_radius_km));
		float lit = smoothstep(-disc, disc, along_sun + limb);
		float sun_depth = density * 8.0 / max(along_sun / r, 0.05);
		scattered += exp(-beta * (optical_depth + sun_depth)) * beta * layer * phase * lit;
		optical_depth += layer * 0.5;
	}
	return background * exp(-beta * optical_depth) + scattered;
}

float cloud_density(vec3 p, bool coarse) {
	vec2 uv = earth_uv(normalize(ecef_from_eci * p));
	float mean = smoothstep(0.08, 0.85, map_sample(cloud_map, uv).r);
	if (coarse) { return mean; }
	// Estimated Earth-fixed substructure from the same cloud composite.
	// Integer frequencies meet at the longitude wrap. Keep clear sky clear.
	float detail = map_sample(cloud_map, uv * 9.0 + vec2(0.17, 0.41)).r * 0.65
		+ map_sample(cloud_map, uv * 47.0 + vec2(0.34, 0.73)).r * 0.35;
	return mean + 1.8 * (detail - 0.5) * mean * (1.0 - mean);
}

vec3 sea_normal(vec3 n, vec3 d, float distance_km) {
	if (distance_km >= 3.0) { return n; }
	vec3 delta_m = ecef_from_eci * d * (1000.0 * distance_km);
	vec3 angles = wave_phase + transpose(wave_vectors) * delta_m;
	// Fade crests separately as their projected wavelengths become subpixel.
	vec3 fade = vec3(1.0) - smoothstep(vec3(0.3, 0.15, 0.06), vec3(3.0, 1.4, 0.5), vec3(distance_km));
	vec3 slope = wave_vectors * (sin(angles) * fade * vec3(0.40, 0.16, 0.045));
	return normalize(n + transpose(ecef_from_eci) * slope);
}

vec3 surface_light(vec3 d, float ground, bool coarse) {
	vec3 p = observer_eci_km + d * ground;
	vec3 normal = normalize(p);
	vec2 uv = earth_uv(normalize(ecef_from_eci * p));
	vec3 surface = map_sample(earth_map, uv).rgb;
	float day = max(dot(normal, sun_eci), 0.0);
	if (day <= 0.0) { return surface * 0.003; }

	// Follow the ground-to-Sun ray to the same 6 km shell used for the
	// visible clouds. At local noon the shadow falls directly below them.
	float b = earth_radius_km * day;
	float h2 = CLOUD_HEIGHT * (2.0 * earth_radius_km + CLOUD_HEIGHT);
	float cloud_distance = h2 / (sqrt(b * b + h2) + b);
	float shadow = cloud_density(p + sun_eci * cloud_distance, coarse);

	// Approximate mask for the delivered ocean (sRGB 2,5,20). Relative
	// blue excess also catches dark linear samples after GPU compression.
	float blue = (surface.b - max(surface.r, surface.g)) / max(surface.b, 0.002);
	float water = smoothstep(0.28, 0.68, blue);
	vec3 color = surface * (1.6 * day);
	if (water > 0.0) {
		vec3 n = sea_normal(normal, d, ground);
		vec3 half_dir = normalize(sun_eci - d);
		float nh = max(dot(n, half_dir), 0.0);
		float nv = max(dot(n, -d), 0.0);
		float nl = max(dot(n, sun_eci), 0.0);
		float vh = clamp(dot(-d, half_dir), 0.001, 1.0);
		// Estimated isotropic wave-slope variance with water Fresnel and
		// geometric masking. The surface can reflect only incident sunlight.
		float variance = 0.022;
		float nh2 = max(nh * nh, 0.001);
		float lobe = exp((nh2 - 1.0) / (variance * nh2)) / (variance * nh2 * nh2);
		float fresnel = 0.0204 + 0.9796 * pow(1.0 - vh, 5.0);
		float masking = min(1.0, 2.0 * nh * min(nv, nl) / vh);
		float glint = lobe * fresnel * masking / (4.0 * max(nv, 0.04));
		color += vec3(1.6 * water * glint);
		if (ground < 3.0) {
			float grazing = 0.0204 + 0.9796 * pow(1.0 - min(nv, 1.0), 5.0);
			color += vec3(0.13, 0.29, 0.52) * grazing * day * water * (1.0 - smoothstep(0.0, 3.0, ground));
		}
	}
	return surface * 0.003 + color * (1.0 - 0.65 * shadow);
}

vec3 space_light(vec3 d, float edge) {
	vec2 uv = earth_uv(d);
	uv.x = 1.0 - uv.x;
	// Qualitative exposure adaptation. Sky rays clip the actual Sun disc
	// against Earth below, so the fraction is applied only to star gain.
	float air = 1.0 - smoothstep(20.0, 80.0, altitude_km);
	float gain = mix(0.12, 0.003, solar_visibility) * (1.0 - air * solar_visibility);
	vec3 col = map_sample(star_map, uv).rgb * gain;
	float disc = 1.0 - smoothstep(sun_angular_radius - edge, sun_angular_radius + edge, distance(d, sun_eci));
	col += vec3(8.0, 7.6, 7.0) * disc;
	float separation = distance(d, moon_eci);
	if (separation < moon_angular_radius + edge) {
		vec3 side = (d - moon_eci * dot(d, moon_eci)) / sin(moon_angular_radius);
		vec3 normal = side - moon_eci * sqrt(max(0.0, 1.0 - dot(side, side)));
		vec3 moon = vec3(0.45, 0.44, 0.42) * (max(dot(normal, sun_eci), 0.0) + 0.008);
		col = mix(moon, col, smoothstep(moon_angular_radius - edge, moon_angular_radius + edge, separation));
	}
	return col;
}

void sky() {
	vec3 d = normalize(eci_from_cabin * EYEDIR);
	float edge = clamp(0.5 * length(fwidth(d)), 0.00005, 0.0015);
	float b = dot(observer_eci_km, d);
	vec2 hit = shell_interval(b, 0.0);
	float ground = hit.x > 0.0 ? hit.x : SPACE;
	vec3 col;
	if (ground < SPACE) {
		col = surface_light(d, ground, AT_CUBEMAP_PASS);
	} else {
		col = space_light(d, edge);
	}
	vec2 clouds = shell_interval(b, CLOUD_HEIGHT);
	float cloud_hit = clouds.x > 0.0 ? clouds.x : clouds.y;
	if (cloud_hit > 0.0 && cloud_hit < ground) {
		vec3 p = observer_eci_km + d * cloud_hit;
		float cover = cloud_density(p, AT_CUBEMAP_PASS);
		float light = max(dot(normalize(p), sun_eci), 0.0);
		col = mix(col, vec3(0.94, 0.97, 1.0) * (0.004 + light * 1.6), cover);
	}
	COLOR = atmosphere(d, b, ground, col, AT_CUBEMAP_PASS);
}
