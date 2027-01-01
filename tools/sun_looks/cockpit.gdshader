// Prototype: the sun's light falling on the cockpit's own picture, brightest on the
// side the sun is on. The windows are see-through there, so only the frame is lit.
shader_type canvas_item;
render_mode blend_add;

uniform vec2 at;
uniform vec2 size;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.5);
uniform float amount = 0.5;

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float d = length(UV * size + vec2(0.0, 0.0) - at) / size.x;
	float fall = exp(-d * 0.75) * amount;
	COLOR = vec4((art.rgb * tint * 1.6 + tint * 0.14) * fall, art.a);
}
