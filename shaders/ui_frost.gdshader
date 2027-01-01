shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 bounds;
void fragment() {
	vec2 q = abs(UV-0.5)*bounds.xy - 0.5*bounds.xy + bounds.z;
	float sd = min(max(q.x,q.y),0.0)+length(max(q,vec2(0.0)))-bounds.z;
	vec2 d = SCREEN_PIXEL_SIZE*3.4;
	vec2 p = SCREEN_UV + (UV-0.5)*d*smoothstep(-9.,0.,sd);
	vec3 sum = texture(frame,p).rgb*4.0;
	sum += 2.0*(texture(frame,p+d*vec2(1,0)).rgb+texture(frame,p-d*vec2(1,0)).rgb
			+texture(frame,p+d*vec2(0,1)).rgb+texture(frame,p-d*vec2(0,1)).rgb);
	sum += texture(frame,p+d).rgb+texture(frame,p-d).rgb+
		texture(frame,p+vec2(d.x,-d.y)).rgb+texture(frame,p-vec2(d.x,-d.y)).rgb;
	COLOR = vec4(sum*0.0625+0.052*(1.0-UV.y),1.-smoothstep(-2.,0.,sd));
}
