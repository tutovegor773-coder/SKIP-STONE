shader_type sky;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 high_sky : source_color;
uniform float humidity;
uniform float elapsed;
uniform float wind_speed;
uniform float beam;
uniform bool dusk;

void sky() {
	vec3 d = EYEDIR;
	float elevation = max(d.y,0.);
	float radial = length(d-sun_dir);
	float flare = 1. / (1. + 59.*radial*radial);
	float low = exp(-elevation*10.48);
	vec3 sky_color = mix(high_sky,horizon,low);
	sky_color += sun_color * (flare * .28 + low*.24)*beam;

	// Independent high cirrus and fronts of cumulus. Sampling the density
	// towards the incident light gives the billows warm, narrow silver edges.
	vec2 p = d.xz / (.036 + elevation);
	vec2 wind = vec2(elapsed*.00052,elapsed*.00025)*wind_speed;
	vec2 cloud = p * vec2(.032,.014) + wind;
	float wisps = texture(detail,p*vec2(.041,.009)+vec2(.41,.211)-wind*.52).r;
	float base = texture(detail,cloud).r;
	float feather = texture(detail,cloud*3.47+wind*.58).r;
	float mass = base*.74 + feather*.26;
	float upper = texture(detail,cloud-vec2(.0014,.0042)).r;
	float lower = clamp((mass-upper)*6.+(feather-.5)*.8,0.,1.);
	float cover = smoothstep(.47,.56,mass+humidity)*smoothstep(.032,.14,elevation);
	float silver = min(1.,lower*.9 + flare*.79);
	vec3 lead = mix(high_sky*.76+horizon*.102,horizon*.43,low);
	vec3 lit = mix(horizon*.62,sun_color*1.05+horizon*.26,sqrt(beam));
	vec3 cloud_color = mix(lead,lit,silver)*(.77+.41*feather);
	float cirrus = smoothstep(.53,.73,wisps)*smoothstep(.12,.43,elevation);
	sky_color = mix(sky_color,lit,cirrus*.21);
	sky_color = mix(sky_color,cloud_color,cover*.96);
	if (dusk) {
		vec2 stars = d.xy*427.;
		float seed = fract(sin(dot(floor(stars),vec2(57.17,161.31)))*3762.754);
		float light = (1.-smoothstep(.05,.46,length(fract(stars)-.5)))*step(.997,seed);
		sky_color += light*smoothstep(.15,.43,elevation)*(1.-cover)*.55;
	}
	float radiant = beam*(1.-cover*.68);
	sky_color += sun_color*(exp(-radial*28.)*.92+.00046/(.00052+radial*radial))*radiant;
	sky_color += vec3(5.,3.7,2.4)*(1.-smoothstep(.012,.015,radial))*radiant*radiant;
	COLOR = sky_color;
}
