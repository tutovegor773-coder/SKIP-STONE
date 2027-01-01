shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age;
uniform float force;
uniform float glance;
uniform vec3 highlight : source_color;
uniform vec3 sun_color : source_color;
uniform float beam;
uniform bool sink = false;
uniform int kind = 0; // 0 ballistic drops, 1 ejecta sheet, 2 air bubbles, 3 surf spray
uniform float speed;
uniform float release_time;
varying float fade;
varying float flash;

void vertex() {
	float t = age;
	float id = float(INSTANCE_ID);
	float seed = fract(id*.618034);
	flash = .0;
	if (kind==1) {
		float e = t*(sink?2.36:2.96);
		float wave = max(.0,4.*e*(1.-e));
		float front = clamp(.5-.5*VERTEX.z,.0,1.);
		VERTEX.xz *= .067+t*(.81+force*.44);
		VERTEX.z *= 1.+glance*.52;
		VERTEX.z -= t*glance*.73;
		VERTEX.y *= wave*(.28+.61*force)*mix(1.,.51+front,glance);
		fade = 1.-smoothstep(.067,.37,t);
		flash = max(.0,sin(UV.x*27.+6.*age));
	} else if (kind==2) {
		// Expanding trapped air collects around the immersion point. Bubbles
		// reach the free surface at staggered times and then burst.
		float rise = t-(.09+.61*seed);
		float turn = seed*62.+t*.73;
		vec3 pos = vec3(cos(turn),.0,sin(turn))*force*(.049+.29*fract(id*.37)+t*.085);
		pos.y = .033+min(.0,rise*.52);
		vec3 right = INV_VIEW_MATRIX[0].xyz*mat3(MODEL_MATRIX);
		vec3 up = INV_VIEW_MATRIX[1].xyz*mat3(MODEL_MATRIX);
		float size = (.013+.033*fract(id*.73))*(.91+.14*sin(t*9.));
		VERTEX = pos+(right*VERTEX.x+up*VERTEX.y)*size;
		fade = smoothstep(-.05,.06,rise)*(1.-smoothstep(.24,.62,rise));
		flash = seed;
	} else {
		vec3 v = INSTANCE_CUSTOM.xyz;
		float scale = INSTANCE_CUSTOM.w;
		float end = .9;
		vec3 start = vec3(.0,.034,.0);
		if (kind==3) {
			float side = mod(id,2.)<.5?-1.:1.;
			float strength = clamp(speed*.022,.0,1.);
			end = .123+.134*fract(id*.213);
			t = fract(age/end+seed)*end + release_time;
			float back = speed*(.36+.19*seed);
			v = vec3(side*(back*(.18+.082*seed)+.34*v.x),v.y*(.33+.36*strength),back);
			start.x = side*.079;
			scale *= .62+.52*strength;
			fade = 1.-smoothstep(end*.46,end,t);
		} else {
			v *= .56+force*.48;
			v.z -= glance*(.49+seed*.91);
			v.y *= mix(1.,.68,glance);
			scale *= .91+.29*force;
			fade = 1.-smoothstep(.54,end,t);
		}
		vec3 pos = start+v*t-vec3(.0,t*t*4.905,.0);
		vec3 forward = normalize(INV_VIEW_MATRIX[2].xyz*mat3(MODEL_MATRIX));
		vec3 up = normalize(v-vec3(.0,t*9.81,.0)+vec3(.0001));
		vec3 wide = cross(forward,up);
		wide /= max(.001,length(wide));
		float stretch = 1.12+min(2.4,length(v-vec3(.0,t*9.81,.0))*.29);
		VERTEX = pos+(wide*VERTEX.x+up*VERTEX.y*stretch)*scale;
		fade *= smoothstep(-.014,.018,pos.y);
		flash = smoothstep(.5,.99,sin(seed*74.+t*31.));
	}
}

void fragment() {
	vec2 cell = UV-.5;
	float r = length(cell);
	float edge = 1.-smoothstep(.17,.5,r);
	float glint = 1.-smoothstep(.036,.257,length(cell+vec2(.096,.14)));
	if (kind==1) {
		edge = .09+.317*UV.y+.128*flash;
		glint = smoothstep(.78,.97,UV.y)*flash;
	}
	if (kind==2) {
		edge = smoothstep(.23,.41,r)*(1.-smoothstep(.41,.5,r))*.53+glint;
	}
	ALBEDO = highlight*(.61+UV.y*.58)+sun_color*beam*(glint*1.67+flash*.72);
	ALPHA = clamp(fade*edge*.93,.0,1.);
}
