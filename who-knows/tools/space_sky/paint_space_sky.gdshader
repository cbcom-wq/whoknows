// Paints the sky beyond (space sky spec §5.1) into an equirectangular picture,
// once, for tools/space_sky/paint_space_sky.gd. Not a game shader: the game
// draws the saved picture with data/materials/exterior/space_sky.gdshader.
// The nebula is the concept's "Nebula clouds" (docs/concepts/space-sky/), its
// recipe given as uniforms, its colours from SpacePalette. Linear HDR out.
shader_type canvas_item;
render_mode unshaded;

uniform vec2 size = vec2(4096.0, 2048.0);
// The strip of the picture this pass paints: its top and its height, in uv.
// The tool paints in strips so no one draw runs long enough to stall the GPU.
uniform vec2 strip = vec2(0.0, 1.0);
uniform vec3 base_col;
uniform vec3 col_a;
uniform vec3 col_b;
uniform vec3 col_c;
uniform vec3 core_col;
uniform vec3 star_warm;
uniform vec3 star_white;
uniform vec3 star_cool;
uniform vec3 haze_white;
uniform vec3 core_dir = vec3(0.45, 0.12, -1.0);
uniform float core_str = 1.3;
uniform vec3 band_n = vec3(0.25, 1.0, 0.35);
uniform float band_str = 0.35;
uniform float band_w = 0.5;
uniform float cloud = 1.1;
uniform float cloud_scale = 1.5;
uniform float dust_amt = 0.55;
uniform float stars = 1.0;
uniform float gain = 1.0;
// Samples a pixel takes on a side (SS x SS), so stars stay round and none is lost.
const int SS = 3;

