shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The ground's one exterior shader (the owner allowed it on 2026-11-20; docs/design/visual-style.md
// §3.9, wadis land spec §8.2). Its only job is easing: a chunk whose finer ground replaces a coarser
// one (or the other way round) draws its vertices at CUSTOM0 away from where they belong, CUSTOM0 being
// `coarse - positions` (the parent's drawn shape), and `ease` brings them home over WorldSurface.EASE_TIME.
// At ease 1 it draws exactly what BodyLook.material(false) does, flat vertex colours, roughness 1, the
// given normals, fog and shadows as the engine does them (test/probes/ground_shader_match.gd checks it).
// It never paints anything: no colour, light or pattern of its own.

instance uniform float ease : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	VERTEX += CUSTOM0.xyz * (1.0 - ease);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
