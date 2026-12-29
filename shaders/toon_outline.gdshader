shader_type spatial;
// Inverted-hull ink outline for toon mascots (next_pass on toon_mascot). OPAQUE: no ALPHA write,
// stays in the opaque depth-sorted queue (an ALPHA=1.0 write here previously forced both passes into
// the transparent pipeline and caused see-through / sorting artefacts).
// Expands in view space proportional to view depth so the line keeps a near-constant pixel weight
// at the 3rd-person chase camera distances. Ink colour softly picks up the local albedo so the
// contour reads as coloured line-art instead of flat black.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.16, 1.0);
uniform float outline_ratio : hint_range(0.0, 0.02) = 0.0040;
uniform float outline_min : hint_range(0.0, 0.05) = 0.0018;
uniform float outline_max : hint_range(0.0, 0.2) = 0.026;
uniform float ink_tint : hint_range(0.0, 1.0) = 0.32;
uniform float ink_tint_dark : hint_range(0.0, 1.0) = 0.30;
// 1.0: expand along the per-vertex SMOOTH normal stored in COLOR_0 (written by the Blender rig stage,
// encoded *0.5+0.5) so UV-seam vertex splits do not crack the contour; 0.0: use the raw geometry normal.
uniform float smooth_normal_mix : hint_range(0.0, 1.0) = 1.0;
// skin mask (same file as the main pass): anime-style finer outline on face / hands (face_outline_scale).
uniform sampler2D skin_mask_tex : filter_linear_mipmap, repeat_disable;
uniform float skin_mix : hint_range(0.0, 1.0) = 0.0;
uniform float face_outline_scale : hint_range(0.2, 1.0) = 0.55;

void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n_geo = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 sn_obj = normalize(COLOR.rgb * 2.0 - 1.0);
	vec3 n_smooth = normalize((MODELVIEW_MATRIX * vec4(sn_obj, 0.0)).xyz);
	vec3 n = normalize(mix(n_geo, n_smooth, smooth_normal_mix));
	float w = clamp(-vp.z * outline_ratio, outline_min, outline_max);
	float skin = clamp(textureLod(skin_mask_tex, UV, 0.0).r * skin_mix, 0.0, 1.0);
	w *= mix(1.0, face_outline_scale, skin);
	vp.xyz += n * w;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	// dark local albedo tinted towards the ink colour (alpha-safe, stays OPAQUE)
	ALBEDO = mix(outline_color.rgb, tex * ink_tint_dark, ink_tint);
}
