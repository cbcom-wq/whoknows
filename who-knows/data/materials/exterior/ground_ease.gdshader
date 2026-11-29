shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The ground's one exterior shader (the owner allowed it on 2026-11-20; docs/design/visual-style.md
// §3.9, wadis land spec §8.2, §8.6). Its only job is easing: a chunk whose finer ground replaces a coarser
// one draws its vertices at CUSTOM0 away from where they belong, CUSTOM0 being `coarse - positions` (the
// parent's drawn shape), lit by CUSTOM1 (the parent's normal there), and brings them home by how near the
// eye is: in the parent's shape at or past `band_far` metres, in its own at or inside `band_near`
// (WorldSurface.morph_band, whose near end is past the whole chunk whenever it can split, so its children
// start from what it drew). `eye` is the camera the outside is seen through, set on the material, never
// this pass's own camera, so the shadow pass eases the same way. `ease` is the timer's backstop
// (WorldSurface.EASE_TIME): the lesser of the two is drawn (WorldSurface.drawn_ease is its twin).
// At ease 1 it draws exactly what BodyLook.material(false) does, flat vertex colours, roughness 1, the
// given normals, fog and shadows as the engine does them (test/probes/ground_shader_match.gd checks it).
// It never paints anything: no colour, light or pattern of its own.

instance uniform float ease : hint_range(0.0, 1.0) = 1.0;
instance uniform float band_near = 1e20;
instance uniform float band_far = 2e20;
uniform vec3 eye;

void vertex() {
	float d = distance(eye, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float t = clamp((band_far - d) / max(band_far - band_near, 0.001), 0.0, 1.0);
	float e = min(ease, t * t * (3.0 - 2.0 * t));
	if (e < 1.0) {
		VERTEX += CUSTOM0.xyz * (1.0 - e);
		NORMAL = normalize(mix(CUSTOM1.xyz, NORMAL, e));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
