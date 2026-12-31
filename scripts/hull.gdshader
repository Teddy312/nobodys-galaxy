// Hulls of ships and stations, lit hard by one sun: bright where it falls, deep
// shadow where it does not, with enough fill to still read the shape. Flat faces, so each face's own slope is found on the spot.
shader_type spatial;
render_mode unshaded, cull_disabled;

global uniform vec3 sun_way;
global uniform float indoors;
uniform sampler2D panel : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform float glint = 0.0;

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VERTEX) > 0.0) {
		n = -n;
	}
	vec3 sun = normalize((VIEW_MATRIX * vec4(sun_way, 0.0)).xyz);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float facing = max(dot(n, sun), 0.0);
	// Outside: hard sunlight and a faint cool fill. Inside: warm lamps overhead,
	// cool shade, and a little thrown back up off the deck.
	vec3 hard = vec3(0.90, 0.85, 0.77) * pow(facing, 0.7) + vec3(0.50, 0.53, 0.66)
		+ vec3(0.05, 0.07, 0.13) * max(-dot(n, up), 0.0);
	vec3 soft = vec3(0.34, 0.37, 0.47) + vec3(0.82, 0.72, 0.55) * facing
		+ vec3(0.12) * max(dot(n, up), 0.0) + vec3(0.14, 0.09, 0.05) * max(-dot(n, up), 0.0);
	vec3 light = mix(hard, soft, indoors);
	light += glint * vec3(1.6) * pow(max(dot(reflect(VIEW, n), sun), 0.0), 12.0);
	ALBEDO = linear(clamp(COLOR.rgb * light, 0.0, 1.0)) * texture(panel, UV).rgb;
}
