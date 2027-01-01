// Prototype of the looks for a sun that shines: drawn over the view, under the cockpit.
shader_type canvas_item;
render_mode blend_add;

uniform vec2 at;               // the sun's middle, in screen pixels
uniform float disc = 100.0;    // its radius, in screen pixels
uniform vec2 size;             // of this control
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.5);
uniform int look = 1;
uniform float strength = 1.0;

float hash(float n) { return fract(sin(n * 91.7) * 43758.5); }
float noise1(float x) { float i = floor(x); float f = fract(x); return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	// Chunky pixels, as the rest of the sky.
	float px = 4.0;
	vec2 p = (floor(UV * size / px) + 0.5) * px - at;
	float d = length(p);
	// A sun too far off to show a face still shines as one: a floor to its size.
	float R = max(disc, 42.0);
	float r = d / R;
	float out_by = max(r - 1.0, 0.0);
	float ang = atan(p.y, p.x);
	float wide = size.x;
	float on = 1.0 - smoothstep(0.93, 1.06, d / max(disc, 14.0));   // the whole face
	vec3 warm = mix(tint, vec3(1.0), 0.55);
	vec3 c = vec3(0.0);
	float small = 1.0 - smoothstep(30.0, 140.0, disc);   // far off: a white-hot point
	float huge = smoothstep(220.0, 600.0, disc);         // close: let the surface show
	float rays = noise1(ang * 9.0 + TIME * 0.25) * 0.6 + noise1(ang * 23.0 - TIME * 0.4) * 0.4;
	rays = pow(rays, 2.0);
	if (look == 1) {
		// The whole face burns, brightest in a broad middle; a thick halo; the surface stays.
		c += warm * on * (0.16 + 0.30 * (1.0 - r * r)) * (1.0 - 0.6 * huge);
		c += warm * (1.0 - on) * 0.85 * exp(-out_by * 5.0);
		c += tint * (0.45 * exp(-out_by * 1.3) + 0.18 * exp(-d / (wide * 0.75))) * step(1.0, r);
		c += tint * (1.0 - on) * rays * 0.35 * exp(-out_by * 1.6);
	} else if (look == 2) {
		// Blazing: hotter, long moving rays, and its light fills the window.
		c += warm * on * (0.30 + 0.42 * (1.0 - r * r)) * (1.0 - 0.55 * huge);
		c += warm * (1.0 - on) * 1.0 * exp(-out_by * 3.5);
		c += tint * (0.6 * exp(-out_by * 1.0) + 0.30 * exp(-d / (wide * 1.0))) * step(1.0, r);
		c += warm * (1.0 - on) * rays * 0.9 * exp(-out_by * 0.9);
		c += tint * 0.06;
	} else {
		// Blinding: the face is nearly white, the surface only a ghost at the rim.
		c += vec3(1.0, 0.97, 0.90) * on * (0.98 - 0.48 * smoothstep(0.55, 1.0, r)) * (1.0 - 0.35 * huge);
		c += vec3(1.0, 0.97, 0.92) * (1.0 - on) * 1.1 * exp(-out_by * 2.8);
		c += tint * (0.8 * exp(-out_by * 0.8) + 0.4 * exp(-d / (wide * 1.2))) * step(1.0, r);
		c += warm * (1.0 - on) * rays * 1.3 * exp(-out_by * 0.6);
		c += tint * 0.12;
	}
	float k = look == 1 ? 0.55 : (look == 2 ? 0.9 : 1.2);
	c += warm * small * k * exp(-d / (wide * 0.07));
	c += tint * small * k * 0.35 * exp(-d / (wide * 0.25));
	c += warm * small * k * rays * 0.9 * exp(-d / (wide * (look == 1 ? 0.10 : 0.22)));
	c += vec3(1.0) * on * small * 0.3;
	c *= strength;
	COLOR = vec4(floor(c * 48.0 + hash(dot(floor(UV * size / px), vec2(1.0, 57.0)))) / 48.0, 1.0);
}
