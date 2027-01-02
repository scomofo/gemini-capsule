shader_type canvas_item;
render_mode unshaded;

// Equirectangular Blue Marble texture, page centre and span in degrees.
uniform vec2 centre = vec2(0.0);
uniform vec2 span = vec2(360.0, 180.0);
uniform vec3 sun_fixed = vec3(1.0, 0.0, 0.0);
uniform bool show_night = true;

void fragment() {
	vec2 geo = centre + (UV - 0.5) * span * vec2(1.0, -1.0);
	vec2 earth_uv = vec2(fract(geo.x / 360.0 + 0.5), 0.5 - geo.y / 180.0);
	vec3 image = texture(TEXTURE, earth_uv).rgb;
	vec2 rad = radians(geo);
	vec3 normal = vec3(cos(rad.y) * cos(rad.x), cos(rad.y) * sin(rad.x), sin(rad.y));
	float elevation = dot(normal, sun_fixed);
	float sunlight = show_night ? smoothstep(-0.11, 0.16, elevation) : 1.0;
	vec3 day = image * vec3(0.84, 0.94, 0.98) + vec3(0.022, 0.071, 0.102);
	vec3 night = image * vec3(0.29, 0.42, 0.54) + vec3(0.016, 0.031, 0.052);
	vec3 shaded = mix(night, day, sunlight);
	float edge = max(0.0004, fwidth(elevation));
	float dusk = show_night ? 1.0 - smoothstep(0.0, edge * 1.25, abs(elevation)) : 0.0;
	COLOR = vec4(mix(shaded, vec3(1.0, 0.77, 0.47), 0.8 * dusk), 1.0);
}
