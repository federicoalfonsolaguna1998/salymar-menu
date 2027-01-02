shader_type spatial;
render_mode diffuse_burley;
// PBR por capas: ta = color + mascara de vidrio, tn = normal, tr = oclusion / rugosidad / metal
uniform sampler2DArray ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tn : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tr : filter_linear_mipmap, repeat_enable;
uniform bool hq = true; // calidad baja: sin mapa ORM ni manchas
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
global uniform float night;
global uniform float wet;
varying flat float layer;
varying flat float seed;
varying vec3 wn;
varying vec3 wp;
void vertex(){ layer=UV2.x; seed=UV2.y; wn=NORMAL; wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float h(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	vec3 c3=vec3(UV,layer);
	vec4 a=texture(ta,c3); vec3 o=vec3(1.,.8,0.); if(hq) o=texture(tr,c3).rgb; else o.g=mix(.8,.1,a.a);
	o.r=mix(.5,1.,o.r); float g=a.a; float up=step(.7,wn.y); float wall=1.-abs(wn.y);
	// manchas grandes (rompen la repeticion), escurrimientos y mugre junto al suelo
	float m1=texture(nz,vec2(wp.x+wp.z,wp.y)*.021+wp.xz*up*.017).r;
	float m2=hq?texture(nz,vec2((wp.x+wp.z)*.19,wp.y*.018)).r:.5;
	float foot=wall*smoothstep(1.3,0.,wp.y-m1*.7);
	float grime=(1.-g)*clamp(foot*.32+wall*smoothstep(.5,.75,m2)*.2+smoothstep(.55,.8,m1)*.16,0.,.6);
	vec3 alb=a.rgb*pow(COLOR.rgb,vec3(.74))*mix(.9,1.1,m1);
	alb=mix(alb,alb*vec3(.50,.45,.39),grime);
	float pw=up*wet*(1.-g); float rough=clamp(o.g+grime*.15,.04,1.); rough=mix(rough,max(rough,.68),up*(1.-g));
	float pud=pw*smoothstep(.5,.62,m1);
	rough=mix(mix(rough,rough*.42,max(pw,wall*wet*.35*(1.-g))),.05,pud);
	ALBEDO=alb*mix(1.,.66,pw)*mix(1.,o.r,.2);
	ROUGHNESS=rough; METALLIC=o.b*(1.-grime)*.25; SPECULAR=mix(mix(.45,.3,up*(1.-wet)),.9,g);
	AO=o.r; AO_LIGHT_AFFECT=.3;
	NORMAL_MAP=texture(tn,c3).xyz; NORMAL_MAP_DEPTH=mix(1.25,.05,pud);
	float r=h(floor(UV+vec2(seed*7.3,seed*3.1))+seed);
	float store=step(11.5,layer)*step(layer,12.5);
	float lit=step(1.0-.42*night-store*.5*night,r)*step(.05,night);
	EMISSION=g*lit*(a.rgb*mix(vec3(1.0,.72,.38),vec3(.9,.95,1.0),store)*1.6+mix(vec3(.55,.36,.14),vec3(.25),store))*night*1.3;
}
