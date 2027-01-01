shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D bottom : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform mat4 reflection_vp;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 deep : source_color;
uniform vec3 shoal : source_color;
uniform float height;
uniform float elapsed;
uniform float rough_water;
uniform float wind_speed;
uniform float beam;
uniform float mist;
uniform float river_speed;
uniform int quality;
uniform vec4 impact[4]; // x, z, time, energy
uniform vec4 impact_dir[4]; // bearing x, z, obliqueness, immersion
uniform bool rings_active;
uniform vec4 wake; // x, z, birth, intensity
uniform vec4 keel; // normalized travel x, z, speed, trail length
uniform vec4 stone; // x, z, projected contact strength, radius
varying vec3 world_pos;
varying vec2 gravity;
varying vec4 mirror_uv;

// Cubic damped concentric waves, centred on the water contact, behind a
// slightly faster leading ripple. Fast glancing impacts elongate the ring.
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 p = world_pos.xz;
	float dist = distance(CAMERA_POSITION_WORLD,world_pos);
	vec2 phase = vec2(p.x*1.35+p.y*1.72-elapsed*1.84,p.x*2.83-p.y*1.31+elapsed*2.39);
	vec2 h = height*vec2(.62,.38)*(1.-smoothstep(10.,60.,dist));
	VERTEX.y = dot(h,sin(phase));
	vec2 tangent = -h*cos(phase);
	gravity = tangent.x*vec2(1.35,1.72)+tangent.y*vec2(2.83,-1.31);
	if (rings_active && dist<24.) {
		for (int i=0;i<4;i++) {
			vec4 mark = impact[i];
			float age = elapsed-mark.z;
			if (age>=0. && age<1.86) {
				vec4 course = impact_dir[i];
				vec2 local = p-mark.xy;
				local -= course.xy*dot(local,course.xy)*course.z*.19;
				float front = length(local)-age*(1.71+mark.w*.43)-.08;
				float envelope = exp(-abs(front)*4.3)*(1.-smoothstep(.0,1.86,age));
				VERTEX.y += cos(front*13.)*.027*mark.w*envelope;
			}
		}
	}
	world_pos.y = VERTEX.y;
	// Reproject the last rendered mirror even during a camera roll or a frame
	// skipped by the low quality preset. A flat reflection plane avoids seams.
	mirror_uv = reflection_vp * vec4(world_pos.x,.0,world_pos.z,1.);
}

