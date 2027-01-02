shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying float sway;
void vertex(){ vec3 w=(MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz; float t=TIME*1.3+w.x*.3+w.z*.2; sway=COLOR.a; VERTEX.xz+=vec2(sin(t+VERTEX.y),cos(t*.8+VERTEX.x))*.05*COLOR.a; }
void fragment(){ vec4 a=texture(tex,UV); ALBEDO=a.rgb*COLOR.rgb*vec3(.80,.74,.72); if(COLOR.a>.02 && a.a<.38) discard; ROUGHNESS=.85; SPECULAR=.15; if(!FRONT_FACING) NORMAL=-NORMAL; BACKLIGHT=vec3(.10,.14,.04)*COLOR.a; }
