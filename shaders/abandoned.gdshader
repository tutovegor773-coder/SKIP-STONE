shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// R/G: tangent-space slope, B: relief/colour, A: roughness and fracture mask.
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D mural : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float elapsed;
uniform float sunlight;
uniform vec3 tint : source_color;
uniform vec3 horizon : source_color;
uniform float mist;
varying vec3 world_pos;
varying vec3 geometric;
varying vec3 pigment;
varying float surface;

void vertex() {
	world_pos = VERTEX;
	geometric = NORMAL;
	pigment = COLOR.rgb * COLOR.rgb;
	surface = UV2.x;
	// Weight is zero at the stem or branch attachment.
	if (UV2.y > 0.) {
		float phase = world_pos.x * 1.94 + world_pos.z * .83;
		float sway = sin(phase + elapsed * 1.16) + .41 * sin(phase * 2.71 + elapsed * 2.53);
		VERTEX.x += sway * UV2.y;
		VERTEX.z += cos(phase + elapsed * 1.43) * UV2.y * .38;
		if (surface > 8.5) {
			VERTEX.y += .011 * sin(elapsed * 1.84 - world_pos.x * 1.35 - world_pos.z * 1.72);
		}
	}
}

void fragment() {
	vec3 p = world_pos;
	vec3 n = normalize(geometric);
	float dist = length(VERTEX);
	int kind = int(surface + .5);
	vec3 color = pigment;
	float diffuse_fill = .21 + .79 * sunlight;
	float rough = .83;
	float metal = 0.;
	vec3 bounce = vec3(.0);
	float near = 1. - smoothstep(32., 106., dist);
	if (kind == 6 || kind == 9) {
		// Darken leaf bases and transmit warm light through young foliage.
		color *= .45 + .89 * (1.-UV.y);
		bounce = color * tint * (.29 + .41 * max(0., n.y));
		rough = .74;
	} else if (kind == 7) {
		// Patches of old glazing between missing panes reflect the sky.
		vec3 view = normalize(p - CAMERA_POSITION_WORLD);
		float facing = max(0., dot(-view, n));
		float sky = clamp(reflect(view, n).y * 3.2 + .34, 0., 1.);
		color *= .36;
		bounce = mix(vec3(.026,.06,.085), horizon, sky) * (.13 + .24 * (1. - facing));
		metal = .34;
		rough = .2;
	} else {
		// An orthogonal planar projection keeps weathering continuous across
		// adjoining wall modules. The logo uses the facade's own UV instead.
		vec3 axis = abs(n);
		vec2 wall = axis.y > .72 ? p.xz : (axis.x > axis.z ? vec2(-p.z,p.y) : p.xy);
		vec2 coord = wall * .17;
		float coating = texture(detail,wall * vec2(.021,.017)).b;
		vec4 relief = texture(wear, coord);
		float damp = texture(detail, wall * vec2(.103,.024)).r;
		float grain = relief.b - .51;
		float cracks = 1. - smoothstep(.49, .69, relief.a);
		float streaks = smoothstep(.26, .65, damp + grain * .19);
		float ao = clamp(.71 + .42 * streaks + grain * .89, .27, 1.4);
		float erosion = smoothstep(.23, .42, relief.b + .11 * (streaks - .5) + .21 * (coating - .44));
		float strength = .61;
		if (kind == 1 || kind == 2 || kind == 4) {
			// Offset brick courses with stained mortar. On rendered walls the
			// original clay shows through where the plaster has detached.
			vec2 course = wall * vec2(3.2, 8.1);
			course.x += mod(floor(course.y),2.) * .5;
			vec2 tile = fract(course);
			vec2 joint = min(tile,1.-tile);
			vec2 feather = max(fwidth(wall * vec2(3.2,8.1)),vec2(.01));
			vec2 seam = smoothstep(vec2(.025,.056)-.5*feather,vec2(.025,.056)+.5*feather,joint);
			float bond = seam.x * seam.y;
			float band = 1.-smoothstep(.2,1.3,feather.y);
			float shade = fract(sin(dot(floor(course),vec2(23.1,43.72))) * 948.1);
			vec3 clay = kind==1 ? pigment : vec3(.355,.135,.065);
			vec3 brick = mix(vec3(.346,.284,.221),clay*(.61+shade*.64),bond);
			brick = mix(clay,brick,band);
			color = mix(brick,color,kind==1 ? 0. : erosion);
			if (kind == 4) {
				vec4 spray = texture(mural,UV);
				float coverage = spray.a * (1. - cracks * .67) * (.76 + .24*erosion);
				color = mix(color, spray.rgb * (.95+.24*grain), coverage);
				bounce += spray.rgb * coverage * (.46 + .12*erosion) * (.53 + .47*tint);
				ao = mix(ao, .97 + grain * .59, coverage);
				ao *= .68 + .32 * smoothstep(.0,.13,UV.y);
				strength *= 1. - coverage * .54;
			}
			rough = mix(.76,.97,relief.a);
		} else if (kind == 3) {
			float rust = 1. - smoothstep(.34, .61, relief.b + .18 * (streaks - .61) + .16 * (coating - .56));
			color = mix(color,vec3(.27,.084,.036)*(.51+streaks),rust*.87);
			metal = .59 * (1.-rust);
			rough = mix(.55,.94,rust);
			strength = .36;
		} else if (kind == 5) {
			float fibres = texture(detail, vec2(wall.x+wall.y,wall.y+wall.x*.12)*vec2(.016,.68)).g;
			color *= .62 + .74 * fibres;
			rough = .78;
		}
		// Waterline, moss and dark capillary stains.
		float wet = 1. - smoothstep(.08,.72,p.y + grain * .38);
		float moss = (1.-erosion)*smoothstep(.32,.68,damp+.1) * (1.-smoothstep(.26,1.9,p.y));
		color = mix(color,vec3(.127,.14,.042),moss) * ao * (1. - .48 * wet);
		rough *= .97 - .23 * wet;
		vec2 slope = (relief.rg-.5) * near * strength;
		vec3 offset = axis.y>.72 ? vec3(slope.x,0.,slope.y) : (axis.x > axis.z ? vec3(0.,slope.y,-slope.x) : vec3(slope,0.));
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset);
		// Warm diffuse interreflection from the lake on sun-facing masonry.
		bounce += color * tint * (.165 + max(n.z,0.) * .38) * (.62 + .38 * streaks);
	}
	bounce *= .48 + diffuse_fill * .52;
	float haze = 1. - exp(-dist * mist);
	vec3 air = mix(horizon,vec3(.14,.20,.31),.48)*.54;
	ALBEDO = color * (1. - haze);
	EMISSION = mix(bounce,air,haze);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = .32;
}
