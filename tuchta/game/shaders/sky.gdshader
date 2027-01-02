shader_type sky;
uniform vec3 sun_dir=vec3(0.,1.,0.);
uniform vec3 top : source_color; uniform vec3 hor : source_color; uniform vec3 suncol : source_color;
uniform float cloud=.4; uniform float nightf=0.; uniform sampler2D nz : filter_linear, repeat_enable;
global uniform float cloud_off;
float h(vec3 p){ return fract(sin(dot(p,vec3(12.98,78.23,37.7)))*43758.5); }
void sky(){
	vec3 d=EYEDIR; float y=max(d.y,0.); vec3 c=mix(hor,top,pow(y,.48));
	float s=max(dot(d,sun_dir),0.); c+=suncol*(pow(s,900.)*18.+pow(s,24.)*.35+pow(s,5.)*.12)*(1.-nightf);
	if(nightf>.1 && !AT_CUBEMAP_PASS && !AT_HALF_RES_PASS){ vec3 q=floor(d*260.); float st=step(.9975,h(q))*smoothstep(.02,.3,d.y); c+=st*nightf*.7*h(q+3.); float m=dot(d,normalize(vec3(-.4,.6,-.5))); c+=vec3(.95,.95,.85)*smoothstep(.99935,.9995,m)*nightf; }
	if(d.y>.015){ vec2 p=d.xz/(d.y+.12); float o=AT_CUBEMAP_PASS?0.:cloud_off; float n=texture(nz,p*.055+o).r*.6+texture(nz,p*.13+o*1.7).r*.28+texture(nz,p*.37+o*2.3).r*.12;
		float k=smoothstep(.70-cloud*.38,.92-cloud*.30,n)*smoothstep(.015,.16,d.y); float sh=texture(nz,p*.055+o+sun_dir.xz*.02).r; vec3 cc=mix(hor*1.05+suncol*.12,mix(vec3(1.),hor,.25)*max(.12,1.-nightf*.95),clamp(.5+(n-sh)*2.2,0.,1.)); cc*=mix(1.,.55,smoothstep(.7,1.,cloud)); c=mix(c,cc,k*.92); }
	if(d.y<0.) c=mix(hor,hor*.45,min(1.,-d.y*6.));
	COLOR=c;
}