float eye_depth(sampler2D source, vec2 uv, mat4 inv_proj) {
	float z = textureLod(source,uv,.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z*2.-1.;
	#endif
	vec4 v = inv_proj*vec4(.0,.0,z,1.);
	return -v.z/max(.00001,v.w);
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec2 p = xz+vec2(.0,elapsed*river_speed);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD-world_pos);
	float dist = length(VERTEX);
	float nearby = 1.-smoothstep(8.,61.,dist);
	vec2 flow = elapsed*vec2(.017,.041)*(.51+.57*wind_speed);
	// A directional Fourier normal field at four wavelengths. Rotation and
	// counter-propagation break the repeating pattern of a single normal map.
	vec4 a = texture(waves,p*vec2(.075,.106)+flow*.48)-.5;
	vec4 b = texture(waves,vec2(p.x*.174-p.y*.086,p.y*.239+p.x*.09)-flow*1.19)-.5;
	vec2 slope = gravity*.78+(a.rg*vec2(.143,.24)+b.rg*vec2(.098,.147))*rough_water;
	vec2 far_band = texture(waves,vec2(p.x*.031-p.y*.005,p.y*.018+p.x*.009)+flow*.14).rg-.5;
	slope += far_band*vec2(.052,.105)*rough_water;
	vec3 stipple = texture(detail,p*vec2(.59,.82)+flow*1.12).rgb-.5;
	if (quality>0 && dist<24.) {
		vec2 tiny = texture(waves,p*vec2(.71,.95)+flow*3.1).rg-.5;
		slope += (tiny*.099+stipple.gb*.062)*(1.-smoothstep(9.,24.,dist))*rough_water;
	}
	slope *= .64+.44*wind_speed;
	float foam = .0;
	float sparkle = .0;
	if (dist<26. && rings_active) {
		for(int j=0;j<4;j++) {
			vec4 mark = impact[j];
			float age = elapsed-mark.z;
			if (age>=.0 && age<1.86) {
				vec2 local = xz-mark.xy;
				vec4 course = impact_dir[j];
				local -= course.xy*dot(local,course.xy)*course.z*.19;
				float radius = length(local);
				float front = radius-age*(1.71+mark.w*.43)-.08+b.g*.067;
				float life = (1.-smoothstep(.07,1.86,age))*mark.w;
				float rim = exp(-abs(front)*5.2)*life;
				vec2 dir = local/max(radius,.01);
				slope += dir*sin(front*34.)*rim*.31;
				float crest = max(.0,cos(front*49.));
				foam += rim*smoothstep(-.12,.25,b.b+a.a+1.14*stipple.g)*(.14+.8*crest);
				foam += max(.0,1.-radius*1.94)*life*smoothstep(-.18,.32,b.b+a.g+b.a);
				sparkle += rim*crest*max(.0,b.g+a.r-.14)*1.9;
				if (course.w>.5) {
					float boil = exp(-radius*3.)*life;
					slope += b.rg*boil*.64;
					foam += boil*smoothstep(-.18,.24,b.g+a.b)*.71;
				}
			}
		}
	}
	if (dist<23. && wake.w>.0) {
		vec2 rel = xz-wake.xy;
		float behind = -dot(rel,keel.xy);
		float side = dot(rel,vec2(-keel.y,keel.x));
		float v = clamp(keel.z*.022,.0,1.);
		float broad = .086+max(.0,behind)*mix(.19,.265,v);
		float age = max(.0,elapsed-wake.z);
		float edge = abs(side)-broad-age*.59+b.a*.127+a.g*.09;
		float len = max(.01,keel.w);
		float live = (1.-smoothstep(.0,.89,age))*wake.w;
		float shade = live*smoothstep(-.09,.12,behind)*(1.-smoothstep(.17*len,len,behind));
		float wash = exp(-abs(edge)*max(3.,14.-2.*behind));
		vec2 normal = vec2(-keel.y,keel.x)*sign(side)+keel.xy*.27;
		float crest = sin(edge*34.+b.a*1.36);
		slope += normal*(crest+b.g*1.4)*shade*wash*.36;
		float lace = smoothstep(-.18,.23,b.b+a.a+b.g*.57+stipple.g*1.42);
		float wash_core = (1.-smoothstep(.0,broad,abs(side)))*exp(-max(.0,behind)*.77);
		slope += a.rg*wash_core*shade*.68;
		foam += shade*(wash*(.19+lace*1.64+.2*crest)+wash_core*lace*.36);
		sparkle += shade*wash*max(.0,b.g+a.a-.12)*1.27;
	}
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 reflected_ray = reflect(-to_eye,n);
	float incidence = clamp(dot(n,to_eye),.0,1.);
	float fresnel = .035+.965*pow(1.-incidence,4.42);
	vec2 uv = mirror_uv.xy/max(.001,mirror_uv.w)*vec2(.5,-.5)+.5;
	vec2 ripple = slope*vec2(.31,.58)*(.27+.73*nearby);
	uv.y += world_pos.y/max(1.,dist)*.92;
	vec3 reflected = texture(reflection,clamp(uv+ripple,vec2(.002),vec2(.998))).rgb;
	vec3 refracted = deep;
	// Sample the opaque underwater pass. Reject displaced samples crossing
	// dry geometry to keep silhouettes clean. Beer absorption is strongest
	// in red so stones and submerged leaves turn blue as depth increases.
	if (dist<66.) {
		float gap = max(.0,eye_depth(depth_map,SCREEN_UV,INV_PROJECTION_MATRIX)+VERTEX.z);
		if (gap<6. && gap>.0) {
			vec2 bend = clamp(SCREEN_UV+slope*min(.13,gap*.18)/max(1.,dist*.38),vec2(.002),vec2(.998));
			float under = eye_depth(depth_map,bend,INV_PROJECTION_MATRIX)+VERTEX.z;
			if (under<=.0 || under>6.) {
				bend = SCREEN_UV;
				under = gap;
			}
			vec3 bed = textureLod(bottom,bend,.0).rgb;
			vec3 transmission = exp(-vec3(3.21,1.86,1.62)*under);
			refracted = mix(deep,bed,transmission)+shoal*.32*under*exp(-under*1.75);
			float line = 1.-smoothstep(.0,.086,gap);
			foam += line*max(.0,a.b+b.g)*.42;
		}
	}
	vec3 color = mix(refracted,reflected*vec3(.76,.87,.96),fresnel);
	vec2 contact = xz-stone.xy+slope*.06;
	color *= 1.-.52*stone.z*exp(-dot(contact,contact)/max(.001,stone.w));
	// Capillary glints and a broader reflected light path. Mist suppresses
	// only the unresolved part, preserving hard sparkles on raised crests.
	float delta = max(.0,1.-dot(reflected_ray,sun_dir));
	float lobe = exp(-delta*152.)*.19+exp(-delta*1280.)*1.18+exp(-delta*7800.)*5.9;
	color += sun_color*beam*lobe;
	color += horizon*max(.0,a.g+b.r+stipple.b-.23)*nearby*.117*beam;
	vec3 froth = mix(vec3(.39,.61,.82),vec3(.85,.96,1.),.19+beam*.64+b.a*.24);
	color = mix(color,froth,clamp(foam,.0,1.));
	color += sun_color*(sparkle*1.83)*beam;
	ALBEDO = mix(color,horizon*.58,(1.-exp(-dist*mist))*.58);
}
