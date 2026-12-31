shader_type sky;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 high_sky : source_color;
uniform float humidity;

void sky() {
	vec3 d = EYEDIR;
	float elevation = max(d.y,0.);
	float radial = length(d-sun_dir);
	float flare = 1. / (1. + 78.*radial*radial);
	vec3 sky_color = mix(high_sky,horizon,exp(-elevation*10.4));
	sky_color += sun_color * (flare * 0.34 + exp(-elevation*13.)*0.24);
	// A plane of billowing stratocumulus, lit on the lower limb.
	vec2 p = d.xz / (0.023 + elevation);
	vec2 cloud = p * vec2(.021,.012);
	float wisps = texture(detail,cloud*0.45+vec2(.5,.2)).r;
	float mass = texture(detail,cloud).r * .70
		+ texture(detail,cloud*2.7).r * .19 + wisps*.11;
	float top = texture(detail,cloud*.99).r;
	float lower = clamp((top-mass)*5.,0.,1.);
	float cover = smoothstep(.47,.59,mass+humidity)
		* smoothstep(.045,.15,elevation);
	vec3 cloud_color = mix(high_sky*1.14+horizon*.09,
		sun_color*1.35+horizon*.32, lower*.76+flare*.55);
	sky_color = mix(sky_color, cloud_color, cover);
	sky_color += sun_color * (exp(-radial*34.) * .84 + .00047 / (.0006+radial*radial));
	sky_color += vec3(5.,3.2,1.8) * (1.-smoothstep(.013,.015,radial));
	COLOR = sky_color;
}
