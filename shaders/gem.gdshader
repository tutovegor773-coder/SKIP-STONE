shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;

uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec3 ground_color : source_color;
uniform vec3 grain_color : source_color;
uniform vec3 vein_color : source_color;
uniform float bands;
uniform float phase;
uniform float rough;
uniform float glow;
uniform bool metal;
instance uniform float reveal = -1.0;
varying vec3 rest_position;
varying vec3 rest_normal;
void vertex() {
	rest_position = VERTEX;
	rest_normal = NORMAL;
}

void fragment() {
	vec3 v = normalize(transpose(mat3(VIEW_MATRIX * MODEL_MATRIX)) * VIEW);
	vec3 ray = refract(-v, rest_normal, 0.51);
	vec3 reflection = reflect(-VIEW,NORMAL);
	float incidence = clamp(dot(VIEW, NORMAL),0.0,1.0);
	float edge = pow(1.0-incidence,3.0);
	// Inverted pavilion underneath the crown. Fold the transmitted ray
	// into a triangular pattern of light and dark facets inside the stone.
	vec3 p = rest_position + ray * (0.31+rest_position.y*0.63);
	float a = atan(p.z, p.x+0.00001)*1.27324;
	float wedge = abs(fract(a)-0.5);
	float facet = sin(phase+floor(a*2.0)*2.21+dot(ray,vec3(9.0,6.0,-3.0)));
	float caustic = smoothstep(0.04,0.85,facet) * (0.44 + wedge);
	float flash = pow(max(dot(reflection,normalize(vec3(-0.4,0.45,0.8))),0.0),24.0);
	float veins = texture(lattice,p.xz * (bands+1.0) * 0.024 + phase*0.013).g;
	vec3 fire = 0.52+0.48*cos(vec3(0.2,2.4,4.7) + a + 8.5*ray.x);
	vec3 inner = mix(ground_color,grain_color, clamp(0.05+0.34*incidence+0.38*facet+0.13*veins,0.0,1.0));
	float split = abs(fract(4.0*length(p.xz)-wedge)-0.5);
	inner *= 0.63+0.37*smoothstep(0.15,0.25,split);
	ALBEDO = inner;
	ROUGHNESS = rough;
	METALLIC = metal ? 0.91 : 0.32;
	SPECULAR = 0.86;
	EMISSION = inner * (0.14+0.76*caustic) + (fire*0.35+vein_color*0.4)*caustic*caustic + vein_color*(edge*0.56+glow*veins) + vec3(flash*1.72);
	if (metal) EMISSION = inner * (0.18 + edge*0.27 + flash*0.92);
	EMISSION += vec3(1.2,1.52,1.88)*(1.0-smoothstep(0.0,0.115,abs(rest_position.x+rest_position.z*0.26-reveal)));
	ALPHA = metal ? 1.0 : clamp(0.79 + 0.15*edge+0.12*flash + rough*0.52, 0.8, 1.0);
}
