shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
global uniform float night;
void fragment(){ vec3 c=texture(tex,UV).rgb; ALBEDO=c; ROUGHNESS=.5; EMISSION=c*night*COLOR.r*1.1; }
