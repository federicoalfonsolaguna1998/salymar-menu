shader_type spatial;
uniform sampler2D ad : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D an : filter_linear_mipmap, repeat_enable;
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
global uniform float wet;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float band(float x,float c,float w){ float d=fwidth(x); return 1.-smoothstep(w-d,w+d,abs(x-c)); }
void fragment(){
	vec3 a=texture(ad,wp.xz*.22).rgb; float n1=texture(nz,wp.xz*.011).r; float n2=texture(nz,wp.xz*.07+.3).r;
	a*=mix(.55,.95,n1)*mix(.85,1.1,n2);
	float hw=COLOR.r*16.; float kind=COLOR.g; float u=UV.x; float v=UV.y; float e=UV2.y;
	float wear=.55+.45*smoothstep(.3,.6,n2);
	float line=0.; vec3 lc=vec3(.85);
	if(kind>.2){
		float inseg=step(4.6,e);
		float dash=step(.5,fract(v/7.));
		if(kind>.8){ line=max(band(u,.16,.06),band(u,-.16,.06))*inseg; lc=vec3(.9,.62,.08); float l2=max(band(u,3.5,.06),band(u,-3.5,.06))*dash*inseg; if(l2>line){line=l2;lc=vec3(.9);} }
		else { line=band(u,0.,.06)*dash*inseg; lc=vec3(.9,.62,.08); }
		float ed=band(abs(u),hw-.25,.05)*inseg; if(ed>line){line=ed;lc=vec3(.9);}
		float zeb=step(.5,fract(u/1.1+.25))*step(.9,e)*step(e,3.4)*step(abs(u),hw-.4); if(zeb>line){line=zeb;lc=vec3(.92);}
		float stop=step(3.9,e)*step(e,4.35)*step(abs(u),hw-.3); if(stop>line){line=stop;lc=vec3(.92);}
		a*=mix(1.,.86,smoothstep(1.0,.2,abs(abs(u)-1.75))*.7);
	}
	a=mix(a,lc*.72,line*wear);
	float pud=wet*smoothstep(.52,.60,n1*.65+n2*.35);
	ALBEDO=a*mix(1.,.55,wet)*mix(1.,.5,pud); ROUGHNESS=mix(mix(.93,.42,wet),.03,pud); SPECULAR=mix(.4,.7,pud);
	NORMAL_MAP=texture(an,wp.xz*.22).xyz; NORMAL_MAP_DEPTH=mix(.8,0.,pud);
}
