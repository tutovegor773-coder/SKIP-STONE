shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tree : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 plants : source_color;
uniform float wind;
uniform float mist;
uniform float snowy;
varying vec3 pos;
varying vec3 tint;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	VERTEX.x += .014*sin(wind*1.47+pos.z+pos.x)*pow(1.-UV.y,2.);
	tint = COLOR.rgb;
}
void fragment() {
	vec4 tex = texture(tree,UV);
	if (tex.a < .41) { discard; }
	vec3 dir = normalize(pos-CAMERA_POSITION_WORLD);
	float dist = length(VERTEX);
	float haze = 1.-exp(-dist*mist);
	float glare = pow(max(dot(sun_dir,dir),0.),64.);
	float rim = max(.5-UV.x,0.) + (1.-UV.y)*.5;
	vec3 canopy = plants*(tex.g*2.56 + .09)*tint;
	canopy += sun_color * pow(rim,2.) * tex.g * .47;
	canopy = mix(canopy,vec3(.64,.74,.92),snowy*smoothstep(.18,.76,tex.g));
	vec3 atmosphere = mix(horizon*.77,sun_color*1.06,glare*.6);
	ALBEDO = mix(canopy,atmosphere*.81,haze);
}
