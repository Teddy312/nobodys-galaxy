// What each kind of world looks like, for the sky shader in scripts/sky_3d.gd.
// The kinds are numbered in scripts/worlds.gd.

uniform sampler2D soil : filter_linear_mipmap, repeat_enable;
uniform sampler2D pits : filter_linear_mipmap, repeat_enable;
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
uniform sampler2D craters : filter_linear_mipmap, repeat_enable;
uniform float cloudless = 0.0;   // 1 on the ground, where clouds hang in the air instead

float paint(sampler2D tex, vec3 n, float scale) {
	vec3 w = n * n;
	return texture(tex, n.yz * scale).r * w.x + texture(tex, n.zx * scale + 0.37).r * w.y
		+ texture(tex, n.xy * scale + 0.71).r * w.z;
}

float land(vec3 n) {
	float h = paint(soil, n, 0.27) * 0.62 + paint(soil, n, 0.9) * 0.23 + paint(soil, n, 3.7) * 0.10
		+ paint(soil, n, 17.0) * 0.05;
	return clamp((h - 0.5) * 1.35 + 0.5, 0.0, 1.0);
}

// Thin lines where two cells meet: ice cracks, lava seams.
// Each face of the projection keeps its own lines: averaging the three would rub them out.
float seam(vec3 n, float scale, float width) {
	vec3 w = pow(abs(n), vec3(12.0));
	w /= w.x + w.y + w.z;
	vec3 v = vec3(texture(cracks, n.yz * scale).r, texture(cracks, n.zx * scale + 0.37).r,
		texture(cracks, n.xy * scale + 0.71).r);
	return dot(w, vec3(1.0) - smoothstep(vec3(0.0), vec3(width), v));
}

// How deep in a cell we are, 0 at its middle. One face at a time, so craters stay round.
float cell(vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(12.0));
	w /= w.x + w.y + w.z;
	return dot(w, vec3(texture(pits, n.yz * scale).r, texture(pits, n.zx * scale + 0.37).r,
		texture(pits, n.xy * scale + 0.71).r));
}

// The crater tile laid over the ground, one face at a time so the rings stay round.
vec3 pocked(vec3 color, vec3 n, float scale, float depth) {
	vec3 w = pow(abs(n), vec3(12.0));
	w /= w.x + w.y + w.z;
	float c = dot(w, vec3(texture(craters, n.yz * scale).r, texture(craters, n.zx * scale + 0.37).r,
		texture(craters, n.xy * scale + 0.71).r));
	return color * (1.0 + (c - 0.5) * 2.0 * depth);
}

float ring_density(float r) {
	if (r < 1.3 || r > 2.3) {
		return 0.0;
	}
	float d = 0.25 + 0.95 * smoothstep(0.3, 0.7, texture(soil, vec2(r * 1.9, 0.31)).r);
	d *= 0.65 + 0.7 * texture(soil, vec2(r * 9.0, 0.77)).r;
	d *= smoothstep(1.3, 1.45, r) * (1.0 - smoothstep(2.22, 2.3, r));
	d *= 1.0 - 0.9 * (smoothstep(1.90, 1.92, r) - smoothstep(1.97, 1.99, r));  // the gap
	return clamp(d, 0.0, 1.0);
}

struct Look { vec3 color; vec3 glow; vec3 air; float thick; };

