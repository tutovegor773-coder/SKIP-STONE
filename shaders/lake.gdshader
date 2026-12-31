shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 deep : source_color;
uniform vec3 shoal : source_color;
uniform float height;
uniform float elapsed;
uniform float rough_water;
uniform vec4 impact[4]; // x, z, time, energy
uniform vec4 wake;
uniform float river_speed;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 p = world_pos.xz;
	float dist = distance(CAMERA_POSITION_WORLD,world_pos);
	float h = height*(.62*sin(p.x*1.35+p.y*1.72-elapsed*1.84)
		+ .38*sin(p.x*2.83-p.y*1.31+elapsed*2.39));
	VERTEX.y = h * (1.-smoothstep(10.,60.,dist));
	world_pos.y = VERTEX.y;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec2 p = xz + vec2(0.,elapsed*river_speed);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	float range_to_eye = length(VERTEX);
	float distance_fade = 1.-smoothstep(10.,110.,range_to_eye);
	float near = clamp(1.-range_to_eye*.051,0.,1.);
	vec2 flow = elapsed*vec2(.004,.019);
	vec3 a = texture(detail,p*vec2(.025,.092)+flow*.68).rgb - .5;
	vec3 b = texture(detail,p*vec2(.085,.19)-flow*1.75).rgb - .5;
	vec2 c = texture(detail,p*vec2(.19,.62)+flow*4.).gb - .5;
	vec2 slope = (a.gb*.23+b.gb*.125 + c*.08) * vec2(.64,1.) * rough_water;
	// A coarser normal band keeps distant reflections alive below the texel footprint.
	vec2 far_band = texture(detail,p*vec2(.007,.017)+flow*.25).gb-.5;
	slope += far_band*vec2(.045,.091)*rough_water;
	float foam = 0.;
	if (range_to_eye < 45.) {
		for(int j=0;j<4;j++) {
			vec4 mark = impact[j];
			float age = elapsed-mark.z;
			vec2 local = xz-mark.xy;
			float radius = length(local);
			float front = radius - age*(1.71+mark.w*.43) - .08 + b.g*.07;
			float life = (1.-smoothstep(.06,1.58,age))*mark.w;
			float rim = exp(-abs(front)*6.7)*life;
			slope += local / max(radius,.01) * sin(front*38.)*rim*.23;
			foam += rim*smoothstep(-.032,.12,b.x+c.x+.04) * (.34+.64*cos(front*45.));
			foam += max(0.,1.-radius*2.05) * life * smoothstep(.08,.38,b.g+c.x+.4);
		}
		float keel = abs(xz.x-wake.x) - (xz.y-wake.y)*.18;
		float wake_fade = (1.-smoothstep(.0,1.5,xz.y-wake.y)) * step(wake.y,xz.y) * wake.w;
		slope.y += sin(keel*41.) * wake_fade * .16 * exp(-abs(keel)*10.);
		foam += wake_fade*.6*exp(-abs(keel)*16.);
	}
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 reflected_ray = reflect(-to_eye,n);
	float incidence = clamp(dot(n,to_eye),0.,1.);
	float fresnel = .065 + .935*pow(1.-incidence,4.2);
	// A second camera sees only the shore. Invert Y to reproject its mirrored view.
	vec2 uv = vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	vec2 ripple = slope * vec2(.28,.65) * (.53 + .47*distance_fade);
	uv.y += world_pos.y / max(1., range_to_eye)*1.5;
	vec3 reflected = texture(reflection,clamp(uv+ripple,vec2(.002),vec2(.998))).rgb;
	float depth = clamp(.43 - xz.y*.28 - abs(xz.x)*.17,0.,1.);
	vec2 bent = xz + slope * (.42+depth) + to_eye.xz*.19;
	vec3 bed = texture(detail,bent*.52).rgb;
	vec3 rock = mix(shoal,shoal*3.1,smoothstep(.22,.85,bed.r+.23*bed.b));
	rock *= .74 + .26 * smoothstep(-.1,.2,b.r+a.g);
	vec3 refracted = mix(rock,deep,smoothstep(.0,.97,depth));
	vec3 color = mix(refracted,reflected,fresnel);
	vec2 contact = xz-wake.xy + slope*.06;
	color *= 1.-.41*wake.w*exp(-dot(contact,contact)*53.);
	// Unresolved capillary waves broaden the light path toward the horizon.
	float delta = max(0.,1.-dot(reflected_ray,sun_dir));
	float lobe = exp(-delta*185.)*.27+exp(-delta*1190.)*1.25+exp(-delta*6300.)*4.5;
	color += sun_color*lobe;
	color += horizon * max(0.,a.g+b.b-.19)*near*.18;
	color = mix(color,vec3(.78,.93,1.),clamp(foam,0.,1.));
	ALBEDO = color;
}
