// The three air-spaced parallel panes return a distant ray to its original
// direction. Blend with the current eye's background in place. This avoids a
// screen copy and keeps the limb fixed even at an oblique angle in multiview.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform float ior : hint_range(1.0, 2.5) = 1.52;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.01;
// Provisional single-pane normal transmission, including both interfaces.
// See art/materials/window_glass/MEASUREMENT.json and NASA TN D-3669.
uniform float transmission : hint_range(0.0, 1.0) = 0.92;
uniform float comfort_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 plasma_colour : source_color = vec3(1.0, 0.45, 0.15);
uniform float plasma_amount : hint_range(0.0, 3.0) = 0.0;
uniform float flow_phase = 0.0;
uniform float visual_level : hint_range(0.0, 1.0) = 1.0;
uniform float condensation : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pane_size = vec2(0.356, 0.203);
uniform float narrow_end = 1.0;

varying vec3 cabin_pos;
varying vec2 pane_pos;

void vertex() {
	cabin_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pane_pos = VERTEX.xz;
}

// Tile only along the flow direction. Using an integral number of cells
// per cycle keeps the moving layer continuous as its phase wraps.
float cell(vec2 p, float period) {
	p.y = mod(p.y, period);
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float eddies(vec2 p, float period) {
	p.y += period * flow_phase / TAU;
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(cell(i, period), cell(i + vec2(1.0, 0.0), period), f.x),
			mix(cell(i + vec2(0.0, 1.0), period), cell(i + vec2(1.0), period), f.x), f.y);
}

// Sparse, fixed droplets on the colder rim. Work in the pane plane, so the
// pattern moves with its hatch and has the same depth for both eyes.
float film(vec2 p) {
	vec2 uv = p / pane_size;
	float oval = length(vec2((uv.x + 0.10 * narrow_end) / 0.60, uv.y * 2.0));
	float cut = -uv.x * 2.0 * narrow_end;
	float rim = smoothstep(0.63, 1.0, max(oval, cut));
	vec2 grid = p * 176.0;
	vec2 tile = floor(grid);
	vec2 centre = vec2(cell(tile, 97.0), cell(tile + 31.0, 97.0)) * 0.58 + 0.21;
	float r = cell(tile + 7.4, 97.0) * 0.17;
	float pixel = max(0.025, length(fwidth(grid)) * 0.38);
	float d = length(fract(grid) - centre);
	float drop = (1.0 - smoothstep(r, r + pixel, d)) * (1.0 - smoothstep(0.1, 0.4, pixel));
	return rim * (0.47 + 0.53 * drop);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ROUGHNESS = surface_roughness;
	float ratio = (ior - 1.0) / (ior + 1.0);
	float f0 = ratio * ratio;
	SPECULAR = clamp(sqrt(f0 / 0.16), 0.0, 1.0);
	float cosine = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// The Schlick angular loss relative to normal incidence is 1 - (1-cos)^5.
	// Apply it to six interfaces without counting normal reflectance twice.
	float pass = 1.0 - pow(1.0 - cosine, 5.0);
	float pane = transmission * pass * pass;
	float through = pane * pane * pane;
	if (condensation > 0.0) {
		float wet = condensation * film(pane_pos);
		through *= 1.0 - 0.20 * wet;
		ROUGHNESS = mix(surface_roughness, 0.55, wet);
		ALBEDO = vec3(0.44, 0.57, 0.68) * wet;
	}

	// Angular distance from this eye's optical axis. Leave the cabin intact.
	float radius = length(VIEW.xy) / max(abs(VIEW.z), 0.001);
	float fade = comfort_amount * smoothstep(mix(0.25, 0.06, comfort_amount),
			mix(0.95, 0.5, comfort_amount), radius);
	vec3 glow = vec3(0.0);
	if (plasma_amount > 0.0) {
		// Estimated optical depth, not a temperature or radio blackout model.
		// A broad moving sheet follows the fore/aft axis. Sample in cabin
		// metres so eyes agree and the two hatches see different parts of it.
		float heat = plasma_amount / 3.0;
		vec2 p = cabin_pos.xz;
		// Flow from the aft shield towards the nose (-Z). Warp the
		// smaller structures with the same broad shear layer in each eye.
		float bend = eddies(p * vec2(14.0, 9.0), 8.0) - 0.5;
		p.x += 0.036 * bend;
		float sheet = eddies(p * vec2(24.0, 12.0), 11.0);
		p.x += 0.016 * (sheet - 0.5);
		float streaks = eddies(p * vec2(65.0, 19.0), 19.0);
		float fine = eddies(p * vec2(168.0, 55.0), 51.0);
		float flow = smoothstep(0.05, 0.95, 0.52 * sheet + 0.31 * streaks + 0.17 * fine + 0.17 * bend);
		// Keep the heating cue at minimum detail while removing moving streaks.
		flow = mix(0.5, flow, visual_level);
		float depth = heat * heat * (0.5 + 1.45 * flow) / max(cosine, 0.4);
		float clear = exp(-depth);
		through *= clear;
		vec3 hot = mix(plasma_colour, vec3(1.0, 0.54, 0.17), heat * flow);
		glow = hot * (0.24 + heat * (0.36 + flow * 0.68)) * (1.0 - clear);
	}
	// blend_mix multiplies emission by alpha. Compensate for that factor
	// so extinction and emitted radiance remain independent.
	float opacity = 1.0 - through * (1.0 - fade);
	EMISSION = glow * (1.0 - fade) / max(opacity, 0.001);
	ALPHA = opacity;
}
