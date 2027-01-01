shader_type spatial;
render_mode cull_disabled, unshaded;

// A separate alpha-tested surface keeps opaque buildings eligible for early Z.
uniform sampler2D branches : filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color;
uniform vec3 horizon : source_color;
uniform float mist;
uniform float elapsed;
uniform float sunlight;
varying vec3 pigment;


void vertex() {
	vec3 point = VERTEX;
	pigment = COLOR.rgb * COLOR.rgb;
	float phase = point.x * 1.94 + point.z * .83;
	float sway = sin(phase + elapsed * 1.16) + .41 * sin(phase * 2.71 + elapsed * 2.53);
	VERTEX.x += sway * UV2.y;
	VERTEX.z += cos(phase + elapsed * 1.43) * UV2.y * .38;
}

void fragment() {
	vec4 twig = texture(branches, UV);
	if (twig.a < .46) { discard; }
	float light = .12 + twig.r * twig.r * 1.66;
	vec3 leaf = pigment * light * (.54 + .46 * sunlight);
	leaf += tint * vec3(.32,.33,.041) * light * (.12 + .88*sunlight) * (1.-UV.y);
	float haze = 1. - exp(-length(VERTEX) * mist);
	vec3 air = mix(horizon,vec3(.14,.20,.31),.48)*.54;
	ALBEDO = mix(leaf,air,haze);
}
