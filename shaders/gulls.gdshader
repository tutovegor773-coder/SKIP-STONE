shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float elapsed;
uniform vec3 horizon : source_color;
uniform vec3 sun_color : source_color;
uniform float mist;
varying vec3 tint;

void vertex() {
	float id = float(INSTANCE_ID);
	float t = elapsed*.87+id*.43;
	float span = UV.x;
	float stroke = sin(t*6.2)*smoothstep(.04,.67,sin(t*.78))*.37;
	VERTEX.y += span*(stroke-.13*span);
	VERTEX.y += .14*sin(t*2.4);
	float haze = 1.-exp(-distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz)*mist);
	tint = mix(vec3(.021,.025,.037)+sun_color*max(.0,stroke)*.19,horizon*.57,haze);
}
void fragment() {
	ALBEDO = tint;
}
