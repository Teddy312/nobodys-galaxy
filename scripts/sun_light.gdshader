// The sun's light falling on the cockpit's own picture, brightest on the side the sun
// is on. The windows are see-through there, so only the frame and console are lit.
shader_type canvas_item;
render_mode blend_add;

uniform vec2 at;               // the sun, in canvas units
uniform float wide = 1080.0;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.5);
uniform float amount = 0.0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float fall = exp(-length(place - at) / wide * 0.75) * amount;
	COLOR = vec4((art.rgb * tint * 1.6 + tint * 0.14) * fall, art.a);
}
