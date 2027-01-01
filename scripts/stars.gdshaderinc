// The kinds of star, up close and far off: see scripts/galaxy/star_kinds.gd for which
// numbers each is drawn with.
uniform sampler2D dice : filter_linear, repeat_enable;
uniform int star_kind = 0;
uniform float star_size = 0.15;        // half the angle the star fills
uniform vec3 star_hot : source_color = vec3(1.0);
uniform vec3 star_cool : source_color = vec3(0.5);
uniform vec3 star_halo : source_color = vec3(1.0);
uniform float star_cells = 30.0;       // how many convection cells across
uniform float star_rough = 0.5;
uniform float star_spots = 0.0;
uniform float star_glow = 1.0;
uniform float star_loops = 0.0;        // flames at the edge
uniform vec3 mate_dir = vec3(0.0, 0.0, 1.0);   // the second sun of a wide pair
uniform float mate_size = 0.0;         // 0 with none
uniform vec3 mate_hot : source_color = vec3(1.0);
uniform vec3 mate_cool : source_color = vec3(0.5);
uniform vec3 mate_halo : source_color = vec3(1.0);
uniform float pulse_turn = 0.0;        // how far round a pulsar has spun
uniform float pulse_lean = 1.3;        // how far its beams lie off the spin

const float SPIN_TILT = 0.55;          // the spin axis on the sky, off upright

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
// Value noise from one look at a picture of dice: cheap enough to fill the screen.
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = i.xy + vec2(37.0, 17.0) * i.z + f.xy;
	vec2 both = textureLod(dice, (uv + 0.5) / 256.0, 0.0).xy;
	return mix(both.x, both.y, f.z);
}
float fbm(vec3 p) {
	return vn(p) * 0.5 + vn(p * 2.03) * 0.25 + vn(p * 4.01) * 0.15 + vn(p * 8.05) * 0.1;
}
// Cells of rising gas: bright in the middle, dark down the lanes between.
float worley(vec3 p) {
	vec3 w = pow(abs(normalize(p)), vec3(4.0));
	w /= w.x + w.y + w.z;
	return textureLod(cracks, p.yz / 10.0, 0.0).r * w.x + textureLod(cracks, p.zx / 10.0 + 0.37, 0.0).r * w.y
		+ textureLod(cracks, p.xy / 10.0 + 0.71, 0.0).r * w.z;
}

vec2 spin(vec2 v, float a) { return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y); }

vec3 bands(vec3 c) { return floor(c * 24.0 + 0.5) / 24.0; }

// Storms at the edge: loops of fire that rise off the face, twist, and fall back, each
// one coming up somewhere new. Some fling a knot of gas clear.
float storms(vec2 q) {
	float r = length(q);
	if (r < 0.97 || r > 2.2) return 0.0;
	float out_ = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float period = 7.0 + 7.0 * h3(vec3(fi, 1.0, 7.0));
		float t = TIME / period + h3(vec3(fi, 2.0, 9.0));
		float age = fract(t);
		float turn = floor(t);
		float a0 = h3(vec3(fi, turn, 1.0)) * 6.283;
		vec2 up = vec2(cos(a0), sin(a0));
		vec2 rel = vec2(dot(q - up, vec2(-up.y, up.x)), dot(q - up, up));
		float grow = sin(age * 3.14159);
		float wide = 0.1 + 0.15 * h3(vec3(fi, turn, 2.0));
		float high = (0.15 + 0.5 * h3(vec3(fi, turn, 3.0))) * pow(grow, 0.7) + 0.005;
		float rise = clamp(rel.y / high, 0.0, 1.0);
		float rag = (fbm(vec3(q * 13.0 - up * TIME * 0.6, fi)) - 0.5) * 0.08;
		float lit = smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.72, age);
		// Two strands wound round each other, winding tighter as they climb.
		for (int k = 0; k < 2; k++) {
			float side = float(k) * 2.0 - 1.0;
			float u = rel.x - side * wide * 0.7 * sin(rise * 4.0 + age * 9.0) * age;
			float d = abs(length(vec2(u, rel.y * wide / high)) - wide) + rag;
			// Falling back, it breaks into rain.
			float whole = step(smoothstep(0.65, 1.0, age) * 0.75, fbm(vec3(q * 9.0 + up * TIME * 0.9, 4.0 + side)));
			out_ = max(out_, smoothstep(0.055, 0.005, d) * whole * lit);
		}
		if (h3(vec3(fi, turn, 4.0)) > 0.6 && age > 0.4) {
			float fly = (age - 0.4) / 0.6;
			vec2 knot = rel - vec2(wide * 0.6 * sin(fly * 5.0), high + fly * 0.5);
			float blob = length(knot * vec2(1.0, 0.7)) + rag * 1.5;
			out_ = max(out_, smoothstep(0.11, 0.02, blob) * (1.0 - fly));
		}
	}
	return out_ * step(0.985, r);
}

