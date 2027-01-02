shader_type spatial;
uniform sampler2D gr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D di : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ro : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
global uniform float wet;
varying vec3 wp; varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; wn=NORMAL; }
void fragment(){
	float n=texture(nz,wp.xz*.004).r; float n2=texture(nz,wp.xz*.03).r;
	vec3 g=texture(gr,wp.xz*.05).rgb*mix(vec3(.55,.75,.32),vec3(.95,.95,.55),n); g=mix(g,g*vec3(.45,.68,.35),smoothstep(5.,40.,wp.y));
	vec3 d=texture(di,wp.xz*.09).rgb*vec3(1.0,.86,.7); vec3 r=texture(ro,wp.xz*.03+wp.y*.03).rgb*vec3(.95,.9,.8);
	float sl=1.-wn.y; vec3 c=mix(g,d,max(COLOR.r,smoothstep(.55,.75,n2)*.6)); c=mix(c,r,smoothstep(.25,.45,sl));
	ALBEDO=c*mix(1.,.7,wet); ROUGHNESS=mix(.95,.6,wet); SPECULAR=.2;
}
