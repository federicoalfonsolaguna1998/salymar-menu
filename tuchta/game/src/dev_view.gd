extends Node3D
# herramienta: captura vistas. uso: godot --path . res://src/dev_view.tscn -- hora lluvia x,y,z tx,ty,tz salida.png ...
func _ready():
	var a:=OS.get_cmdline_user_args(); Game.cfg.q=2; Game.cfg.scale=1.0; var w=World.new(); w.hour=float(a[0]); w.day_speed=0; w._wet=float(a[1]); w.rain=float(a[1]); w.rain_t=w.rain; if w.rain>0: w.cloud=.95; w.cloud_t=.95
	w.wx_timer=1e9; add_child(w); var c:=Camera3D.new(); c.far=2200; c.fov=65; add_child(c); c.current=true; w.sky_t=0
	for k in range(2,a.size(),3):
		var p:=v(a[k]); w.focus=p; c.look_at_from_position(p,v(a[k+1])); var t:=0
		RenderingServer.render_loop_enabled=false
		while (!w.ready_around(p) or t<14 or w.loading.size()>0) and t<900: await get_tree().process_frame; OS.delay_msec(8); t+=1
		print('bloques ',w.blocks.size(),' cargando ',w.loading.size(),' t ',t);RenderingServer.render_loop_enabled=true; w.sky_t=0; w._lt=0
		for i in 3: await get_tree().process_frame
		get_viewport().msaa_3d=0; var t0:=Time.get_ticks_msec(); await RenderingServer.frame_post_draw; print('frame ms ',Time.get_ticks_msec()-t0); get_viewport().get_texture().get_image().save_png(a[k+2]); print(a[k+2]," draw=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," prim=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
func v(s:String)->Vector3: var f:=s.split_floats(","); return Vector3(f[0],f[1],f[2])
