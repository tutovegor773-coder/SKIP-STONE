shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age;
uniform float force;
uniform vec3 highlight : source_color;
uniform bool crown = false;
varying float fade;

void vertex() {
	float t = age;
	if (crown) {
		float e = t*2.7;
		float wave = max(0.,4.*e*(1.-e));
		VERTEX.xz *= .08+t*(.92+force*.37);
		VERTEX.y *= wave*(.45+.53*force);
		fade = 1.-smoothstep(.08,.37,t);
	} else {
		// The initial velocity/size is shared by every impact via one MultiMesh.
		vec3 v = INSTANCE_CUSTOM.xyz * (.74+force*.38);
		vec3 pos = v*t-vec3(0.,t*t*5.9,0.);
		vec3 forward = normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 up = normalize(v-vec3(0.,t*11.8,0.));
		vec3 side = normalize(cross(forward,up));
		VERTEX = pos + vec3(0.,.04,0.) + (side*VERTEX.x+up*VERTEX.y*(1.45+abs(v.y-11.8*t)*.63))*INSTANCE_CUSTOM.w;
		fade = smoothstep(-.03,.024,pos.y+.04) * (1.-smoothstep(.58,.94,t));
	}
}
void fragment() {
	float edge = 1.-smoothstep(.15,.5,length(UV-.5));
	if (crown) { edge = .035+.32*UV.y; }
	ALBEDO = highlight * (.77+UV.y*.78);
	ALPHA = fade * edge * .83;
}
