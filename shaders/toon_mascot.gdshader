shader_type spatial;
// Toon mascot shading (v2): unshaded, two-band cel ramp + deep-shadow band + light-side blob highlight
// + fresnel rim. OPAQUE: no ALPHA write (writing ALPHA in a spatial shader silently moves the material
// into the transparent pipeline, which caused sorting artefacts — 2026-12-27 fix), no blend.
// cull_disabled so back faces never punch holes in the silhouette (normals are flipped for back faces).
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// key light direction in world space, pointing FROM surface TO light (matches main.gd sun rotation -52,-32)
uniform vec3 sun_dir = vec3(-0.33, 0.79, 0.52);
uniform vec4 shade_color : source_color = vec4(0.60, 0.64, 0.88, 1.0);
uniform float shadow_lo : hint_range(0.0, 1.0) = 0.28;
uniform float shadow_hi : hint_range(0.0, 1.0) = 0.52;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.78;
uniform float tex_gain : hint_range(0.5, 1.6) = 1.06;
uniform float deep_band : hint_range(0.0, 0.4) = 0.14;
uniform float deep_strength : hint_range(0.0, 1.0) = 0.20;
uniform float rim_power : hint_range(0.5, 8.0) = 2.6;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.32;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float blob_strength : hint_range(0.0, 1.0) = 0.22;
uniform float blob_threshold : hint_range(0.5, 1.0) = 0.90;
uniform vec4 blob_color : source_color = vec4(1.0, 0.97, 0.92, 1.0);
// vertex AO lives in COLOR.a (written by the Blender rig stage: rgb = smooth outline normal, a = AO)
uniform float ao_strength : hint_range(0.0, 1.0) = 0.55;
uniform float ao_floor : hint_range(0.0, 1.0) = 0.55;
// skin mask (soft grayscale PNG, loaded from models/<id>_skin_mask.png by characters.gd; skin_mix stays 0
// when a character has no mask): anime-style face treatment — shadow band drops much lower + warm
// skin-tone shadow, blob highlight suppressed, rim halved.
uniform sampler2D skin_mask_tex : filter_linear_mipmap, repeat_disable;
uniform float skin_mix : hint_range(0.0, 1.0) = 0.0;
uniform float skin_shadow_drop : hint_range(0.0, 0.4) = 0.15;
uniform vec4 skin_shade : source_color = vec4(0.97, 0.80, 0.78, 1.0);

varying vec3 n_world;
varying vec3 n_view;

void vertex() {
	n_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// view-space normal for the fresnel rim (MODELVIEW_MATRIX is always available in vertex())
	n_view = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 nw = normalize(n_world);
	vec3 nv = normalize(n_view);
	if (!FRONT_FACING) {
		// back faces (cull_disabled): flip normals so lighting / rim stay continuous
		nw = -nw;
		nv = -nv;
	}
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 base = tex * tint.rgb * tex_gain;
	// crease / under-chin / fold occlusion from the baked vertex AO channel (only deep occlusion kicks in;
	// ao >= 0.80 is untouched, so open surfaces keep the flat cel look)
	float ao = clamp(COLOR.a, 0.0, 1.0);
	float ao_k = smoothstep(0.20, 0.80, ao);
	base *= mix(1.0, mix(ao_floor, 1.0, ao_k), ao_strength);
	vec3 L = normalize(sun_dir);
	float ndl = dot(nw, L);
	// bands: deep shadow | shadow | mid transition | lit
	float deep = smoothstep(shadow_lo - deep_band - 0.04, shadow_lo - deep_band + 0.04, ndl);
	float lit = smoothstep(shadow_lo - 0.05, shadow_lo + 0.05, ndl);
	float hi = smoothstep(shadow_hi - 0.07, shadow_hi + 0.07, ndl);
	vec3 col_deep = base * shade_color.rgb * shadow_strength * (1.0 - deep_strength);
	vec3 col_shadow = base * shade_color.rgb * shadow_strength;
	vec3 col_mid = base * mix(vec3(1.0), shade_color.rgb, 0.28);
	vec3 col = mix(col_deep, col_shadow, deep);
	col = mix(col, col_mid, lit);
	col = mix(col, base, hi);
	// stylised blob highlight: only on already-bright texels inside the lit region
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	float blob = smoothstep(blob_threshold - 0.08, blob_threshold, lum) * hi;
	float skin = clamp(texture(skin_mask_tex, UV).r * skin_mix, 0.0, 1.0);
	blob *= (1.0 - skin);
	col += blob_color.rgb * tint.rgb * blob * blob_strength;
	// skin (face / hands / feet): shadow band starts much lower + warm tone, so the face stays clean flat cel
	float sk_lit = smoothstep(shadow_lo - skin_shadow_drop - 0.05, shadow_lo - skin_shadow_drop + 0.06, ndl);
	vec3 col_sk = mix(base * skin_shade.rgb, base, sk_lit);
	col = mix(col, col_sk, skin);
	// rim: view-space fresnel, strongest on the lit side so the silhouette pops from the night track
	float ndv = clamp(dot(nv, normalize(-VERTEX)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power) * rim_strength * (0.45 + 0.55 * lit) * mix(1.0, 0.55, skin);
	col += rim_color.rgb * tint.rgb * rim;
	ALBEDO = col;
}
