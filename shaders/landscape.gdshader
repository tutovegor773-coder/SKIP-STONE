shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform vec3 horizon : source_color;
uniform vec3 rock : source_color;
uniform vec3 plants : source_color;
uniform float snow_line;
uniform float height_scale;
uniform float mist;
uniform int kind = 0; // 0 land, 1 stone, 2 ice, 3 grass, 4 sand
uniform float wind;
varying vec3 world_pos;
varying vec3 up;
varying vec3 variation;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	variation = COLOR.rgb;
	if (kind == 3) {
		VERTEX.x += .048*sin(wind*2.1 + world_pos.x*4.+world_pos.z*2.)*UV.y;
	}
}

void fragment() {
	vec3 p = world_pos;
	float dist = length(VERTEX);
	vec2 axis = vec2(p.x+p.z*.48,p.z*.83-p.x*.21)-p.y*vec2(.42,.93);
	float scale = (kind==1 || kind==2) ? 1.12 : 0.28;
	float grain = texture(detail,axis*scale).r;
	float chunks = texture(detail,axis*.013).r;
	float coarse = texture(detail,axis*.00081).r;
	float height = p.y*height_scale;
	float angle = dot(up,vec3(0.,1.,0.));
	float contrast = clamp(0.94+(chunks-.5)*1.1 + (grain-.5)*1.2 + (coarse-.5)*.8,.26,1.65);
	vec3 stone = rock*contrast;
	if (kind==1 || kind==2) {
		vec3 flecks = texture(detail,axis*2.74).rgb;
		float wet = smoothstep(.05,.46,p.y+grain*.16-.1);
		float seam = 1. - smoothstep(.008,.028,abs(grain*.72+.28*chunks-.58));
		stone = rock*max(.15,contrast+1.24*(flecks.g-.5)) * (0.47+wet*.55);
		stone += seam * (.015+flecks.r*.034);
		stone *= variation;
		ROUGHNESS = mix(.45,.82,wet);
		if (kind==2) {
			stone = mix(vec3(.04,.23,.42),vec3(.59,.71,.83),smoothstep(.12,.82,angle+chunks*.31));
			stone *= .7+grain*.61;
			ROUGHNESS = .59;
		}
	} else if (kind==3) {
		stone = plants * variation * (1.65+UV.y*1.4);
		ROUGHNESS = .94;
	} else {
		float snow = smoothstep(snow_line-.085,snow_line+.12,
			height + (angle-.46)*.26 + (coarse-.52)*.38 + (chunks-.47)*.34 + (grain-.5)*.33);
		float moss = smoothstep(.36,.88,angle+chunks*.28+(grain-.5)*.31)* (1.-smoothstep(.04,.23,height));
		stone = mix(stone,plants*contrast,moss);
		if (kind==4) {
			stone = mix(vec3(.83,.69,.43)*contrast,stone,smoothstep(.55,1.6,p.y+chunks-.32));
		}
		stone = mix(stone,vec3(.88,.9,.98)*(.73+.52*chunks),snow);
		stone *= mix(.39,1.,smoothstep(.03,.61,p.y+(grain-.5)*.16));
		ROUGHNESS = .9;
	}
	float haze = 1.-exp(-dist*mist);
	vec3 dir = normalize(p-CAMERA_POSITION_WORLD);
	float glare = pow(max(dot(sun_dir,dir),0.),64.);
	vec3 atmosphere = mix(mix(horizon,vec3(.14,.20,.31),.48)*.56,sun_color*.69,glare*.43);
	SPECULAR = .22;
	ALBEDO = stone * (1.-haze);
	EMISSION = atmosphere * haze*.74 + sun_color * glare * (1.-exp(-dist*.004))*.038;
}
