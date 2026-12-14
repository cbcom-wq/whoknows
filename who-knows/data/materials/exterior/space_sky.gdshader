// The outside's sky (space sky spec §5.2; the style guide's §3.10). Two parts:
// the air, drawn as the engine's ProceduralSkyMaterial draws it (the same
// colours AirMood writes, the same curves, the same sun), and the sky beyond,
// the painted nebula (data/sky/space_sky.exr), fixed to the universe however
// the sky is turned in air, added as nebula_energy * nebula_show. Nothing else.
shader_type sky;

// The air's colours have no defaults: SpaceSky.material() sets them from SpacePalette.
uniform vec3 sky_top_color : source_color;
uniform vec3 sky_horizon_color : source_color;
uniform vec3 ground_horizon_color : source_color;
uniform vec3 ground_bottom_color : source_color;
uniform float sky_curve = 0.15;
uniform float ground_curve = 0.15;
// The star's glow round its disc, in degrees (AirMood's halo_deg).
uniform float sun_angle_max = 1.0;
uniform float sun_curve = 0.15;

// Linear HDR (the .exr is BC6H): no source_color, so an 8-bit import never double-converts.
uniform sampler2D nebula : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform float nebula_energy = 0.15;
uniform float nebula_show = 1.0;
// The sky's turn (AirMood.sky_basis of the local up), so the picture is read
// along the universe's own direction and never turns with the sky.
uniform mat3 universe_turn = mat3(1.0);

// The one mapping (the paint tool's inverse): direction -> picture uv.
vec2 dir_to_uv(vec3 d) {
	// Exactly on a pole atan(0, 0) is undefined: take the seam's side.
	float turn = (abs(d.x) + abs(d.z) < 1e-6) ? 0.0 : atan(d.x, -d.z);
	return vec2(0.5 + turn / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
}

vec3 beyond(vec3 d) {
	vec2 uv = dir_to_uv(d);
	// The wrap's jump would pick the smallest mip in a line down the sky: take
	// the gradient of a copy wrapped the other way where that one is smaller.
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float u2 = fract(uv.x + 0.5);
	float dx2 = dFdx(u2);
	float dy2 = dFdy(u2);
	if (abs(dx2) < abs(dx.x)) {
		dx.x = dx2;
	}
	if (abs(dy2) < abs(dy.x)) {
		dy.x = dy2;
	}
	return textureGrad(nebula, uv, dx, dy).rgb;
}

void sky() {
	float v_angle = acos(clamp(EYEDIR.y, -1.0, 1.0));
	float c = 1.0 - v_angle / (PI * 0.5);
	vec3 top = mix(sky_horizon_color, sky_top_color, clamp(1.0 - pow(1.0 - c, 1.0 / sky_curve), 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		float sun_angle = acos(clamp(dot(LIGHT0_DIRECTION, EYEDIR), -1.0, 1.0));
		float glow = radians(sun_angle_max);
		if (sun_angle < LIGHT0_SIZE) {
			top = LIGHT0_COLOR * LIGHT0_ENERGY;
		} else if (sun_angle < glow) {
			float c2 = (sun_angle - LIGHT0_SIZE) / (glow - LIGHT0_SIZE);
			top = mix(LIGHT0_COLOR * LIGHT0_ENERGY, top, clamp(1.0 - pow(1.0 - c2, 1.0 / sun_curve), 0.0, 1.0));
		}
	}
	float g = (v_angle - PI * 0.5) / (PI * 0.5);
	vec3 ground = mix(ground_horizon_color, ground_bottom_color, clamp(1.0 - pow(1.0 - g, 1.0 / ground_curve), 0.0, 1.0));
	vec3 col = mix(ground, top, step(0.0, EYEDIR.y));
	if (nebula_show > 0.0) {
		col += beyond(universe_turn * EYEDIR) * nebula_energy * nebula_show;
	}
	COLOR = col;
}
