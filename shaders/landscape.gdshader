shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 rock : source_color;
uniform vec3 plants : source_color;
uniform float snow_line;
uniform float height_scale;
uniform float mist;
uniform int kind = 0; // 0 land, 1 stone, 2 ice, 3 grass, 4 sand, 5 bottom, 6 kelp
uniform float wind;
uniform float wind_speed;
uniform float beam;
varying vec3 world_pos;
varying vec3 up;
varying vec3 variation;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	variation = COLOR.rgb;
	if (kind==3 || kind==6) {
		float time = wind*(kind==6 ? .56 : 1.);
		float shift = world_pos.x*3.1+world_pos.z*1.63;
		float gust = .65+.43*sin(time*.83+shift*.16);
		float sway = sin(time*2.48+shift)*.037+sin(time*4.86+shift*.92)*.013;
		VERTEX.xz += vec2(sway,.43*sway)*UV.y*UV.y*gust*wind_speed;
	}
}

void fragment() {
	vec3 p = world_pos;
	float dist = length(VERTEX);
	vec2 axis = vec2(p.x+p.z*.48,p.z*.83-p.x*.21)-p.y*vec2(.42,.93);
	float scale = (kind==1 || kind==2) ? 1.12 : .28;
	float grain = texture(detail,axis*scale).r;
	float chunks = texture(detail,axis*.013).r;
	float coarse = texture(detail,axis*.00081).r;
	float height = p.y*height_scale;
	vec3 normal = normalize(up);
	float angle = normal.y;
	float contrast = clamp(.93+(chunks-.5)*1.61+(grain-.5)*1.27+(coarse-.5)*1.43,.2,1.8);
	vec3 stone = rock*contrast;
	vec3 bounce = vec3(.0);
	float spec = .22;
	float rough = .9;
	if (kind==3 || kind==6) {
		float light = UV.y*UV.y;
		stone = plants * variation * (.87+light*1.73);
		bounce = mix(plants,sun_color,.35)*(.06+.29*light)*beam*variation;
		if (kind==6) {
			stone *= vec3(.38,.6,.35);
			bounce *= .085;
		}
	} else {
		// Blend two non-parallel projections on upright cliffs. RG encodes
		// tangent-space normals, B roughness, A mineral and sediment detail.
		float close = 1.-smoothstep(20.,96.,dist);
		vec4 texture_data = texture(mineral,axis*mix(.032,scale*.93,close));
		if (close>.0) {
			vec2 steep = vec2(p.x-p.z*.74,p.y+p.z*.43);
			vec4 side = texture(mineral,steep*scale*1.18);
			texture_data = mix(side,texture_data,smoothstep(.03,.61,abs(angle)));
		}
		if (kind==1 || kind==2) {
			float dry = smoothstep(.034,.32,p.y+grain*.19-.08);
			float seam = 1.-smoothstep(.007,.03,abs(grain*.72+.28*chunks-.58));
			float lum = contrast*.72+(texture_data.a-.32)*1.55;
			stone = rock*max(.15,lum)*(.39+dry*.59);
			stone += seam*(.021+texture_data.a*.047);
			stone *= variation;
			stone = mix(stone,plants*.77,smoothstep(.75,.91,angle)*dry*max(.0,grain-.56)*2.);
			rough = mix(.107,.67,dry)+.57*(texture_data.b-.54);
			spec = mix(.52,.3,dry);
			if (kind==2) {
				stone = mix(vec3(.032,.16,.28),vec3(.54,.71,.83),smoothstep(.15,.83,angle+chunks*.31));
				stone *= .66+texture_data.a*.61;
				rough = .19+texture_data.b*.33;
				bounce = vec3(.03,.12,.17)*(1.-dry);
			}
		} else if (kind==5) {
			float spots = texture(mineral,axis*2.71).a;
			float line = texture(detail,axis*.64+vec2(wind*.009,.0)).r;
			float ray = (1.-smoothstep(.008,.053,abs(line+grain*.41-.67)))*beam;
			stone = mix(vec3(.18,.15,.106),vec3(.66,.53,.34),spots);
			stone *= (.43+.7*grain)*(.72+ray*.68);
			bounce = stone*(.05+.2*ray);
		} else {
			float snow = smoothstep(snow_line-.085,snow_line+.12,
				height+(angle-.46)*.26+(coarse-.52)*.38+(chunks-.47)*.34+(grain-.5)*.33);
			float moss = smoothstep(.36,.88,angle+chunks*.28+(grain-.5)*.31)*(1.-smoothstep(.04,.23,height));
			stone = mix(stone,plants*contrast,moss);
			if (kind==4) stone = mix(vec3(.83,.69,.43)*contrast,stone,smoothstep(.55,1.6,p.y+chunks-.32));
			stone = mix(stone,vec3(.81,.87,.94)*(.73+.52*chunks),snow);
			stone *= mix(.37,.99,smoothstep(.03,.61,p.y+(grain-.5)*.16));
			stone *= .71+.49*texture_data.a;
			rough = .51+.45*texture_data.b;
		}
		vec2 scratch = texture_data.rg*2.-1.;
		vec3 tangent = normalize(cross(normal,abs(normal.z)<.92?vec3(0.,0.,1.):vec3(1.,0.,0.)));
		vec3 bitangent = cross(tangent,normal);
		vec3 n = normalize(normal+(tangent*scratch.x+bitangent*scratch.y)*mix(.53,.87,close));
		NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	}
	float haze = 1.-exp(-dist*mist);
	vec3 dir = normalize(p-CAMERA_POSITION_WORLD);
	float glare = pow(max(dot(sun_dir,dir),0.),64.)*beam;
	vec3 atmosphere = mix(mix(horizon,vec3(.125,.196,.33),.62)*.47,sun_color*.69,glare*.51);
	SPECULAR = spec;
	ROUGHNESS = clamp(rough,.08,.96);
	ALBEDO = stone * (1.-haze);
	EMISSION = bounce+atmosphere*haze*.73+sun_color*glare*(1.-exp(-dist*.004))*.043;
}