Look ground(int kind, vec3 n, float light, sampler2D map) {
	Look o = Look(vec3(0.5), vec3(0.0), vec3(0.0), 0.0);
	float h = land(n);
	float fine = paint(soil, n, 130.0);
	vec3 wob = vec3(paint(soil, n, 1.1), paint(soil, n.yzx, 1.1), paint(soil, n.zxy, 1.1)) - 0.5;
	if (kind == 0) {            // barren rock
		o.color = mix(vec3(0.30, 0.22, 0.19), vec3(0.57, 0.46, 0.38), smoothstep(0.38, 0.64, paint(soil, n + wob * 0.3, 0.6)));
		o.color = mix(o.color, vec3(0.20, 0.15, 0.14), smoothstep(0.56, 0.62, paint(soil, n + wob * 0.3, 0.8)) * 0.6);
		o.color *= 1.0 - 0.5 * seam(n + wob * 0.15, 0.22, 0.07);
		o.color = pocked(o.color, n, 0.28, 0.55);
	} else if (kind == 1) {     // desert
		vec3 q = n + wob * 0.3;
		float dune = sin(q.y * 46.0 + paint(soil, q, 1.0) * 16.0) * 0.5 + 0.5;
		o.color = mix(vec3(0.72, 0.42, 0.20), vec3(0.93, 0.72, 0.42), smoothstep(0.40, 0.62, h));
		o.color = mix(o.color, vec3(0.50, 0.24, 0.16), smoothstep(0.55, 0.60, paint(soil, q, 0.6)));
		o.color *= 0.86 + 0.22 * dune;
		o.color *= 1.0 - 0.45 * seam(q, 0.24, 0.07) * smoothstep(0.45, 0.6, paint(soil, n, 0.5));
		o.air = vec3(0.95, 0.62, 0.35); o.thick = 0.45;
	} else if (kind == 2) {     // ocean
		float isle = smoothstep(0.66, 0.675, h + (paint(soil, n, 5.0) - 0.5) * 0.3);
		o.color = mix(vec3(0.02, 0.13, 0.34), vec3(0.03, 0.34, 0.52), smoothstep(0.45, 0.64, h));
		o.color = mix(o.color, vec3(0.35, 0.55, 0.30), isle);
		vec3 q = n + wob * 0.9;
		float swirl = paint(soil, vec3(q.x, q.y * 2.6, q.z), 1.3) * 0.65 + paint(soil, q, 6.0) * 0.35;
		o.color = mix(o.color, vec3(0.93, 0.95, 0.98), smoothstep(0.57, 0.76, swirl) * 0.85 * (1.0 - cloudless));
		o.air = vec3(0.30, 0.55, 1.0); o.thick = 1.0;
	} else if (kind == 3) {     // Earth-like
		float e = h + (paint(soil, n, 2.0) - 0.5) * 0.18 - 0.015;
		float dry = smoothstep(0.48, 0.62, paint(soil, n.zxy, 0.5)) * (1.0 - smoothstep(0.5, 0.75, abs(n.y)));
		vec3 green = mix(vec3(0.16, 0.38, 0.15), vec3(0.45, 0.52, 0.25), smoothstep(0.5, 0.68, paint(soil, n, 5.0)));
		vec3 ground_colour = mix(green, vec3(0.78, 0.64, 0.38), dry);
		ground_colour = mix(ground_colour, vec3(0.45, 0.36, 0.28), smoothstep(0.60, 0.68, e));
		vec3 sea = mix(vec3(0.03, 0.14, 0.38), vec3(0.08, 0.36, 0.55), smoothstep(0.44, 0.50, e));
		o.color = mix(sea, ground_colour, smoothstep(0.502, 0.512, e));
		float cap = smoothstep(0.76, 0.80, abs(n.y) + (h - 0.5) * 0.5);
		o.color = mix(o.color, vec3(0.93, 0.96, 1.0), cap);
		float cloud = smoothstep(0.57, 0.76, paint(soil, n + wob * 0.8, 1.0) * 0.6 + paint(soil, n + wob * 0.3, 5.0) * 0.4);
		o.color = mix(o.color, vec3(0.95), cloud * 0.75 * (1.0 - cloudless));
		o.air = vec3(0.30, 0.52, 0.98); o.thick = 0.9;
	} else if (kind == 4) {     // ice world
		o.color = mix(vec3(0.52, 0.68, 0.83), vec3(0.88, 0.92, 0.96), smoothstep(0.40, 0.58, h));
		o.color = mix(o.color, vec3(0.17, 0.33, 0.52), smoothstep(0.575, 0.59, paint(soil, n + wob * 0.4, 0.55)));
		o.color = mix(o.color, vec3(0.30, 0.55, 0.72), max(seam(n + wob * 0.18, 0.35, 0.07), seam(n.zxy + wob * 0.18, 0.8, 0.05) * 0.6));
		o.air = vec3(0.65, 0.82, 1.0); o.thick = 0.6;
	} else if (kind == 5) {     // lava world
		vec3 q = n + wob * 0.25;
		o.color = mix(vec3(0.07, 0.05, 0.05), vec3(0.24, 0.15, 0.12), smoothstep(0.40, 0.65, h));
		float sea = smoothstep(0.585, 0.615, paint(soil, q, 0.7) * 0.7 + h * 0.3);
		float vein = max(seam(q, 0.36, 0.11), seam(q, 1.0, 0.08) * smoothstep(0.45, 0.6, paint(soil, n, 0.9)) * 0.8);
		float hot = max(sea, vein);
		o.glow = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.72, 0.18), smoothstep(0.45, 0.75, paint(soil, n, 9.0))) * hot;
		o.color *= 1.0 - hot;
		o.air = vec3(1.0, 0.36, 0.10); o.thick = 0.55;
	} else if (kind == 6) {     // thick toxic clouds
		// Long curls: the latitude itself is stirred, then cut into decks.
		float y = n.y + wob.x * 0.35 + (paint(soil, n + wob * 0.4, 0.9) - 0.5) * 0.28;
		float a = texture(soil, vec2(y * 1.1, 0.23)).r;
		float b = texture(soil, vec2(y * 2.9, 0.63)).r;
		o.color = mix(vec3(0.36, 0.42, 0.07), vec3(0.76, 0.76, 0.20), smoothstep(0.30, 0.55, a));
		o.color = mix(o.color, vec3(0.94, 0.90, 0.56), smoothstep(0.54, 0.70, a));
		o.color = mix(o.color, vec3(0.44, 0.28, 0.34), smoothstep(0.54, 0.68, b) * 0.65);
		o.air = vec3(0.75, 0.90, 0.20); o.thick = 1.1;
	} else if (kind == 7 || kind == 8 || kind == 9) {   // giants
		float turb = (paint(soil, n + wob * 0.5, 1.6) - 0.5) * 0.14 + (paint(soil, n, 7.0) - 0.5) * 0.02;
		float y = n.y + turb * (kind == 8 ? 0.2 : 1.0);
		float a = texture(soil, vec2(y * 1.35, 0.13)).r;
		float b = texture(soil, vec2(y * 4.1, 0.57)).r;
		if (kind == 7) {
			o.color = mix(vec3(0.45, 0.18, 0.30), vec3(0.86, 0.48, 0.30), smoothstep(0.36, 0.52, a));
			o.color = mix(o.color, vec3(0.97, 0.84, 0.62), smoothstep(0.52, 0.66, a));
			o.color = mix(o.color, vec3(0.62, 0.30, 0.28), smoothstep(0.55, 0.68, b) * 0.75);
			vec3 d = (n - normalize(vec3(0.35, -0.34, 0.86))) * vec3(1.0, 2.0, 1.0);
			float r = length(d) + turb * 0.5;
			vec3 storm = mix(vec3(0.98, 0.72, 0.50), vec3(0.60, 0.10, 0.12), smoothstep(0.42, 0.62, paint(soil, vec3(d.xy * 1.5, r * 3.0), 3.0)));
			o.color = mix(o.color, storm, 1.0 - smoothstep(0.13, 0.22, r));
			o.air = vec3(0.95, 0.66, 0.48); o.thick = 0.5;
		} else if (kind == 8) {
			o.color = mix(vec3(0.07, 0.22, 0.52), vec3(0.20, 0.55, 0.70), smoothstep(0.36, 0.66, a));
			o.color = mix(o.color, vec3(0.55, 0.82, 0.88), smoothstep(0.58, 0.72, b) * 0.45);
			float streak = smoothstep(0.60, 0.74, paint(soil, vec3(n.x, n.y * 4.0, n.z) + wob * 0.3, 0.9)) * 0.45;
			o.color = mix(o.color, vec3(0.95, 0.98, 1.0), streak * 0.8);
			o.air = vec3(0.40, 0.74, 0.95); o.thick = 0.7;
		} else {
			o.color = mix(vec3(0.52, 0.45, 0.55), vec3(0.88, 0.74, 0.50), smoothstep(0.36, 0.58, a));
			o.color = mix(o.color, vec3(0.97, 0.91, 0.72), smoothstep(0.56, 0.70, a));
			o.color = mix(o.color, vec3(0.64, 0.50, 0.40), smoothstep(0.56, 0.70, b) * 0.6);
			o.color = mix(o.color, vec3(0.40, 0.45, 0.55), smoothstep(0.65, 0.95, abs(n.y)));
			o.air = vec3(0.90, 0.82, 0.62); o.thick = 0.4;
		}
	} else if (kind == 10) {    // ice moon
		o.color = mix(vec3(0.56, 0.64, 0.73), vec3(0.80, 0.83, 0.86), smoothstep(0.42, 0.62, h));
		vec3 q = n + wob * 0.25;
		o.color = mix(o.color, vec3(0.52, 0.33, 0.28), seam(q, 0.3, 0.07) * 0.95);
		o.color = mix(o.color, vec3(0.45, 0.55, 0.68), seam(q.zxy, 0.7, 0.05) * 0.75);
		o.color *= 0.8 + 0.3 * smoothstep(0.05, 0.3, paint(pits, n, 2.0));
	} else if (kind == 11) {    // volcanic moon
		o.color = mix(vec3(0.86, 0.68, 0.20), vec3(0.95, 0.88, 0.50), smoothstep(0.42, 0.60, h));
		o.color = mix(o.color, vec3(0.72, 0.42, 0.16), smoothstep(0.54, 0.64, paint(soil, n + wob, 1.6)));
		float spot = cell(n + wob * 0.12, 0.6) + 0.35 * (1.0 - smoothstep(0.40, 0.55, paint(soil, n, 1.3)));
		o.color = mix(o.color, vec3(0.70, 0.25, 0.12), 1.0 - smoothstep(0.22, 0.42, spot));
		float eye = 1.0 - smoothstep(0.11, 0.17, spot);
		o.color = mix(o.color, vec3(0.12, 0.07, 0.05), eye);
		o.glow = vec3(1.0, 0.45, 0.08) * (1.0 - smoothstep(0.05, 0.11, spot));
	} else if (kind == 12) {    // cratered moon
		o.color = mix(vec3(0.48, 0.47, 0.46), vec3(0.68, 0.66, 0.63), smoothstep(0.38, 0.66, h));
		o.color = mix(o.color, vec3(0.28, 0.29, 0.34), smoothstep(0.55, 0.59, paint(soil, n + wob * 0.3, 0.6)));
		o.color = pocked(o.color, n, 0.5, 0.9);
		o.color = pocked(o.color, n.yzx, 1.4, 0.45);
	} else if (kind == 13) {    // shattered world
		o.color = mix(vec3(0.20, 0.17, 0.18), vec3(0.48, 0.40, 0.36), smoothstep(0.38, 0.65, h));
		o.color = pocked(o.color, n, 0.8, 0.6);
		vec3 q = n + wob * 0.2;
		float wide = seam(q, 0.19, 0.16);
		float deep = seam(q, 0.19, 0.06);
		o.color *= 1.0 - wide * 0.85;
		o.glow = mix(vec3(0.55, 0.10, 0.45), vec3(1.0, 0.80, 0.55), deep) * wide * wide;
		o.air = vec3(0.75, 0.30, 0.65); o.thick = 0.5;
	} else if (kind == 14) {    // night-glow world
		o.color = mix(vec3(0.05, 0.08, 0.16), vec3(0.17, 0.15, 0.34), smoothstep(0.40, 0.62, h));
		vec3 q = n + wob * 0.9;
		float patch = smoothstep(0.44, 0.58, paint(soil, q, 0.6));
		float web = max(seam(q, 0.5, 0.10), seam(q, 1.3, 0.07) * 0.75);
		float specks = 1.0 - smoothstep(0.08, 0.2, cell(n, 2.0));
		o.glow = mix(vec3(0.05, 0.85, 0.75), vec3(0.75, 0.25, 1.0), smoothstep(0.45, 0.60, paint(soil, n.zxy, 1.4)))
			* patch * max(web, specks * 0.8) * 1.5;
		o.air = vec3(0.15, 0.75, 0.70); o.thick = 0.8;
	} else if (kind == 15) {    // eye world: one face always to its sun
		float face = light + (h - 0.5) * 0.55 + wob.x * 0.35;
		vec3 ice = mix(vec3(0.55, 0.68, 0.82), vec3(0.95, 0.97, 1.0), smoothstep(0.40, 0.60, h));
		ice = mix(ice, vec3(0.30, 0.45, 0.62), seam(n + wob * 0.3, 1.2, 0.08) * 0.8);
		vec3 belt = mix(vec3(0.20, 0.36, 0.24), vec3(0.58, 0.34, 0.20), smoothstep(0.45, 0.62, h));
		vec3 sea = mix(vec3(0.03, 0.14, 0.36), vec3(0.05, 0.42, 0.55), smoothstep(0.82, 0.55, face));
		o.color = mix(ice, belt, smoothstep(0.30, 0.38, face));
		o.color = mix(o.color, sea, smoothstep(0.56, 0.60, face));
		vec3 eddy = n + wob * 1.3;
		float cloud = smoothstep(0.52, 0.70, paint(soil, eddy, 2.2)) * smoothstep(0.55, 0.95, light);
		o.color = mix(o.color, vec3(0.96), cloud * (1.0 - cloudless));
		o.air = vec3(0.55, 0.70, 1.0); o.thick = 0.7;
	} else {                    // one of Sol's own, from its painted map
		vec2 uv = vec2(atan(n.x, n.z) / TAU + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
		o.color = textureLod(map, uv, 0.0).rgb;
		fine = paint(soil, n, 90.0);
		if (kind == 101) {      // Earth: clouds over the map
			float cloud = smoothstep(0.54, 0.76, paint(soil, n + wob * 0.8, 1.4) * 0.6 + paint(soil, n + wob * 0.3, 6.0) * 0.4);
			o.color = mix(o.color, vec3(0.95), cloud * 0.75 * (1.0 - cloudless));
			o.air = vec3(0.30, 0.52, 0.98); o.thick = 0.9;
		} else if (kind == 102) { o.air = vec3(0.95, 0.60, 0.42); o.thick = 0.35;   // Mars
		} else if (kind == 103) { o.air = vec3(0.98, 0.86, 0.55); o.thick = 1.1;    // Venus
		} else if (kind == 104) { o.air = vec3(0.95, 0.80, 0.62); o.thick = 0.4;    // Jupiter, Saturn
		} else if (kind == 105) { o.air = vec3(0.62, 0.92, 0.95); o.thick = 0.9;    // Uranus
		} else if (kind == 106) { o.air = vec3(0.40, 0.62, 1.0); o.thick = 0.9;     // Neptune
		} else if (kind == 107) { o.air = vec3(0.98, 0.64, 0.22); o.thick = 1.7;    // Titan
		}
	}
	o.color *= 0.86 + 0.28 * fine;
	return o;
}
