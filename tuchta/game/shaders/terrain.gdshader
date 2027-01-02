shader_type spatial;
// PBR: capas 1 pasto, 2 tierra, 3 roca (ga color, gn normal, go oclusion/rugosidad)
uniform sampler2DArray ga : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray gn : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray go : filter_linear_mipmap, repeat_enable;
uniform bool hq = true;
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
global uniform float wet;
varying vec3 wp; varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; wn=NORMAL; TANGENT=normalize(vec3(1.,0.,0.)-NORMAL*NORMAL.x); BINORMAL=normalize(cross(NORMAL,TANGENT)); }
void fragment(){
	float n=texture(nz,wp.xz*.004).r; float n2=texture(nz,wp.xz*.03).r;
	vec3 ug=vec3(wp.xz*.05,1.); vec3 ud=vec3(wp.xz*.09,2.); vec3 ur=vec3(wp.xz*.03+wp.y*.03,3.);
	vec3 g=texture(ga,ug).rgb*mix(vec3(.34,.47,.17),vec3(.66,.68,.30),n); g=mix(g,g*vec3(.45,.68,.35),smoothstep(5.,40.,wp.y));
	vec3 d=texture(ga,ud).rgb*vec3(1.0,.86,.7); vec3 r=texture(ga,ur).rgb*vec3(.95,.9,.8);
	float kd=max(COLOR.r,smoothstep(.55,.75,n2)*.6); float kr=smoothstep(.25,.45,1.-wn.y);
	vec3 c=mix(mix(g,d,kd),r,kr);
	vec3 o=vec3(1.,.9,0.);
	if(hq){ o=mix(mix(texture(go,ug).rgb,texture(go,ud).rgb,kd),texture(go,ur).rgb,kr);
	NORMAL_MAP=mix(mix(texture(gn,ug).xyz,texture(gn,ud).xyz,kd),texture(gn,ur).xyz,kr); NORMAL_MAP_DEPTH=1.5; }
	ALBEDO=c*mix(.75,1.,o.r)*mix(1.,.7,wet); ROUGHNESS=mix(max(o.g,.7),.5,wet); SPECULAR=.3; AO=o.r; AO_LIGHT_AFFECT=.35;
}
