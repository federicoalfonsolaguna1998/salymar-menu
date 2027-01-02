shader_type spatial;
render_mode diffuse_burley;
uniform sampler2DArray ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tn : filter_linear_mipmap, repeat_enable;
global uniform float night;
global uniform float wet;
varying flat float layer;
varying flat float seed;
varying vec3 wn;
void vertex(){ layer=UV2.x; seed=UV2.y; wn=NORMAL; }
float h(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	vec4 a=texture(ta,vec3(UV,layer));
	float g=a.a; ALBEDO=a.rgb*pow(COLOR.rgb,vec3(.74));
	vec3 n=texture(tn,vec3(UV,layer)).xyz;
	NORMAL_MAP=n; NORMAL_MAP_DEPTH=1.0;
	float up=step(.7,wn.y);
	ROUGHNESS=mix(mix(.9,.35,up*wet),.06,g); METALLIC=g*.35; SPECULAR=mix(.35,.8,g);
	ALBEDO*=mix(1.0,.72,up*wet*(1.-g));
	float r=h(floor(UV+vec2(seed*7.3,seed*3.1))+seed);
	float store=step(11.5,layer)*step(layer,12.5);
	float lit=step(1.0-.42*night-store*.5*night,r)*step(.05,night);
	EMISSION=g*lit*(a.rgb*mix(vec3(1.0,.72,.38),vec3(.9,.95,1.0),store)*1.6+mix(vec3(.55,.36,.14),vec3(.25),store))*night*1.3;
}
