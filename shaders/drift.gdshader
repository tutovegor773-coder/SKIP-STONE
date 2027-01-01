shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float elapsed;
uniform float wind_speed;
uniform float snow;
uniform vec3 tint : source_color;
varying float opacity;

void vertex() {
	vec3 p = mod(INSTANCE_CUSTOM.xyz + vec3(wind_speed,mix(.19,-1.16,snow),.23)*elapsed,vec3(19.,7.,15.));
	p.x += .4*sin(elapsed+p.z*1.3)*wind_speed;
	p.y += .14*sin(elapsed*1.39+p.x*2.4);
	p += vec3(-9.5,-1.,-15.5);
	vec3 center = vec3(CAMERA_POSITION_WORLD.x,0.,CAMERA_POSITION_WORLD.z);
	opacity = smoothstep(.02,1.3,p.y)*smoothstep(0.,2.,-p.z)*smoothstep(0.,3.,15.5+p.z);
	VERTEX = center+p+(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y)*INSTANCE_CUSTOM.w;
}
void fragment(){
	ALBEDO = tint;
	ALPHA = .74*opacity*(1.-smoothstep(.1,.5,length(UV-.5)));
}
