class_name VMat
## Materiales compartidos de vehiculos/armas (un solo lote por tipo)
static var c:={}
static func get_mat(n:String)->Material:
	if c.has(n): return c[n]
	var m:=StandardMaterial3D.new()
	match n:
		"misc": m.albedo_texture=load("res://veh/pal.png"); m.orm_texture=null; m.metallic=1.0; m.metallic_texture=load("res://veh/pal_orm.png"); m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.roughness=1.0; m.roughness_texture=load("res://veh/pal_orm.png"); m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		"glass": m.albedo_color=Color(.05,.07,.08,.52); m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness=.04; m.metallic=.5; m.metallic_specular=.9; m.cull_mode=BaseMaterial3D.CULL_DISABLED
		"lf": m.albedo_color=Color(.95,.95,.92); m.roughness=.1; m.emission_enabled=true; m.emission=Color(1,.96,.85); m.emission_energy_multiplier=.25
		"lf_on": m.albedo_color=Color(1,1,.95); m.emission_enabled=true; m.emission=Color(1,.95,.8); m.emission_energy_multiplier=3.5
		"lr": m.albedo_color=Color(.45,.02,.02); m.roughness=.15; m.emission_enabled=true; m.emission=Color(1,.05,.03); m.emission_energy_multiplier=.08
		"lr_on": m.albedo_color=Color(.7,.02,.02); m.emission_enabled=true; m.emission=Color(1,.05,.03); m.emission_energy_multiplier=.9
		"lr_brake": m.albedo_color=Color(1,.05,.03); m.emission_enabled=true; m.emission=Color(1,.08,.04); m.emission_energy_multiplier=3.5
		"decal": m.albedo_texture=load("res://tex/plate.png"); m.roughness=.5
		"decal_truck": m.albedo_texture=load("res://tex/truckad.png"); m.roughness=.5
		"paint": return paint(Color(.6,.6,.6))
	c[n]=m; return m
static func paint(col:Color,metal:=.35,dirt:=.22)->ShaderMaterial:
	var k:="p%s%.1f"%[col.to_html(),metal]
	if c.has(k): return c[k]
	var m:=ShaderMaterial.new(); m.shader=load("res://shaders/paint.gdshader"); m.set_shader_parameter("col",col); m.set_shader_parameter("metal",metal); m.set_shader_parameter("dirt",dirt); m.set_shader_parameter("nz",Game.world.noise); c[k]=m; return m
