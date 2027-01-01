// A sun that shines: its whole face burns, long slow rays stream off it and its light
// fills the window. Laid over the view, under the cockpit. See scripts/glare.gd.
shader_type canvas_item;
render_mode blend_add;

uniform vec2 at;               // the sun's middle, in canvas units
uniform float disc = 100.0;    // its radius, in canvas units
uniform vec2 size;             // of the whole canvas
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 0.0;  // how nearly the ship is looking at it

float hash(float n) { return fract(sin(n * 91.7) * 43758.5); }
float noise1(float x) { float i = floor(x); float f = fract(x); return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	// Chunky pixels, as the rest of the sky.
	float px = 4.0;
	vec2 p = (floor(UV * size / px) + 0.5) * px - at;
	float d = length(p);
	// A sun too far off to show a face still shines as one: a floor to its size.
	float r = d / max(disc, 42.0);
	float out_by = max(r - 1.0, 0.0);
	float ang = atan(p.y, p.x);
	float wide = size.x;
	float on = 1.0 - smoothstep(0.93, 1.06, d / max(disc, 14.0));   // the whole face
	float small = 1.0 - smoothstep(30.0, 140.0, disc);   // far off: a white-hot point
	float huge = smoothstep(220.0, 600.0, disc);         // close: let the surface show
	vec3 warm = mix(tint, vec3(1.0), 0.55);
	// Both noises close on themselves round the circle, so there is no seam.
	float turn = ang / 6.2831853;
	float a = fract(turn + TIME * 0.004) * 56.0;
	float b = fract(turn - TIME * 0.0028) * 144.0;
	float rays = mix(noise1(a), noise1(0.0), smoothstep(55.0, 56.0, a)) * 0.6
		+ mix(noise1(b), noise1(0.0), smoothstep(143.0, 144.0, b)) * 0.4;
	rays *= rays;
	vec3 c = warm * on * (0.30 + 0.42 * clamp(1.0 - r * r, 0.0, 1.0)) * (1.0 - 0.55 * huge);
	c += warm * (1.0 - on) * exp(-out_by * 3.5);
	c += tint * (0.6 * exp(-out_by) + 0.30 * exp(-d / wide)) * step(1.0, r);
	c += warm * (1.0 - on) * rays * 0.9 * exp(-out_by * 0.9);
	c += tint * 0.06;
	c += warm * small * 0.9 * exp(-d / (wide * 0.07));
	c += tint * small * 0.32 * exp(-d / (wide * 0.25));
	c += warm * small * 0.9 * rays * 0.9 * exp(-d / (wide * 0.22));
	c += vec3(1.0) * on * small * 1.1;
	c *= strength;
	COLOR = vec4(floor(c * 48.0 + hash(dot(floor(UV * size / px), vec2(1.0, 57.0)))) / 48.0, 1.0);
}
