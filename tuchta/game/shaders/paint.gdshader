shader_type spatial;
uniform vec4 col : source_color = vec4(.5,.05,.05,1.);
uniform float metal = .35;
uniform float dirt = .25;
uniform float damage = 0.0;
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
varying vec3 vp;
void vertex(){ vp=VERTEX; if(damage>0.){ vec3 q=VERTEX*3.1; float n=sin(q.x*2.3+q.z*1.7)*sin(q.y*3.1-q.z*2.9)*cos(q.x*1.3+q.y); float ends=smoothstep(.6,2.2,abs(VERTEX.z)); VERTEX-=NORMAL*max(0.,n)*.16*damage*(.35+ends); } }
void fragment(){
	float n=texture(nz,vp.xz*.35+vp.y*.5).r; float low=smoothstep(.9,.25,vp.y);
	float d=clamp(low*dirt*(.5+n)+damage*smoothstep(.45,.75,n)*.7,0.,.85);
	ALBEDO=mix(col.rgb,mix(vec3(.32,.26,.19),vec3(.09),damage*.6),d); METALLIC=metal*(1.-d); ROUGHNESS=mix(.2,.85,d); SPECULAR=.65;
	float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.); ALBEDO+=f*.06;
}