vec3 mod289_3(vec3 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 mod289_4(vec4 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 permute(vec4 x) { return mod289_4(((x * 34.0) + 10.0) * x); }
vec4 taylor_inv_sqrt(vec4 r) { return 1.79284291400159 - 0.85373472095314 * r; }

float snoise(vec3 v) {
	const vec2 C = vec2(1.0 / 6.0, 1.0 / 3.0);
	const vec4 D = vec4(0.0, 0.5, 1.0, 2.0);
	vec3 i = floor(v + dot(v, C.yyy));
	vec3 x0 = v - i + dot(i, C.xxx);
	vec3 g = step(x0.yzx, x0.xyz);
	vec3 l = 1.0 - g;
	vec3 i1 = min(g.xyz, l.zxy);
	vec3 i2 = max(g.xyz, l.zxy);
	vec3 x1 = x0 - i1 + C.xxx;
	vec3 x2 = x0 - i2 + C.yyy;
	vec3 x3 = x0 - D.yyy;
	i = mod289_3(i);
	vec4 p = permute(permute(permute(i.z + vec4(0.0, i1.z, i2.z, 1.0)) + i.y + vec4(0.0, i1.y, i2.y, 1.0))
		+ i.x + vec4(0.0, i1.x, i2.x, 1.0));
	float n_ = 0.142857142857;
	vec3 ns = n_ * D.wyz - D.xzx;
	vec4 j = p - 49.0 * floor(p * ns.z * ns.z);
	vec4 x_ = floor(j * ns.z);
	vec4 y_ = floor(j - 7.0 * x_);
	vec4 x = x_ * ns.x + ns.yyyy;
	vec4 y = y_ * ns.x + ns.yyyy;
	vec4 h = 1.0 - abs(x) - abs(y);
	vec4 b0 = vec4(x.xy, y.xy);
	vec4 b1 = vec4(x.zw, y.zw);
	vec4 s0 = floor(b0) * 2.0 + 1.0;
	vec4 s1 = floor(b1) * 2.0 + 1.0;
	vec4 sh = -step(h, vec4(0.0));
	vec4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
	vec4 a1 = b1.xzyw + s1.xzyw * sh.zzww;
	vec3 p0 = vec3(a0.xy, h.x);
	vec3 p1 = vec3(a0.zw, h.y);
	vec3 p2 = vec3(a1.xy, h.z);
	vec3 p3 = vec3(a1.zw, h.w);
	vec4 norm = taylor_inv_sqrt(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
	p0 *= norm.x;
	p1 *= norm.y;
	p2 *= norm.z;
	p3 *= norm.w;
	vec4 m = max(0.5 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
	m = m * m;
	return 105.0 * dot(m * m, vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		s += a * snoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 hash3(vec3 p) { return vec3(hash(p), hash(p + 19.19), hash(p + 47.47)); }

vec3 star_layer(vec3 d, float scale, float keep, float rad, float star_gain) {
	vec3 p = d * scale;
	vec3 c = floor(p);
	vec3 f = fract(p);
	if (hash(c) < keep) {
		return vec3(0.0);
	}
	vec3 off = f - (0.25 + 0.5 * hash3(c + 3.1));
	off -= d * dot(off, d);
	float b = exp(-dot(off, off) / (rad * rad)) * star_gain * (0.35 + 0.65 * hash(c + 7.7));
	float t = hash(c + 11.3);
	vec3 tint = t < 0.3 ? star_warm : (t < 0.7 ? star_white : star_cool);
	return tint * b;
}

// The one mapping (space sky spec, plan Task 1): picture uv -> direction.
vec3 uv_to_dir(vec2 uv) {
	float theta = (uv.x - 0.5) * TAU;
	float phi = uv.y * PI;
	return vec3(sin(phi) * sin(theta), cos(phi), -sin(phi) * cos(theta));
}

vec3 nebula(vec3 d) {
	float lat = dot(d, normalize(band_n));
	float band = exp(-(lat * lat) / (band_w * band_w));
	float n = fbm(d * cloud_scale + vec3(2.3, 1.1, 5.7));
	float n2 = fbm(d * cloud_scale * 2.1 + vec3(8.1, 3.3, 1.2));
	float big = fbm(d * 0.9 + vec3(4.0, 7.0, 1.0)) * 0.5 + 0.5;
	float dens = smoothstep(-0.2, 0.8, n + 0.4 * n2);
	dens *= cloud * smoothstep(0.45, 0.85, big) + band_str * band;
	float dust = smoothstep(0.0, 0.5, fbm(d * 5.5 + vec3(1.0, 2.0, 3.0))) * dust_amt * (0.35 + 0.65 * band);
	vec3 neb = mix(col_a, col_b, smoothstep(-0.45, 0.5, n2));
	neb = mix(neb, col_c, smoothstep(0.5, 1.0, dens) * smoothstep(0.0, 0.6, n));
	float cd = max(dot(d, normalize(core_dir)), 0.0);
	vec3 core = core_col * (pow(cd, 70.0) * 2.2 + pow(cd, 9.0) * 0.4) * core_str;
	float haze = band * band_str * (fbm(d * 16.0) * 0.5 + 0.5);
	vec3 col = base_col + neb * dens * (1.0 - dust * 0.85) * 1.25 + core * (1.0 - dust * 0.6)
		+ mix(col_b, haze_white, 0.5) * haze * 0.1 * (1.0 - dust);
	vec3 st = star_layer(d, 150.0, 0.9 - 0.25 * band * min(band_str, 1.0), 0.11, 1.1)
		+ star_layer(d, 70.0, 0.94, 0.075, 2.4)
		+ star_layer(d, 26.0, 0.975, 0.045, 7.0);
	return col * gain + st * stars * (1.0 - dust * 0.5);
}

void fragment() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < SS; i++) {
		for (int j = 0; j < SS; j++) {
			vec2 jitter = (vec2(float(i), float(j)) + 0.5) / float(SS) - 0.5;
			vec2 uv = vec2(UV.x, strip.x + UV.y * strip.y) + jitter / size;
			sum += nebula(uv_to_dir(uv));
		}
	}
	COLOR = vec4(sum / float(SS * SS), 1.0);
}
