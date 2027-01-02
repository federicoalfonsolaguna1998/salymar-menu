extends Node
## Estado global, ajustes y guardado.
signal toast(t:String,c:Color)
const SAVE:="user://tuchta.save"
var world; var player; var hud; var traffic; var police; var missions; var crowd; var cam; var fx; var main
var cfg:={"q":1,"sens":1.0,"aim_sens":0.6,"inv":false,"vol":0.9,"music":0.7,"fps60":false,"scale":0.0,"hud":1.0,"assist":true,"fps":false,"aimtog":true,"arrows":false}
var data:={}
var started:=false
var fps_avg:=30.0
var dyn:=1.0
func defaults()->Dictionary: return {"money":350,"mission":0,"side":0,"outfit":0,"outfits":[0],"weapons":{"punos":0,"pistola":14,"sub":30,"escopeta":6},"ammo":{"pistola":56,"sub":120,"escopeta":24,"rifle":0,"largo":0},"hour":9.0,"kills":0,"armor":60.0,"garage":"","stats":{"autos":0,"km":0.0},"respect":0}
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	data=defaults(); load_all(); apply_engine()
func load_all():
	var c:=ConfigFile.new()
	if c.load("user://ajustes.cfg")==OK: for k in cfg: cfg[k]=c.get_value("a",k,cfg[k])
	else: autodetect()
	if FileAccess.file_exists(SAVE):
		var f:=FileAccess.open(SAVE,FileAccess.READ); var d=f.get_var()
		if d is Dictionary: data.merge(d,true)
func has_save()->bool: return FileAccess.file_exists(SAVE)
func store_cfg():
	var c:=ConfigFile.new()
	for k in cfg: c.set_value("a",k,cfg[k])
	c.save("user://ajustes.cfg")
func save_game():
	if world: data.hour=world.hour
	var f:=FileAccess.open(SAVE,FileAccess.WRITE)
	if f: f.store_var(data)
func wipe(): data=defaults(); if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
func autodetect(): # primera ejecución: estima gama por memoria y nucleos
	var mem:=int(OS.get_memory_info().get("physical",4000000000)/1000000); var n:=OS.get_processor_count()
	cfg.q=0 if mem<3600 or n<6 else (2 if mem>7400 and n>=8 else 1); cfg.fps60=cfg.q==2
func apply_engine():
	Engine.max_fps=60 if cfg.fps60 else 30
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(cfg.vol,.001)))
func q(a,b,c): return [a,b,c][cfg.q]
func _process(dt):
	if dt>0: fps_avg=lerpf(fps_avg,1.0/dt,.03)
	# resolución dinámica
	var vp:=get_viewport(); var base:float=[.62,.78,1.0][cfg.q]; var tgt:=(60.0 if cfg.fps60 else 30.0)
	if cfg.scale>0.0: dyn=cfg.scale/base
	elif started and Engine.get_process_frames()%45==0:
		if fps_avg<tgt*.88: dyn=maxf(.65,dyn-.05)
		elif fps_avg>tgt*.97: dyn=minf(1.0,dyn+.02)
	vp.scaling_3d_scale=clampf(base*dyn,.4,1.0)
func money(n:int,why:=""):
	data.money=maxi(0,data.money+n); toast.emit(("+" if n>=0 else "-")+"$%d %s"%[absi(n),why],Color("7bd88f") if n>=0 else Color("ff7b72"))
func say(t:String,c:=Color.WHITE): toast.emit(t,c)
func _notification(w):
	if w in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_GO_BACK_REQUEST] and started: save_game(); if hud: hud.open_pause()
