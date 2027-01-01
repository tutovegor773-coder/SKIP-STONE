shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tree : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 plants : source_color;
uniform float wind;
uniform float wind_speed;
uniform float beam;
uniform float mist;
uniform float snowy;
varying vec3 pos;
varying vec3 tint;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float pulse = sin(wind*1.47+pos.z*.73+pos.x*.31);
	float gust = .63+.38*sin(wind*.74+pos.x*.37);
	VERTEX.xz += vec2(pulse*.016,cos(wind*1.98+pos.x)*.011)*pow(1.-UV.y,2.)*gust*wind_speed;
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
	canopy += sun_color * pow(rim,2.) * tex.g * .52*beam;
	canopy = mix(canopy,vec3(.64,.74,.92),snowy*smoothstep(.18,.76,tex.g));
	vec3 atmosphere = mix(mix(horizon,vec3(.079,.179,.269),.61)*.59,sun_color*.65,glare*.56*beam);
	ALBEDO = mix(canopy,atmosphere*.81,haze);
}
