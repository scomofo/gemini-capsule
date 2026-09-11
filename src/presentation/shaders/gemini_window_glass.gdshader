// Gemini multi-pane window glass.
//
// Dielectric, IOR 1.52. Screen-space refraction is an approximation: Godot's
// spatial shaders have no true volumetric refraction, so the offset below
// bends the background by the Snell direction without knowing the real path
// length through the panes.
//
// Four things here are deliberate, because each is a mistake that is easy to
// make and hard to see afterwards:
//
//  1. The refracted background goes to EMISSION, not ALBEDO. Anything written
//     to ALBEDO is multiplied by scene lighting, so a view of the Earth
//     through the window would darken whenever the cabin fell into shadow.
//  2. SPECULAR is left at its default. It is Godot's dielectric specular
//     intensity, not a Fresnel output: specular_schlick_ggx already applies
//     Schlick in the BRDF, so assigning a Fresnel term there counts it twice
//     and blows out the grazing angles.
//  3. Clearcoat uses the CLEARCOAT and CLEARCOAT_ROUGHNESS built-ins rather
//     than being folded into SPECULAR, which is the same double-count again.
//  4. The imperfection map is hint_default_black and multiplies rather than
//     adds. An unassigned sampler2D in Godot defaults to WHITE, so an added
//     map would set ROUGHNESS to 1.0 and render polished glass as frosted
//     plastic the moment nobody assigned a texture.
//
// Values: art/materials/window_glass/MEASUREMENT.json (declared_reflectance_v1).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 body_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ior : hint_range(1.0, 2.5) = 1.52;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.01;

// Transmission, not a colour multiply. 1.0 is a clear pane.
uniform float transmission : hint_range(0.0, 1.0) = 0.92;
uniform float refraction_scale : hint_range(0.0, 0.5) = 0.05;

uniform float clearcoat_amount : hint_range(0.0, 1.0) = 1.0;
uniform float clearcoat_roughness : hint_range(0.0, 1.0) = 0.0;

// Black default: with no texture assigned this contributes nothing.
uniform sampler2D imperfection_map : hint_default_black, filter_linear_mipmap;
uniform float imperfection_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec2 texture_scale = vec2(1.0, 1.0);

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// Re-entry plasma proxy. Presentation only; 0 is a clear pane.
uniform vec3 plasma_colour : source_color = vec3(1.0, 0.45, 0.15);
uniform float plasma_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float smudge = texture(imperfection_map, UV * texture_scale).r;
	ROUGHNESS = clamp(surface_roughness + smudge * imperfection_strength, 0.0, 1.0);
	METALLIC = 0.0;

	// The glass body itself is near black; it tints what passes through.
	ALBEDO = body_tint.rgb * 0.0;

	vec3 refracted = refract(-VIEW, NORMAL, 1.0 / ior);
	vec2 offset = refracted.xy * refraction_scale;
	vec3 behind = texture(screen_texture, SCREEN_UV + offset).rgb;

	// Fresnel decides how much is transmitted, so the pane goes mirror-like at
	// grazing angles without the reflection being added twice.
	float f0 = pow((1.0 - ior) / (1.0 + ior), 2.0);
	float fresnel = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);

	vec3 transmitted = behind * body_tint.rgb * transmission * (1.0 - fresnel);
	EMISSION = mix(transmitted, plasma_colour * 2.0, plasma_amount);
	ALPHA = 1.0;

	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
}