// One ball of gas. q is in star radii from its middle. Returns colour and cover.
vec4 ball(vec2 q, vec3 hi, vec3 lo, float n_cells, float contrast, float spotty, float limb, float swell, float soft) {
	float lump = 1.0 + swell * (fbm(vec3(normalize(q + 1e-5) * 2.6, 3.0)) - 0.5);
	float r = length(q) / lump;
	if (r > 1.0) return vec4(0.0);
	vec3 n = vec3(q / lump, sqrt(max(1.0 - r * r, 0.0)));
	// The star turns, and its gas boils as it goes.
	vec3 turned_n = n;
	turned_n.xz = spin(n.xz, TIME * 0.025);
	vec3 boil = vec3(0.0, TIME * 0.11, TIME * 0.07);
	vec3 p = turned_n + (vec3(fbm(turned_n * 5.0 + boil), fbm(turned_n * 5.0 + 7.0 - boil), fbm(turned_n * 5.0 + 13.0 + boil.zxy)) - 0.5) * 0.5;
	float cell = smoothstep(0.0, 0.55, worley(p * n_cells * 0.5));
	float fine = fbm(p * n_cells * 1.6);
	float big = fbm(p * 3.0 + 4.0);
	float v = 0.55 + contrast * ((cell - 0.55) * 0.75 + (fine - 0.5) * 0.9 + (big - 0.5) * 0.8);
	vec3 c = mix(lo, hi, clamp(v, 0.0, 1.0));
	c += hi * smoothstep(0.85, 1.25, v) * 0.35;
	// Starspots: dark hearts in a paler ring, keeping to two belts.
	float sp = fbm(turned_n * 4.2 + 21.0 + (fbm(turned_n * 9.0 + boil * 0.5) - 0.5) * 0.5) - abs(abs(n.y) - 0.35) * 0.12;
	float thr = 0.74 - spotty * 0.14;
	if (spotty > 0.0) {
		c = mix(c, lo * 0.55, smoothstep(thr - 0.02, thr + 0.01, sp));
		c = mix(c, lo * 0.15, smoothstep(thr + 0.035, thr + 0.05, sp));
	}
	// Flare-ups over the stormy ground, swelling and dying.
	if (spotty > 0.0) {
		float burst = fbm(turned_n * 3.4 + vec3(TIME * 0.16, 5.0, -TIME * 0.09));
		c += hi * smoothstep(0.66, 0.8, burst) * 0.8;
	}
	float mu = n.z;
	c *= 1.0 - limb * (1.0 - mu);
	c = mix(c, c * lo * 1.5, (1.0 - mu) * limb);
	float cover = 1.0 - smoothstep(1.0 - soft - fine * soft, 1.0, r);
	return vec4(c, cover);
}

// Light spilling round a star.
vec3 glare(vec2 q, vec3 tint, float power) {
	float r = max(length(q), 1.0);
	float out_by = r - 1.0;
	return tint * power * (0.75 * exp(-out_by * 7.0) + 0.3 * exp(-out_by * 1.6) + 0.07 / (r * r));
}

// Thin rays, as a camera makes of a fierce point.
float spikes(vec2 q, float len) {
	float a = exp(-abs(q.y) * 30.0) * exp(-abs(q.x) / len);
	float b = exp(-abs(q.x) * 30.0) * exp(-abs(q.y) / len);
	return a + b;
}


