extends Node3D
func _ready():
	var cfg=[["Idle_Loop","pistola",0,0],["Walk_Loop","pistola",1,0],["Jog_Fwd_Loop","rifle",0,0],["Idle_Loop","rifle",1,.35],["Crouch_Idle_Loop","sub",1,0],["Crouch_Fwd_Loop","escopeta",0,0],["Idle_Loop","largo",1,-.4],["Driving_Loop","",0,0],["Death01","",0,0],["Idle_Loop","punos",0,0]]
	var ch=["hero_0","hero_1","en1","en2","pol1","hero_3","boss","f1","m3","f4"]
	var rs=[]
	for i in cfg.size():
		var r=Rig.make(ch[i],true); add_child(r); r.position=Vector3((i%5)*1.5-3,0,int(i/5)*2.6); r.rotation.y=-2.5; r.play(cfg[i][0]); r.set_gun(cfg[i][1]); r.ik.aim_t=cfg[i][2]; r.ik.pitch=cfg[i][3]; rs.append(r)
		if i==7: var st=Node3D.new(); r.add_child(st); st.position=Vector3(0,.95,-.42); st.rotation.x=.9; r.ik.wheel=st
	rs[9].act("Punch_Cross")
	var c=Camera3D.new(); add_child(c); c.fov=42; c.look_at_from_position(Vector3(0,2.9,9.5),Vector3(0,.75,1.2)); c.current=true
	var l=DirectionalLight3D.new(); add_child(l); l.look_at_from_position(Vector3(2,4,3),Vector3.ZERO); l.shadow_enabled=true
	var e=WorldEnvironment.new(); e.environment=Environment.new(); e.environment.background_mode=1; e.environment.background_color=Color(.6,.6,.65); e.environment.ambient_light_source=2; e.environment.ambient_light_color=Color(.7,.7,.75); add_child(e)
	var p=MeshInstance3D.new(); p.mesh=PlaneMesh.new(); p.mesh.size=Vector2(20,20); add_child(p)
	RenderingServer.render_loop_enabled=false
	for i in 26: await get_tree().process_frame; OS.delay_msec(16)
	RenderingServer.render_loop_enabled=true
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/296689775840/scratchpad/rig.png"); get_tree().quit()