vec3 star_view(vec3 ray, vec3 back) {
	float ahead = dot(ray, sun_dir);
	vec3 col = back;
	// The light it throws right across the sky.
	col += star_halo * (0.22 * pow(max(ahead, 0.0), 40.0) + 0.05 * pow(max(ahead, 0.0), 6.0)) * min(star_glow, 1.0);
	// Its glare thins away to nothing, with no edge anywhere to be seen.
	float from = max(0.35, star_size * 2.2);
	float out_to = from + 1.4;
	float angle = acos(clamp(ahead, -1.0, 1.0));
	if (angle >= out_to) return col;
	vec3 sky_only = col;
	vec3 sx = normalize(cross(sun_dir, vec3(0.0, 1.0, 0.001)));
	vec3 sy = cross(sx, sun_dir);
	vec2 flat_at = vec2(dot(ray, sx), dot(ray, sy));
	float off = atan(length(flat_at), ahead);
	vec2 at = flat_at / max(length(flat_at), 0.000001) * off;
	at = (floor(at / 0.0042) + 0.5) * 0.0042;   // square pixels, like the planets
	// Too far to show a face, it is still a point of light.
	float wide = max(star_size, 0.004);
	if (star_size < 0.05) col += star_halo * 0.55 * exp(-length(at) / 0.012) * min(star_glow, 1.0);
	vec2 q = at / wide;
	float r = length(q);
	float ang = atan(q.y, q.x);

	if (star_kind == 0) {          // an ordinary star, and most giants
		col += glare(q, star_halo, star_glow);
		float fringe = fbm(vec3(cos(ang) * 9.0 + TIME * 0.12, sin(ang) * 9.0, r * 5.0 - TIME * 0.6));
		col += star_halo * step(1.0, r) * exp(-(r - 1.0) * 14.0) * smoothstep(0.35, 0.75, fringe) * min(star_glow, 1.0);
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, star_spots, 0.55, 0.0, 0.015);
		col = mix(col, bands(s.rgb), s.a);
		if (star_loops > 0.0) {
			// Deep red-gold fire with a white-hot thread, so it shows against the glare.
			float fire = storms(q);
			vec3 flame = mix(star_cool * vec3(1.0, 0.55, 0.35), star_hot * 1.2, smoothstep(0.7, 1.0, fire));
			col = mix(col, flame, clamp(fire * 1.5, 0.0, 1.0) * min(star_loops * 1.3, 1.0));
		}
	} else if (star_kind == 1) {   // red giant: swollen, soft edged, breathing off its skin
		col += glare(q, star_halo, star_glow * 0.7);
		float air = fbm(vec3(q * 2.4, 2.0));
		col += star_halo * step(0.96, r) * exp(-(r - 1.0) * 4.5) * (0.2 + 0.7 * air) * 0.7;
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, 0.0, 0.75, 0.05, 0.09);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 2) {   // red supergiant: lumpy, a few enormous star_cells, its own dust
		col += glare(q, star_halo, star_glow * 0.6);
		float dust = fbm(vec3(q * 1.7, 9.0));
		float plume = smoothstep(0.46, 0.72, fbm(vec3(spin(q, r * 0.7) * 1.3, 4.0)));
		col = mix(col, star_cool * 0.55, plume * smoothstep(2.6, 1.1, r) * 0.75);
		col += star_halo * step(0.9, r) * exp(-(r - 1.0) * 3.0) * smoothstep(0.35, 0.8, dust) * 0.8;
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, 0.0, 0.7, 0.28, 0.13);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 3) {   // blue supergiant: vast, smooth, pouring out a wind
		col += glare(q, star_halo, star_glow);
		float wind = fbm(vec3(cos(ang) * 4.0, sin(ang) * 4.0, r * 1.8 - TIME * 0.5));
		col += star_halo * step(1.0, r) * smoothstep(0.42, 0.8, wind) * exp(-(r - 1.0) * 1.6) * 0.8;
		col += star_halo * spikes(q, 1.3) * 0.45;
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, 0.0, 0.45, 0.02, 0.04);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 4) {   // white dwarf: an Earth-sized ember, blinding
		col += glare(q, star_halo, 1.3);
		col += star_halo * spikes(q, 9.0) * 0.7;
		// The thin shell it threw off long ago.
		float wisp = fbm(vec3(q * 0.33, 5.0));
		float rr = length(q * vec2(1.0, 1.25));
		col += mix(vec3(0.1, 0.55, 0.5), vec3(0.6, 0.12, 0.25), smoothstep(9.5, 12.5, rr)) * exp(-pow((rr - 10.0 - wisp * 4.0 + 2.0) / 1.5, 2.0)) * smoothstep(0.25, 0.75, wisp) * 0.65;
		if (r < 1.0) col = mix(vec3(1.0), star_hot, smoothstep(0.55, 1.0, r));
	} else if (star_kind == 5) {   // pulsar: a city-sized core with two sweeping beams
		// The beams lean off the spin, so they swing round like a lighthouse's: long
		// when side on, short and wide when one comes round at you.
		vec2 up = vec2(sin(SPIN_TILT), cos(SPIN_TILT));
		vec3 axis = vec3(up * cos(pulse_lean) + vec2(up.y, -up.x) * sin(pulse_lean) * sin(pulse_turn), sin(pulse_lean) * cos(pulse_turn));
		float shown = max(length(axis.xy), 0.2);
		vec2 way = axis.xy / max(length(axis.xy), 0.001);
		for (int i = 0; i < 2; i++) {
			float end = float(i) * 2.0 - 1.0;
			float near = axis.z * end;          // above 0 for the beam coming this way
			float along = dot(q, way * end);
			if (along <= 0.0) continue;
			float aside = dot(q, vec2(-way.y, way.x));
			float wide = 0.6 + along * (0.09 + 0.1 * max(near, 0.0));
			float reach = shown * (1.0 + 0.4 * max(near, 0.0));
			float beam = exp(-pow(aside / wide, 2.0)) * exp(-along / (38.0 * reach));
			float core = exp(-pow(aside / (wide * 0.3), 2.0)) * exp(-along / (30.0 * reach));
			float lit = 0.8 + 0.35 * near;
			col += (star_halo * beam * (0.45 + 0.55 * fbm(vec3(aside * 0.7, along * 0.25 - TIME * 3.0, 1.0))) + vec3(0.8, 0.9, 1.0) * core * 0.8) * lit;
		}
		// Coming right at you, it swamps the star.
		col += star_halo * smoothstep(0.86, 0.97, abs(axis.z)) * (0.7 * exp(-r / 9.0) + 0.25 * exp(-r / 40.0));
		// Magnetic field lines, star_loops from pole to pole, wobbling with the spin.
		vec2 m = spin(q, -SPIN_TILT + 0.18 * sin(pulse_turn));
		float th = atan(abs(m.x), m.y);
		float L = length(m) / max(pow(sin(th), 2.0), 0.02);
		for (int i = 1; i <= 3; i++) {
			float d = abs(L - 4.0 * float(i)) / float(i);
			col += star_halo * smoothstep(0.35, 0.0, d) * (0.3 - 0.06 * float(i));
		}
		float cloud = fbm(vec3(spin(q, r * 0.03) * 0.16, 12.0));
		col += mix(vec3(0.5, 0.16, 0.45), vec3(0.1, 0.3, 0.6), fbm(vec3(q * 0.08, 2.0))) * smoothstep(0.45, 0.8, cloud) * exp(-r / 22.0) * 0.8;
		col += glare(q, star_halo, 1.2);
		if (r < 1.0) col = vec3(1.0);
	} else if (star_kind == 6) {   // brown dwarf: never caught light; banded weather
		col += star_halo * step(1.0, r) * exp(-(r - 1.0) * 16.0) * 0.45;
		if (r < 1.0) {
			vec3 n = vec3(q, sqrt(1.0 - r * r));
			n.xy = spin(n.xy, -0.25);
			float warp = fbm(n * 4.0) - 0.5;
			float lat = n.y + warp * 0.16 + (fbm(n * 12.0) - 0.5) * 0.05;
			float band = vn(vec3(lat * 9.0, 0.5, 0.5)) * 0.65 + vn(vec3(lat * 23.0, 2.5, 0.5)) * 0.35;
			vec3 c = mix(star_cool, star_hot, smoothstep(0.25, 0.75, band));
			float storm = length((n.xy - vec2(0.3, -0.28)) * vec2(1.0, 2.0));
			c = mix(c, star_hot * 1.35, smoothstep(0.17, 0.11, storm));
			c = mix(c, star_cool * 0.7, smoothstep(0.08, 0.05, storm));
			c += vec3(1.0, 0.3, 0.1) * smoothstep(0.62, 0.8, fbm(n * 6.0 + 2.0)) * 0.18;   // heat through gaps
			c *= 0.25 + 0.75 * pow(n.z, 0.6);
			// Aurora round the pole.
			float oval = abs(length(vec2(n.x, (n.y - 0.86) * 2.6)) - 0.3);
			c += vec3(0.2, 1.0, 0.7) * smoothstep(0.07, 0.0, oval) * (0.4 + 0.8 * fbm(n * 22.0));
			col = bands(c);
		}
	} else if (star_kind == 7) {   // Wolf-Rayet: a bare star_hot core inside what it has blown off
		float a = fbm(vec3(spin(q, r * 0.18) * 0.9, 31.0));
		float lumps = smoothstep(0.5, 0.78, fbm(vec3(q * 2.1, 8.0)));
		float shell = exp(-pow((r - 4.6 - a * 2.6 + 1.3) / 0.9, 2.0));
		col += mix(vec3(0.55, 0.15, 0.55), vec3(0.15, 0.6, 0.75), a) * shell * (0.25 + lumps) * 0.9;
		float jet = smoothstep(0.45, 0.8, fbm(vec3(cos(ang) * 7.0, sin(ang) * 7.0, r * 0.8 - TIME)));
		col += star_halo * jet * exp(-(r - 1.0) * 0.6) * 0.55 * step(1.0, r);
		col += glare(q, star_halo, 1.2);
		col += star_halo * spikes(q, 2.5) * 0.5;
		vec4 s = ball(q, star_hot, star_cool, 6.0, 0.4, 0.0, 0.3, 0.1, 0.15);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 8) {   // carbon star: deep ruby, wrapped in its own soot
		col += glare(q, star_halo, star_glow);
		col += star_halo * step(0.95, r) * exp(-(r - 1.0) * 3.0) * fbm(vec3(q * 2.0, 3.0)) * 0.8;
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, 0.0, 0.7, 0.1, 0.12);
		col = mix(col, bands(s.rgb), s.a);
		float soot = smoothstep(0.5, 0.68, fbm(vec3(spin(q, r * 0.9) * 1.8, 17.0)));
		col = mix(col, vec3(0.05, 0.015, 0.02), soot * smoothstep(2.4, 1.2, r) * 0.85);
	} else if (star_kind == 9) {   // young star: still gathering out of its disc, jets at the poles
		vec2 d = spin(q, 0.28);
		vec2 flat_d = vec2(d.x, d.y / 0.2);
		float dr = length(flat_d);
		float ring = vn(vec3(dr * 3.1, 1.0, 1.0)) * 0.6 + vn(vec3(dr * 9.0, 4.0, 1.0)) * 0.4;
		float inring = smoothstep(1.25, 1.55, dr) * smoothstep(5.2, 3.0, dr);
		vec3 dust = mix(vec3(0.95, 0.55, 0.25), vec3(0.2, 0.09, 0.07), smoothstep(1.4, 4.2, dr)) * (0.45 + 0.9 * ring);
		float jx = abs(d.x) / (0.07 + abs(d.y) * 0.03);
		col += vec3(0.5, 0.75, 1.0) * exp(-jx * jx) * exp(-abs(d.y) / 3.2) * step(0.8, abs(d.y)) * (0.4 + fbm(vec3(d.x * 3.0, abs(d.y) * 2.0 - TIME, 1.0)));
		col += glare(q, star_halo, star_glow);
		if (d.y > 0.0) col = mix(col, bands(dust), inring * 0.93);
		vec4 s = ball(q, star_hot, star_cool, star_cells, star_rough, 0.8, 0.55, 0.0, 0.04);
		col = mix(col, bands(s.rgb), s.a);
		if (d.y <= 0.0) col = mix(col, bands(dust * 0.75), inring * 0.95);
	} else if (star_kind == 10) {  // close double: a swollen star feeding its small star_hot partner
		vec2 a = q - vec2(-0.75, -0.25);
		vec2 b = (q - vec2(1.25, 0.42)) / 0.42;
		col += glare(a, vec3(1.0, 0.45, 0.15), 0.7) + glare(b, vec3(0.45, 0.6, 1.0), 1.0);
		vec2 pull = normalize(vec2(2.0, 0.67));
		float along = dot(a, pull);
		a -= pull * max(along, 0.0) * 0.2;       // drawn out into a teardrop
		vec4 s = ball(a, star_hot, star_cool, star_cells, star_rough, 0.3, 0.6, 0.0, 0.03);
		col = mix(col, bands(s.rgb), s.a);
		// The stream, and the ring it winds into.
		vec2 from = vec2(0.35, 0.12);
		vec2 to = vec2(1.2, 0.0);
		float k = clamp((q.x - from.x) / (to.x - from.x), 0.0, 1.0);
		float path = mix(from.y, to.y, k) + sin(k * 3.14) * 0.12;
		float w = mix(0.13, 0.04, k);
		float stream = exp(-pow((q.y - path) / w, 2.0)) * smoothstep(from.x - 0.05, from.x + 0.3, q.x) * smoothstep(to.x + 0.05, to.x - 0.1, q.x);
		col = mix(col, vec3(1.0, 0.7, 0.35) * (0.6 + fbm(vec3(q.x * 9.0 - TIME * 3.0, q.y * 20.0, 1.0))), clamp(stream, 0.0, 1.0));
		vec2 e = spin(q - vec2(1.25, 0.42), 0.2);
		float er = length(vec2(e.x, e.y / 0.3));
		float disc_on = smoothstep(0.45, 0.6, er) * smoothstep(1.05, 0.8, er);
		vec3 dc = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.5, 0.2), smoothstep(0.5, 1.0, er)) * (0.5 + vn(vec3(er * 14.0, atan(e.y / 0.3, e.x) * 2.0, 1.0)));
		if (e.y > 0.0) col = mix(col, bands(dc), disc_on);
		vec4 s2 = ball(b, vec3(0.92, 0.96, 1.0), vec3(0.45, 0.6, 1.0), 40.0, 0.2, 0.0, 0.4, 0.0, 0.04);
		col = mix(col, bands(s2.rgb), s2.a);
		if (e.y <= 0.0) col = mix(col, bands(dc), disc_on);
	} else if (star_kind == 11) {  // wide double: two suns, far apart
		vec2 a = q - vec2(-0.35, -0.2);
		vec2 b = (q - vec2(1.35, 1.35)) / 0.28;
		col += glare(a, star_halo, star_glow) + glare(b, vec3(1.0, 0.4, 0.2), 0.8);
		vec4 s = ball(a, star_hot, star_cool, star_cells, star_rough, star_spots, 0.55, 0.0, 0.015);
		col = mix(col, bands(s.rgb), s.a);
		vec4 s2 = ball(b, vec3(1.0, 0.56, 0.3), vec3(0.6, 0.13, 0.05), 14.0, 0.8, 0.5, 0.55, 0.0, 0.03);
		col = mix(col, bands(s2.rgb), s2.a);
	}
	return mix(sky_only, col, 1.0 - smoothstep(from, out_to, angle));
}

vec3 mate_view(vec3 ray, vec3 back) {
	float ahead = dot(ray, mate_dir);
	float from = max(0.25, mate_size * 2.2);
	float angle = acos(clamp(ahead, -1.0, 1.0));
	if (angle >= from + 1.2) return back;
	vec3 sx = normalize(cross(mate_dir, vec3(0.0, 1.0, 0.001)));
	vec3 sy = cross(sx, mate_dir);
	vec2 flat_at = vec2(dot(ray, sx), dot(ray, sy));
	float off = atan(length(flat_at), ahead);
	vec2 at = flat_at / max(length(flat_at), 0.000001) * off;
	at = (floor(at / 0.0042) + 0.5) * 0.0042;
	vec3 col = back + mate_halo * 0.5 * exp(-length(at) / 0.01);
	vec2 q = at / max(mate_size, 0.0035);
	col += glare(q, mate_halo, 0.6);
	vec4 s = ball(q, mate_hot, mate_cool, 22.0, 0.65, 0.3, 0.55, 0.0, 0.03);
	col = mix(col, bands(s.rgb), s.a);
	return mix(back, col, 1.0 - smoothstep(from, from + 1.2, angle));
}
