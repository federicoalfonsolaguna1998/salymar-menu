extends SceneTree
## Hornea la ciudad: godot --path game -s src/build_city.gd  (herramienta de desarrollo, no se exporta)
class MB:
	var v:=PackedVector3Array(); var n:=PackedVector3Array(); var t:=PackedFloat32Array(); var uv:=PackedVector2Array(); var uv2:=PackedVector2Array(); var c:=PackedColorArray(); var ix:=PackedInt32Array()
	func quad(o:Vector3,u:Vector3,w:Vector3,layer:float,tint:Color,tile:float=3.0,rep:=Vector2.ZERO,sd:float=0.0,rect:=Rect2()):
		var b:=v.size(); var nn:=u.cross(w).normalized(); var tt:=u.normalized()
		for q in [o,o+u,o+u+w,o+w]: v.push_back(q); n.push_back(nn); t.append_array([tt.x,tt.y,tt.z,1.0]); uv2.push_back(Vector2(layer,sd)); c.push_back(tint)
		if rect.has_area(): uv.append_array([Vector2(rect.position.x,rect.end.y),rect.end,Vector2(rect.end.x,rect.position.y),rect.position])
		else:
			var r:=rep if rep!=Vector2.ZERO else Vector2(u.length(),w.length())/tile
			uv.append_array([Vector2(0,r.y),r,Vector2(r.x,0),Vector2(0,0)])
		ix.append_array([b,b+2,b+1,b,b+3,b+2])
	func tri(a:Vector3,b_:Vector3,d:Vector3,layer:float,tint:Color,tile:=3.0):
		var b:=v.size(); var nn:=(b_-a).cross(d-a).normalized(); var tt:=(b_-a).normalized()
		for q in [a,b_,d]: v.push_back(q); n.push_back(nn); t.append_array([tt.x,tt.y,tt.z,1.0]); uv2.push_back(Vector2(layer,0)); c.push_back(tint); uv.push_back(Vector2((q-a).dot(tt),-(q-a).dot(nn.cross(tt)))/tile)
		ix.append_array([b,b+2,b+1])
	func box(ce:Vector3,h:Vector3,layer:float,tint:Color,yaw:float=0.0,tile:float=3.0,bottom:=false,top_l:float=-1.0,top_t:=Color.WHITE):
		var B:=Basis(Vector3.UP,yaw); var X:=B.x*h.x; var Y:=Vector3(0,h.y,0); var Z:=B.z*h.z
		quad(ce-X-Y+Z,2*X,2*Y,layer,tint,tile); quad(ce+X-Y-Z,-2*X,2*Y,layer,tint,tile); quad(ce+X-Y+Z,-2*Z,2*Y,layer,tint,tile); quad(ce-X-Y-Z,2*Z,2*Y,layer,tint,tile)
		quad(ce-X+Y+Z,2*X,-2*Z,layer if top_l<0 else top_l,tint if top_l<0 else top_t,tile)
		if bottom: quad(ce-X-Y-Z,2*X,2*Z,layer,tint,tile)
	func cyl(ce:Vector3,r0:float,r1:float,h:float,layer:float,tint:Color,k:=10,cap:=true,tile:=3.0):
		for i in k:
			var a:=TAU*i/k; var b:=TAU*(i+1)/k; var p0:=ce+Vector3(sin(a)*r0,0,cos(a)*r0); var p1:=ce+Vector3(sin(b)*r0,0,cos(b)*r0); var q0:=ce+Vector3(sin(a)*r1,h,cos(a)*r1); var q1:=ce+Vector3(sin(b)*r1,h,cos(b)*r1)
			var bi:=v.size(); quad(p0,p1-p0,q0-p0,layer,tint,tile); v[bi+2]=q1; v[bi+3]=q0
			var sl:=(r0-r1)/maxf(h,.01); var na:=Vector3(sin(a),sl,cos(a)).normalized(); var nb:=Vector3(sin(b),sl,cos(b)).normalized(); n[bi]=na;n[bi+3]=na;n[bi+1]=nb;n[bi+2]=nb
			if cap and r1>.02: tri(ce+Vector3(0,h,0),q0,q1,layer,tint)
	func dome(ce:Vector3,r:float,hh:float,layer:float,tint:Color,k:=14):
		for j in 5: cyl(ce+Vector3(0,sin(j*PI/10)*hh,0),cos(j*PI/10)*r,cos((j+1)*PI/10)*r,(sin((j+1)*PI/10)-sin(j*PI/10))*hh,layer,tint,k,false)
	func add_to(m:ArrayMesh,name:String):
		if v.is_empty(): return
		var a:=[]; a.resize(Mesh.ARRAY_MAX); a[0]=v;a[1]=n;a[2]=t;a[3]=c;a[4]=uv;a[5]=uv2;a[12]=ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a); m.surface_set_name(m.get_surface_count()-1,name)
var R:=RandomNumberGenerator.new()
var m:MB; var sg:MB; var fm:MB; var fs:MB; var D:BlockData; var O:Vector3
const PAL:=["e9c46a","d9775f","6fb7b0","e8a9a0","f3e9d2","f6f4ee","8fb3d9","c95f4a","b7d3a8","f0b36b","d8c4a2","a7c6c0","efe0b0","d48fa8","c9d6df","bd6b4f"]
var shop_names:Array
var farset:=BlockData.new()
func col(h:String)->Color: return Color(h).srgb_to_linear()
func g(x:float)->Color: return Color(x,x,x).srgb_to_linear()
func solid(c:Vector3,h:Vector3,yaw:=0.0): D.boxes.append_array([c.x,c.y,c.z,h.x,h.y,h.z,yaw])
func prop(n:String,p:Vector3,yaw:=0.0,s:=1.0):
	if !D.props.has(n): D.props[n]=[]
	D.props[n].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*s),p))
func tree(k:String,p:Vector3,s:=1.0):
	if !D.trees.has(k): D.trees[k]=[]
	D.trees[k].append(Transform3D(Basis(Vector3.UP,R.randf()*TAU).scaled(Vector3(s,s*R.randf_range(.9,1.12),s)),p)); solid(p+Vector3(0,1.5,0),Vector3(.18,1.5,.18))
func occ(c:Vector3,h:Vector3):
	var b:=D.occ_v.size()
	for y in [-1,1]: 
		for q in [[-1,-1],[1,-1],[1,1],[-1,1]]: D.occ_v.push_back(c+Vector3(q[0]*h.x,y*h.y,q[1]*h.z)*.96)
	for f in [[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,6,7]]: D.occ_i.append_array([b+f[0],b+f[1],b+f[2],b+f[0],b+f[2],b+f[3]])
func cellr(i:int)->Rect2: return Rect2((i%4)/4.0+.001,int(i/4)/16.0+.0008,.25-.002,1/16.0-.0016)
func letrero(o:Vector3,u:Vector3,h:float,idx:int,lit:=1.0,th:=.10):
	var nn:=u.cross(Vector3.UP).normalized(); var up:=Vector3(0,h,0)
	sg.quad(o+nn*th,u,up,0,Color(lit,0,0),1,Vector2.ZERO,0,cellr(idx)); fs.quad(o+nn*th,u,up,0,Color(lit,0,0),1,Vector2.ZERO,0,cellr(idx))
	var d:=g(.25); m.quad(o,nn*th,up,15,d); m.quad(o+u+nn*th,-nn*th,up,15,d); m.quad(o+up+nn*th,u,-nn*th,15,d); m.quad(o,u,nn*th,15,d)
func rect_sign(o:Vector3,u:Vector3,h:float,r:Rect2,lit:=.8): sg.quad(o,u,Vector3(0,h,0),0,Color(lit,0,0),1,Vector2.ZERO,0,r)
func win(o:Vector3,u:Vector3,w:float,h:float,layer:int,fr:Color,frame:=true):
	var nn:=u.cross(Vector3.UP); var s:=R.randf()
	m.quad(o+nn*.03,u*w,Vector3(0,h,0),layer,Color.WHITE,1,Vector2(1,1),s); fm.quad(o+nn*.06,u*w,Vector3(0,h,0),layer,Color.WHITE,1,Vector2(1,1),s)
	if frame:
		for q in [[-.12,w+.24,-.14,.12,.16],[-.12,w+.24,h,.12,.10]]:
			var a=o+u*q[0]+Vector3(0,q[2],0); var L:float=q[1]; var dd:float=q[4]; var up:=Vector3(0,q[3],0)
			m.quad(a+nn*dd,u*L,up,0,fr); m.quad(a+up+nn*dd,u*L,-nn*dd,0,fr); m.quad(a,u*L,nn*dd,0,fr*.7); m.quad(a,nn*dd,up,0,fr); m.quad(a+u*L+nn*dd,-nn*dd,up,0,fr)
func face(o:Vector3,u:Vector3,w:float,floors:int,fh:float,tint:Color,trim:Color,kind:String,signidx:int):
	# o: esquina inferior izquierda vista desde la calle, u: derecha
	var nn:=u.cross(Vector3.UP); var n_u:=maxi(1,int(round(w/3.3))); var uw:=w/n_u; var gh:=3.4
	m.quad(o+nn*.025,u*w,Vector3(0,.9,0),0,trim); fm.quad(o+nn*.05,u*w,Vector3(0,.9,0),0,trim)
	var shopstyle:=R.randi()%3; var door_at:=R.randi()%n_u
	for k in n_u:
		var p:=o+u*(uw*k)
		if kind=="shop":
			if k==door_at or shopstyle==0: 
				m.quad(p+u*.25+nn*.03,u*(uw-.5),Vector3(0,2.65,0),12,Color.WHITE,1,Vector2(1,1),R.randf()); fm.quad(p+u*.25+nn*.06,u*(uw-.5),Vector3(0,2.65,0),12,Color.WHITE,1,Vector2(1,1),R.randf())
			else:
				var sc:=col(PAL[R.randi()%PAL.size()]).lerp(g(.6),.5) if R.randf()<.6 else g(.62)
				m.quad(p+u*.2+nn*.03,u*(uw-.4),Vector3(0,2.7,0),8,sc,2.0); fm.quad(p+u*.2+nn*.06,u*(uw-.4),Vector3(0,2.7,0),8,sc,2.0)
			m.box(p+Vector3(0,1.7,0)+nn*.06,Vector3(.11,1.7,.11),0,trim,atan2(-u.z,u.x))
		else:
			if k==door_at: var dc:=col(["6b3f22","2f3e46","7a1f1f","3a5a40","e8e8e8"][R.randi()%5]); m.quad(p+u*(uw*.5-.55)+nn*.03,u*1.1,Vector3(0,2.3,0),7,dc,1,Vector2(1,1)); fm.quad(p+u*(uw*.5-.55)+nn*.06,u*1.1,Vector3(0,2.3,0),7,dc,1,Vector2(1,1)); m.box(p+u*(uw*.5)+Vector3(0,2.5,0)+nn*.35,Vector3(.8,.05,.35),0,trim,atan2(-u.z,u.x),3,true)
			elif R.randf()<.35 and uw>2.8: var gc:=g(R.randf_range(.25,.8)); m.quad(p+u*.25+nn*.03,u*(uw-.5),Vector3(0,2.5,0),8,gc,2.2); fm.quad(p+u*.25+nn*.06,u*(uw-.5),Vector3(0,2.5,0),8,gc,2.2)
			else: win(p+u*(uw*.5-.7)+Vector3(0,1.05,0),u,1.4,1.3,6,trim)
	if kind=="shop":
		var sw:=minf(w*.86,8.0); var sh:=clampf(sw/5.2,.55,.95)
		letrero(o+u*((w-sw)/2)+Vector3(0,2.9,0),u*sw,sh,signidx)
		if R.randf()<.5: # toldo
			var ac:=col(["c92a2a","1864ab","2b8a3e","e8590c","f1f3f5"][R.randi()%5]); var st:=int(w/.6)
			for k in st: 
				var q:=o+u*(w*k/st)+Vector3(0,2.82,0); var cc:=ac if k%2==0 else g(.92); m.quad(q+nn*1.25-Vector3(0,.45,0),u*(w/st),-nn*1.25+Vector3(0,.45,0),15,cc); m.quad(q+u*(w/st),-u*(w/st),nn*1.25-Vector3(0,.45,0),15,cc*.6)
				fm.quad(q+nn*1.25-Vector3(0,.45,0),u*(w/st),-nn*1.25+Vector3(0,.45,0),15,cc) if k==0 else null
	for f in range(1,floors):
		var y:=gh+(f-1)*fh; m.box(o+u*(w*.5)+Vector3(0,y-.02,0)+nn*.05,Vector3(w*.5,.07,.06),0,trim,atan2(-u.z,u.x),3,true)
		var bal:=R.randf()<.35; var wl:=5 if R.randf()<.55 else 6
		for k in n_u:
			var p:=o+u*(uw*k+uw*.5)+Vector3(0,y,0)
			if bal and uw>2.6:
				win(p-u*.75+Vector3(0,.12,0),u,1.5,2.25,5,trim,false); m.box(p+nn*.5+Vector3(0,.0,0),Vector3(uw*.42,.08,.5),0,trim,atan2(-u.z,u.x),3,true)
				m.box(p+nn*.97+Vector3(0,.98,0),Vector3(uw*.42,.03,.03),15,g(.08),atan2(-u.z,u.x))
				for b in 9: m.quad(p+nn*.98+u*(uw*.42*(b/4.0-1)-.012)+Vector3(0,.08,0),u*.024,Vector3(0,.9,0),15,g(.08))
			else: win(p-u*(uw*.3)+Vector3(0,.95,0),u,uw*.6,1.35,wl,trim)
func building(r:Rect2,floors:int,faces:Array,kind:String,tint:Color,ry:=.15):
	# faces: lista de "n","s","e","w" que dan a la calle
	var fh:=3.05; var H:=3.4+(floors-1)*fh; var x0:=r.position.x; var z0:=r.position.y; var x1:=r.end.x; var z1:=r.end.y; var c:=Vector3((x0+x1)/2,0,(z0+z1)/2)
	var trim:=tint.lerp(col("7a3b2e"),.75) if R.randf()<.5 else (tint*.55 if R.randf()<.5 else g(.9)); trim.a=1
	var sidelayer:int=[0,1,2][R.randi()%3]; var sc:=g(.72) if sidelayer>0 else tint*.9; var ph:=.55
	var F:={"s":[Vector3(x0,ry,z1),Vector3.RIGHT,r.size.x],"n":[Vector3(x1,ry,z0),Vector3.LEFT,r.size.x],"e":[Vector3(x1,ry,z1),Vector3.FORWARD,r.size.y],"w":[Vector3(x0,ry,z0),Vector3.BACK,r.size.y]}
	for k in F:
		var f:Array=F[k]; var street:=faces.has(k); var tt:Color=tint if street else sc; var la:int=0 if street else sidelayer
		for q in [m,fm]: q.quad(f[0],f[1]*f[2],Vector3(0,H+ph,0),la,tt,3.0 if la!=2 else 1.6)
		if street:
			face(f[0],f[1],f[2],floors,fh,tint,trim,kind,shop_names.pop_back() if kind=="shop" and !shop_names.is_empty() else R.randi()%48)
			var nn:Vector3=f[1].cross(Vector3.UP); m.box(f[0]+f[1]*f[2]*.5+Vector3(0,H+ph-.06,0)+nn*.08,Vector3(f[2]*.5,.09,.10),0,trim,atan2(-f[1].z,f[1].x),3,true)
		else: m.quad(f[0]+f[1]*f[2]+Vector3(0,H,0)+f[1].cross(Vector3.UP)*-.15,-f[1]*f[2],Vector3(0,ph,0),1,g(.7))
	var rc:=col("a8452f") if R.randf()<.55 else (g(.82) if R.randf()<.5 else g(.5))
	for q in [m,fm]: q.quad(Vector3(x0,ry+H,z1),Vector3(x1-x0,0,0),Vector3(0,0,z0-z1),3,rc,4.0)
	solid(Vector3(c.x,ry+(H+ph)/2,c.z),Vector3((x1-x0)/2,(H+ph)/2,(z1-z0)/2)); occ(Vector3(c.x,ry+H/2,c.z),Vector3((x1-x0)/2,H/2,(z1-z0)/2))
	# azotea mexicana: tinaco, varillas, tanque de gas, tendedero, antena
	var y:=ry+H; var tp:=Vector3(R.randf_range(x0+1.5,x1-1.5),y,R.randf_range(z0+1.5,z1-1.5))
	m.box(tp+Vector3(0,.5,0),Vector3(.7,.5,.7),1,g(.7)); var tc:=g(.05) if R.randf()<.6 else col("cdb89a"); m.cyl(tp+Vector3(0,1,0),.56,.56,1.0,15,tc,10); m.cyl(tp+Vector3(0,2,0),.56,.2,.28,15,tc,10); fm.box(tp+Vector3(0,1.1,0),Vector3(.5,1.1,.5),15,tc)
	if R.randf()<.5: var bw:=Vector3(1.5,1.25,1.7); var bp:=Vector3(R.randf_range(x0+2,x1-2),y+1.25,c.z); m.box(bp,bw,sidelayer,sc,0,3,false,3,rc); fm.box(bp,bw,sidelayer,sc)
	if R.randf()<.5:
		for q in [[x0+.2,z0+.2],[x1-.2,z0+.2],[x0+.2,z1-.2],[x1-.2,z1-.2]]: m.box(Vector3(q[0],y+.8,q[1]),Vector3(.13,.45,.13),1,g(.7)); for b in 3: m.box(Vector3(q[0]+(b-1)*.09,y+1.6,q[1]+(b%2)*.08),Vector3(.012,.5,.012),15,col("6b3a24"))
	if R.randf()<.4:
		for b in 5: m.quad(Vector3(x0+1+b*.75,y+1.0,c.z),Vector3(.55,0,0),Vector3(0,.8,0),0,col(PAL[R.randi()%PAL.size()])); m.quad(Vector3(x0+1.55+b*.75,y+1.0,c.z),Vector3(-.55,0,0),Vector3(0,.8,0),0,col(PAL[R.randi()%PAL.size()]))
		m.box(Vector3(x0+2.8,y+1.82,c.z),Vector3(2.2,.01,.01),15,g(.2))
func slab(r:Rect2,y:float,layer:int,tint:Color,tile:=3.0,far:=true):
	m.quad(Vector3(r.position.x,y,r.end.y),Vector3(r.size.x,0,0),Vector3(0,0,-r.size.y),layer,tint,tile)
	if far: fm.quad(Vector3(r.position.x,y,r.end.y),Vector3(r.size.x,0,0),Vector3(0,0,-r.size.y),layer,tint,tile)
func sidewalk(r:Rect2,lay:=4,tint:=Color.WHITE,inner:=true):
	var y:=.15; slab(r,y,lay,tint if lay!=4 else g(.92),2.4)
	for f in [[Vector3(r.position.x,0,r.end.y),Vector3(r.size.x,0,0)],[Vector3(r.end.x,0,r.position.y),Vector3(-r.size.x,0,0)],[Vector3(r.end.x,0,r.end.y),Vector3(0,0,-r.size.y)],[Vector3(r.position.x,0,r.position.y),Vector3(0,0,r.size.y)]]:
		var L:float=f[1].length(); var u:Vector3=f[1]/L; var nn:=u.cross(Vector3.UP)
		for q in [[0.0,6.0,col("e0b020")],[6.0,L-12.0,g(.66)],[L-6.0,6.0,col("e0b020")]]:
			m.quad(f[0]+u*q[0]+nn*.02-Vector3(0,.01,0),u*q[1],Vector3(0,.165,0),15,q[2]); m.quad(f[0]+u*q[0]+nn*.02+Vector3(0,.155,0),u*q[1],-nn*.17,15,q[2])
func lots(r:Rect2,i:int,j:int,kind:String):
	var s:=CityData.SW; var q:=r.grow(-s); var dep:=minf(q.size.y*.5-4,19.0) if kind!="periferia" else 12.0
	slab(q,.14,4 if kind=="centro" else 11,g(.6) if kind=="centro" else col("9a7b56"),4)
	for side in ["n","s"]:
		var x:=q.position.x; var first:=true
		while x<q.end.x-1:
			var w:=R.randf_range(9,16); if q.end.x-(x+w)<8: w=q.end.x-x
			var last:=x+w>=q.end.x-.1; var z:=q.position.y if side=="n" else q.end.y-dep
			var fc:=[side]; if first: fc.append("w"); 
			if last: fc.append("e")
			lot(Rect2(x,z,w,dep),fc,kind,i,j); x+=w; first=false
	for side in ["w","e"]:
		var z:=q.position.y+dep; var ze:=q.end.y-dep
		while z<ze-1:
			var w:=R.randf_range(8,13); if ze-(z+w)<7: w=ze-z
			var d2:=minf(17.0,q.size.x*.35); lot(Rect2(q.position.x if side=="w" else q.end.x-d2,z,d2,w),[side],kind,i,j); z+=w
	var c:=q.get_center(); for k in 2: tree(["laurel","mango"][k],Vector3(c.x+R.randf_range(-7,7),.14,c.y+R.randf_range(-3,3)),R.randf_range(.9,1.3))
func lot(r:Rect2,fc:Array,kind:String,i:int,j:int):
	var t:=col(PAL[R.randi()%PAL.size()]); var lu:=t.get_luminance(); t=t.lerp(Color(lu,lu,lu),.28).lerp(g(.9),.12); var near:=j==0 or j==-1
	match kind:
		"centro": 
			var fl:=R.randi_range(2,4); if near and R.randf()<.35: fl=R.randi_range(4,7)
			if R.randf()<.05 and fc.size()==1: lotbaldio(r,fc); return
			building(r,fl,fc,"shop" if near or R.randf()<.62 else "house",t)
		"colonia":
			if R.randf()<.08 and fc.size()==1: lotbaldio(r,fc); return
			building(r,R.randi_range(1,3),fc,"shop" if R.randf()<.18 else "house",t)
		_:
			if R.randf()<.38: lotbaldio(r,fc)
			elif R.randf()<.4: building(r,1,fc,"house",g(.75) if R.randf()<.5 else t)
			else: building(r,R.randi_range(1,2),fc,"house",t)
func barda(a:Vector3,b:Vector3,h:float,tint:Color,layer:=1):
	var c:=(a+b)/2; var L:=a.distance_to(b); var yaw:=atan2(-(b-a).z,(b-a).x); m.box(c+Vector3(0,h/2,0),Vector3(L/2,h/2,.1),layer,tint,yaw); fm.box(c+Vector3(0,h/2,0),Vector3(L/2,h/2,.1),layer,tint,yaw); solid(c+Vector3(0,h/2,0),Vector3(L/2,h/2,.1),yaw)
func lotbaldio(r:Rect2,_fc:Array):
	slab(r,.17,11,col("8a6a48"),5); var y:=.15; var p:=[Vector3(r.position.x,y,r.position.y),Vector3(r.end.x,y,r.position.y),Vector3(r.end.x,y,r.end.y),Vector3(r.position.x,y,r.end.y)]
	for k in 4: 
		if R.randf()<.7: barda(p[k],p[(k+1)%4].lerp(p[k],R.randf_range(0,.4)),R.randf_range(1.1,2.2),g(.75))
	tree(["mango","primavera","flamboyan"][R.randi()%3],Vector3(r.get_center().x,y,r.get_center().y),R.randf_range(.8,1.1))
	for k in 3: prop(["cardboard_box_01","Barrel_01","wooden_crate_01"][k],Vector3(R.randf_range(r.position.x+1,r.end.x-1),.17,R.randf_range(r.position.y+1,r.end.y-1)),R.randf()*TAU)
func bench_ring(c:Vector3,rad:float,n:int):
	for k in n: var a:=TAU*k/n+.2; prop("painted_wooden_bench",c+Vector3(sin(a)*rad,0,cos(a)*rad),a+PI,1.15); solid(c+Vector3(sin(a)*rad,.4,cos(a)*rad),Vector3(.65,.4,.3),a)
func kiosk(c:Vector3,roof:Color,R0:=5.0):
	m.cyl(c,R0+.3,R0+.3,.25,10,g(.95),8); m.cyl(c+Vector3(0,.25,0),R0,R0,.85,0,col("f6efe0"),8); m.cyl(c+Vector3(0,1.1,0),R0+.1,R0+.1,.08,11,col("c98f6a"),8); fm.cyl(c,R0,R0,1.1,0,col("f6efe0"),8)
	for k in 8:
		var a:=TAU*k/8; var p:=c+Vector3(sin(a)*(R0-.35),1.1,cos(a)*(R0-.35)); m.cyl(p,.11,.09,3.1,15,g(.95),8); m.cyl(p,.18,.14,.35,15,g(.9),8); solid(p+Vector3(0,1.5,0),Vector3(.1,1.5,.1))
		var b:=TAU*(k+1)/8; var p2:=c+Vector3(sin(b)*(R0-.35),1.1,cos(b)*(R0-.35))
		if k!=0: m.box((p+p2)/2+Vector3(0,.9,0),Vector3((p2-p).length()/2,.04,.04),15,g(.1),atan2(-(p2-p).z,(p2-p).x)); for q in 9: m.box(p.lerp(p2,(q+.5)/9)+Vector3(0,.45,0),Vector3(.015,.45,.015),15,g(.1))
	m.cyl(c+Vector3(0,4.1,0),R0+.7,R0+.7,.3,0,g(.95),8,false); m.cyl(c+Vector3(0,4.4,0),R0+.9,1.3,1.9,13,roof,8); m.cyl(c+Vector3(0,6.3,0),1.0,1.0,.8,0,g(.95),8); m.cyl(c+Vector3(0,7.1,0),1.5,.05,1.1,13,roof,8); fm.cyl(c+Vector3(0,4.1,0),R0+.9,.3,3.4,13,roof,8)
	solid(c+Vector3(0,.55,0),Vector3(R0*.75,.55,R0*.95)); solid(c+Vector3(0,.55,0),Vector3(R0*.95,.55,R0*.72))
	for st in 3: m.box(c+Vector3(0,.15+.0+st*.3-.0,R0+1.0-st*.35),Vector3(1.3,.15+st*.0,.35),10,g(.9)) 
func jardinera(c:Vector3,h:Vector3,tk:String,ts:=1.0):
	m.box(c+Vector3(0,.25,0),Vector3(h.x,.25,h.z),10,g(.95),0,2,false,11,col("5d7a35")); fm.box(c+Vector3(0,.25,0),Vector3(h.x,.25,h.z),10,g(.95),0,2,false,11,col("5d7a35")); solid(c+Vector3(0,.25,0),Vector3(h.x,.25,h.z)); tree(tk,c+Vector3(0,.4,0),ts)
	for k in int(h.x*h.z*1.6)+2: prop("grass",c+Vector3(R.randf_range(-h.x,h.x)*.85,.48,R.randf_range(-h.z,h.z)*.85),R.randf()*TAU,R.randf_range(.6,1.1))
func letters(c:Vector3,yaw:float,s:=1.0):
	var L:={"T":[[0,.9,.5,.12],[0,.4,.13,.4]],"U":[[-.35,.55,.13,.47],[.35,.55,.13,.47],[0,.12,.48,.12]],"C":[[-.35,.5,.13,.5],[.05,.9,.4,.12],[.05,.12,.4,.12]],"H":[[-.35,.5,.13,.5],[.35,.5,.13,.5],[0,.5,.3,.11]],"A":[[-.35,.45,.13,.45],[.35,.45,.13,.45],[0,.9,.48,.12],[0,.45,.3,.1]]}
	var cols:=["e03131","f08c00","ffd43b","2f9e44","1971c2","9c36b5"]; var B:=Basis(Vector3.UP,yaw); var k:=0
	for ch in "TUCHTA":
		for b in L[ch]: for q in [m,fm]: q.box(c+B*(Vector3((k-2.5)*1.25+b[0],b[1]*1.0,0)*s*1.9)+Vector3(0,.3,0),Vector3(b[2],b[3],.16)*s*1.9,15,col(cols[k]),yaw)
		solid(c+B*(Vector3((k-2.5)*1.25,.5,0)*s*1.9)+Vector3(0,.3,0),Vector3(.5,.6,.2)*s*1.9,yaw); k+=1
func parkfill(r:Rect2,kinds:Array,n:int,clear:float):
	var c:=r.get_center(); var t:=0
	while n>0 and t<200:
		t+=1; var p:=Vector2(R.randf_range(r.position.x+4,r.end.x-4),R.randf_range(r.position.y+4,r.end.y-4))
		if p.distance_to(c)<clear: continue
		var ok:=true
		for k in D.trees: for x in D.trees[k]: if Vector2(x.origin.x,x.origin.z).distance_to(p)<7.5: ok=false
		if ok: jardinera(Vector3(p.x,.15,p.y),Vector3(1.5,0,1.5),kinds[R.randi()%kinds.size()],R.randf_range(.9,1.3)); n-=1
func bigbox(c:Vector3,h:Vector3,tint:Color,layer:=0):
	for q in [m,fm]: q.box(c,h,layer,tint,0,3,false,3,g(.75))
	solid(c,h); occ(c,h)
func special(t:String,r:Rect2,i:int,j:int):
	var c2:=r.get_center(); var c:=Vector3(c2.x,.15,c2.y); var q:=r.grow(-CityData.SW)
	match t:
		"parque_central":
			sidewalk(r,11,g(.9)); kiosk(c,col("9c3b26"),4.6); bench_ring(c,9.5,10); bench_ring(c,16,12); parkfill(r,["laurel","flamboyan","laurel","primavera"],15,12); letters(Vector3(c.x,.15,r.end.y-7),0.0,.95)
			for k in 8: var a:=TAU*k/8+.39; prop("farol",c+Vector3(sin(a)*12.5,0,cos(a)*12.5))
			for k in 14: prop("grass",c+Vector3(sin(k)*6.3,0,cos(k)*6.3),k,.8)
		"marimba":
			sidewalk(r,11,col("e6c9a8")); kiosk(c,col("2b6a4d"),5.2); bench_ring(c,9.5,12); bench_ring(c,15,14); parkfill(r,["laurel","laurel","flamboyan","primavera","palma"],17,13)
			for k in 10: var a:=TAU*k/10; prop("farol",c+Vector3(sin(a)*12,0,cos(a)*12))
			for k in 8: prop("plastic_monobloc_chair_01",c+Vector3(sin(k*.8)*7.6,0,cos(k*.8)*7.6),k*.8+PI)
			letrero(Vector3(c.x-4,4.25,c.z+5.75),Vector3(8,0,0),.9,41)
		"parque":
			sidewalk(r,11,col("d8c8a8")); bench_ring(c,7,8); m.cyl(c,3,3,.5,10,g(.95),14); m.cyl(c+Vector3(0,.5,0),.5,.3,1.6,10,g(.95),10); m.cyl(c+Vector3(0,2.1,0),1.2,1.2,.15,10,g(.95),12); solid(c+Vector3(0,.3,0),Vector3(2.4,.3,2.4)); parkfill(r,["mango","flamboyan","laurel","primavera","palma"],16,9)
			for k in 6: prop("farol",c+Vector3(sin(k*TAU/6)*9.5,0,cos(k*TAU/6)*9.5))
		"catedral":
			sidewalk(r,11,g(.95)); cathedral(Vector3(c.x-4,.15,c.z+6)); parkfill(Rect2(q.position,Vector2(q.size.x,12)),["laurel","palma"],6,0)
			for k in 5: prop("farol",Vector3(q.position.x+6+k*15,.15,q.position.y+14))
			building(Rect2(q.end.x-16,q.position.y+22,16,q.size.y-22),3,["n","e","s"],"shop",col("f3e9d2"))
		"palacio":
			sidewalk(r,11,g(.85)); var b:=Vector3(c.x,.15,c.z-8); bigbox(b+Vector3(0,7.5,0),Vector3(30,7.5,15),col("efe3c8"))
			for k in 11:
				var x:=b.x-27.5+k*5.5; for qq in [m,fm]: qq.box(Vector3(x,7.0,b.z+17.5),Vector3(.55,7.0,.55),0,col("fbf5e6"))
				solid(Vector3(x,7,b.z+17.5),Vector3(.55,7,.55))
				for f in 4: if k<10: win(Vector3(x+1.4,.9+f*3.6+.15,b.z+15),Vector3.RIGHT,2.7,2.3,14 if f else 12,g(.9),false)
			for qq in [m,fm]: qq.box(Vector3(b.x,14.6,b.z+16.8),Vector3(30.4,.6,2.2),0,col("c8ab7a"),0,3,true)
			letrero(Vector3(b.x-7,15.3,b.z+18.6),Vector3(14,0,0),2.2,42); flag(Vector3(c.x,.15,r.end.y-9)); parkfill(Rect2(q.position.x,q.end.y-18,q.size.x,18),["palma","palma","laurel"],8,6)
			for k in 10: win(Vector3(b.x+28-k*5.5,4,b.z-15),Vector3.LEFT,2.7,2,5,g(.9)); win(Vector3(b.x+28-k*5.5,9,b.z-15),Vector3.LEFT,2.7,2,5,g(.9))
		"plaza_kristal","plaza_americas":
			var A:=t=="plaza_americas"; sidewalk(r,4); slab(q,.16,3,g(.33),5); var b:=Vector3(c.x,.15,q.position.y+17); bigbox(b+Vector3(0,6,0),Vector3(q.size.x/2-1,6,16),g(.9) if !A else col("e8ddc8"))
			for k in 7: for f in 2: var x:=b.x-28.0+k*8; m.quad(Vector3(x,.3+f*5.4,b.z+16.05),Vector3(7.6,0,0),Vector3(0,5.0,0),14 if f else 12,Color.WHITE,1,Vector2(3,2) if f==0 else Vector2(2,1.4),R.randf()); fm.quad(Vector3(x,.3+f*5.4,b.z+16.1),Vector3(7.6,0,0),Vector3(0,5.0,0),14 if f else 12,Color.WHITE,1,Vector2(3,2),R.randf())
			for qq in [m,fm]: qq.box(b+Vector3(0,7.2,17.5),Vector3(9,5.2,1.6),0,col("1098ad") if !A else col("c92a2a"),0,3,true); qq.box(b+Vector3(0,2.9,20),Vector3(8,.15,3),15,g(.85),0,3,true)
			for s in [-1,1]: m.cyl(b+Vector3(s*7,0,22.3),.2,.2,2.8,15,g(.8)); solid(b+Vector3(s*7,1.4,22.3),Vector3(.2,1.4,.2))
			letrero(b+Vector3(-7.5,8.3,19.1),Vector3(15,0,0),3.2,26 if A else 25); letrero(Vector3(r.end.x-9,6.5,r.end.y-4),Vector3(6,0,0),1.6,26 if A else 25); m.cyl(Vector3(r.end.x-6,.15,r.end.y-4.2),.25,.25,6.5,15,g(.5)); solid(Vector3(r.end.x-6,3,r.end.y-4.2),Vector3(.25,3,.25))
			for k in 17: 
				var x:=q.position.x+8+k*3.6; if x>q.end.x-8: break
				for z in [q.end.y-5.5,q.end.y-16.5]: m.quad(Vector3(x-1.85,.175,z+2.6),Vector3(.1,0,0),Vector3(0,0,-5.2),15,g(.9)); if R.randf()<.45: D.parking.append(Transform3D(Basis(Vector3.UP,0.0 if R.randf()<.5 else PI),Vector3(x,.17,z)))
			for k in 4: tree("palma",Vector3(q.position.x+4+k*(q.size.x-8)/3,.15,q.end.y-.5),1)
			prop("fire_hydrant",Vector3(r.position.x+1,.15,r.end.y-1.2))
		"mercado":
			sidewalk(r,4); slab(q,.17,11,col("b9a98e")); var w:=q.size.x/2-7; var d:=q.size.y/2-8
			for s in [-1,1]: 
				bigbox(c+Vector3(0,2.2,s*d*.55),Vector3(w,2.2,d*.34),col("f0b36b")); letrero(c+Vector3(-6,3.1,s*d*.55+(d*.34)*s+.0),Vector3(12*s,0,0) if s>0 else Vector3(-12,0,0),1.1,24) if s>0 else letrero(c+Vector3(6,3.1,s*d*.55-(d*.34)),Vector3(-12,0,0),1.1,24)
				for k in 9: var x:=c.x-w+2+k*(2*w-4)/9; m.quad(Vector3(x,.17,c.z+s*(d*.55+d*.34)+s*.04) if s>0 else Vector3(x+4,.17,c.z+s*(d*.89)-.04),Vector3(4*s,0,0),Vector3(0,2.5,0),12 if k%3 else 8,Color.WHITE,1,Vector2(1,1),R.randf())
			for k in 12: # bóveda de lámina
				var a0:=PI*k/12; var a1:=PI*(k+1)/12; var p0:=c+Vector3(-w-1,5+sin(a0)*4.5,cos(a0)*d); var p1:=c+Vector3(-w-1,5+sin(a1)*4.5,cos(a1)*d); var L:=Vector3(2*w+2,0,0)
				for qq in [m,fm]: qq.quad(p0,L,p1-p0,9,g(.95),3); qq.quad(p0+L,-L,p1-p0,9,g(.6),3)
			for k in 7: for s in [-1,1]: m.cyl(Vector3(c.x-w+k*w/3,.15,c.z+s*(d-.3)),.15,.15,5,15,col("2b6a4d")); solid(Vector3(c.x-w+k*w/3,2.5,c.z+s*(d-.3)),Vector3(.15,2.5,.15))
			for k in 16: stall(Vector3(q.position.x+4+(k%8)*(q.size.x-8)/7,.15,(q.position.y+2.2) if k<8 else (q.end.y-2.2)),0.0 if k<8 else PI)
		"gasolinera":
			sidewalk(r,4); slab(q,.16,3,g(.42),5); var b:=Vector3(c.x-8,.15,c.z+(10 if i<0 else 6)*(-1 if j==0 else 1))
			for qq in [m,fm]: qq.box(b+Vector3(0,5.6,0),Vector3(14,.45,7.5),15,g(.95),0,3,true); qq.box(b+Vector3(0,5.6,0),Vector3(14.05,.2,7.55),15,col("087f5b"))
			letrero(b+Vector3(-4,5.2,7.5),Vector3(8,0,0),.9,23); letrero(b+Vector3(4,5.2,-7.5),Vector3(-8,0,0),.9,23)
			for x in [-8,0,8]:
				m.box(b+Vector3(x,.12,0),Vector3(.9,.12,3.2),1,g(.85)); m.box(b+Vector3(x,2.7,0),Vector3(.25,2.7,.25),15,g(.9)); solid(b+Vector3(x,2.7,0),Vector3(.25,2.7,.25))
				for s in [-1.7,1.7]: m.box(b+Vector3(x,1.1,s),Vector3(.45,.9,.3),15,col("087f5b")); m.box(b+Vector3(x,1.45,s),Vector3(.46,.25,.31),15,g(.92)); solid(b+Vector3(x,1,s),Vector3(.45,1,.3))
			building(Rect2(q.end.x-15,q.position.y+4,15,q.size.y-8),1,["w","e"],"toxxi",g(.95)); letrero(Vector3(q.end.x-15,2.9,c.z-7),Vector3(0,0,14),1.6,0)
			letrero(Vector3(r.position.x+2,5,r.position.y+3.0),Vector3(0,0,4),1.4,23); m.box(Vector3(r.position.x+2.3,2.6,r.position.y+5),Vector3(.15,2.6,.3),15,g(.9)); D.parking.append(Transform3D(Basis(),b+Vector3(3.6,0,0))); D.parking.append(Transform3D(Basis(Vector3.UP,PI),b+Vector3(-4.4,0,1)))
			for k in 6: building(Rect2(q.position.x+k*11,(q.end.y-12) if j==0 else q.position.y,11,12),R.randi_range(1,3),["s" if j==0 else "n"],"shop",col(PAL[R.randi()%PAL.size()])) if k<5 else null
		"taller":
			lots_partial(r,i,j); var b:=Rect2(q.position.x,q.end.y-26,30,26); slab(b,.17,3,g(.4)); var s:=Vector3(b.get_center().x,.15,b.position.y+5); bigbox(s+Vector3(0,2.4,0),Vector3(14,2.4,5),col("f0b36b")); for k in 3: m.quad(s+Vector3(-12+k*8.5,0,5.04),Vector3(7,0,0),Vector3(0,3.6,0),8,col("495057"),2.4)
			letrero(s+Vector3(-6,3.75,5.05),Vector3(12,0,0),1.0,7); barda(Vector3(b.end.x,.15,b.position.y),Vector3(b.end.x,.15,b.end.y),2.6,col("f0b36b"),0)
			for k in 4: prop("Barrel_01",Vector3(b.position.x+1+k*.7,.17,b.position.y+11)); solid(Vector3(b.position.x+1+k*.7,.6,b.position.y+11),Vector3(.28,.45,.28))
			prop("covered_car",Vector3(b.end.x-4,.17,b.position.y+15)); solid(Vector3(b.end.x-4,.8,b.position.y+15),Vector3(.9,.7,2.2)); D.parking.append(Transform3D(Basis(),Vector3(b.position.x+9,.17,b.end.y-8)))
		"comandancia","clinica":
			sidewalk(r,4); slab(q,.16,3,g(.45)); var cl:=t=="clinica"; var b:=Vector3(c.x,.15,q.position.y+15); bigbox(b+Vector3(0,5.5,0),Vector3(27,5.5,13),g(.95) if cl else col("c9d6df"))
			for k in 9: for f in 3: win(Vector3(b.x-25.5+k*5.8,1+f*3.5,b.z+13),Vector3.RIGHT,3.4,1.8,14 if f else 5,g(.8) if cl else col("14213d"))
			for qq in [m,fm]: qq.box(b+Vector3(0,3.1,15.5),Vector3(6,.2,2.6),0,col("c92a2a") if cl else col("14213d"),0,3,true)
			for s in [-1,1]: m.cyl(b+Vector3(s*5.4,0,17.6),.22,.22,3,0,g(.9)); solid(b+Vector3(s*5.4,1.5,17.6),Vector3(.2,1.5,.2))
			letrero(b+Vector3(-9,8.3,13.05),Vector3(18,0,0),2.4,20 if cl else 27); flag(Vector3(q.position.x+4,.15,q.end.y-5))
			for k in 7: if R.randf()<.8: D.parking.append(Transform3D(Basis(),Vector3(c.x-18+k*4.5,.17,q.end.y-9)))
			for k in 5: prop("concrete_road_barrier",Vector3(c.x-14+k*7,.17,q.end.y-3)); solid(Vector3(c.x-14+k*7,.55,q.end.y-3),Vector3(.76,.4,.22))
		"bodegas":
			sidewalk(r,4); slab(q,.17,11,col("8f7a5e"),5)
			for k in 4:
				var b:=Vector3(q.position.x+13+(k%2)*(q.size.x-26),.15,q.position.y+11+int(k/2)*(q.size.y-22)); var h:=Vector3(12,3.6,9.5); bigbox(b+Vector3(0,h.y,0),h,[g(.8),col("7f9c96"),col("b06a4a"),g(.65)][k],9)
				for s in [-1,1]: 
					for qq in [m,fm]: qq.quad(b+Vector3(-12.4*s,7.1,9.9*s),Vector3(24.8*s,0,0),Vector3(0,1.9,-9.9*s),9,g(.8),3)
				m.quad(b+Vector3(-3,0,9.54),Vector3(6,0,0),Vector3(0,4.5,0),8,col("495057"),2.5) if k<2 else m.quad(b+Vector3(3,0,-9.54),Vector3(-6,0,0),Vector3(0,4.5,0),8,col("495057"),2.5)
			for k in 5: # contenedores
				var p:=Vector3(c.x-16+k*8,.15,c.z+[-3.5,4,-2,5,-4][k]); var y=[0,PI/2,0,PI/2,0][k]; for qq in [m,fm]: qq.box(p+Vector3(0,1.3,0),Vector3(3.05,1.3,1.22),9,col(["c92a2a","1864ab","2b8a3e","e8590c","495057"][k]),y,2.4)
				solid(p+Vector3(0,1.3,0),Vector3(3.05,1.3,1.22),y)
			cover_field(Rect2(c.x-22,c.z-7,44,14),16)
		"baldio":
			sidewalk(r,4); slab(q,.17,11,col("8a6a48"),6)
			for k in 7: var p:=Vector3(R.randf_range(q.position.x+6,q.end.x-6),.15,R.randf_range(q.position.y+6,q.end.y-6)); building(Rect2(p.x-3.2,p.z-3,6.4,6),1,[["n","s"][k%2]],"house",g(.7) if k%2 else col(PAL[k]))
			cover_field(q.grow(-6),16); for k in 6: tree(["mango","flamboyan","primavera"][k%3],Vector3(R.randf_range(q.position.x+2,q.end.x-2),.15,q.position.y+2 if k<3 else q.end.y-2),1.1)
			prop("covered_car",c+Vector3(4,0,3),1); solid(c+Vector3(4,.7,3),Vector3(.9,.7,2.2),1); D.parking.append(Transform3D(Basis(Vector3.UP,.7),c+Vector3(-7,.02,5)))
		"obra":
			sidewalk(r,4); slab(q,.17,11,col("8a7a62"),5)
			for f in 3:
				var y:=.15+f*3.3
				for qq in [m,fm]: qq.box(c+Vector3(0,y+3.2,0),Vector3(17,.14,12),1,g(.8),0,3,true)
				if f<3: solid(c+Vector3(0,y+3.2,0),Vector3(17,.14,12))
				for a in 5: for b in 4: var p:=c+Vector3(-16+a*8,y+1.55,-11+b*7.3); for qq in [m,fm]: qq.box(p,Vector3(.22,1.6,.22),1,g(.75)); solid(p,Vector3(.22,1.6,.22))
			for a in 5: for b in 4: for k in 3: m.box(c+Vector3(-16+a*8+(k-1)*.12,10.7,-11+b*7.3),Vector3(.012,.7,.012),15,col("6b3a24"))
			m.quad(c+Vector3(-20,0,8),Vector3(0,0,-3),Vector3(0,0,0)+Vector3(-.01,.01,0),1,g(.7)) 
			barda(Vector3(q.position.x,.15,q.position.y),Vector3(q.end.x,.15,q.position.y),2.2,g(.8)); barda(Vector3(q.position.x,.15,q.position.y),Vector3(q.position.x,.15,q.end.y),2.2,g(.8)); cover_field(Rect2(c.x-15,c.z-10,30,20),14); cover_field(Rect2(q.position.x+4,q.end.y-9,q.size.x-8,7),8)
		"cancha":
			sidewalk(r,4); slab(q,.17,3,col("7a9a6a"),5); m.quad(Vector3(c.x-14,.18,c.z+8),Vector3(28,0,0),Vector3(0,0,-16),15,col("2f6b4f")); for k in 3: m.quad(Vector3(c.x-14+k*13.95,.19,c.z+8),Vector3(.1,0,0),Vector3(0,0,-16),15,g(.95))
			for k in 14: # domo
				var a0:=PI*k/14; var a1:=PI*(k+1)/14; var p0:=c+Vector3(-17,5+sin(a0)*5,cos(a0)*12); var p1:=c+Vector3(-17,5+sin(a1)*5,cos(a1)*12); for qq in [m,fm]: qq.quad(p0,Vector3(34,0,0),p1-p0,9,g(.95),3); qq.quad(p0+Vector3(34,0,0),Vector3(-34,0,0),p1-p0,9,g(.7),3)
			for k in 5: for s in [-1,1]: m.cyl(c+Vector3(-16+k*8,0,s*11.8),.16,.16,5,15,col("1864ab")); solid(c+Vector3(-16+k*8,2.5,s*11.8),Vector3(.16,2.5,.16))
			for s in [-1,1]: m.box(c+Vector3(s*13.6,3.3,0),Vector3(.05,.6,.9),15,g(.95)); m.cyl(c+Vector3(s*14.2,0,0),.1,.1,3.4,15,g(.3)); m.box(c+Vector3(0,.4,s*10.4),Vector3(13,.4,.5),1,g(.85)); solid(c+Vector3(0,.4,s*10.4),Vector3(13,.4,.5)); solid(c+Vector3(s*14.2,1.7,0),Vector3(.1,1.7,.1))
			parkfill(r,["mango","laurel","flamboyan"],10,24)
func lots_partial(r:Rect2,i:int,j:int):
	sidewalk(r,4); var q:=r.grow(-CityData.SW); slab(q,.14,11,col("9a7b56"),4); var x:=q.position.x
	while x<q.end.x-1:
		var w:=R.randf_range(10,15); if q.end.x-(x+w)<8: w=q.end.x-x
		lot(Rect2(x,q.position.y,w,17),["n"]+(["w"] if x<=q.position.x+.1 else [])+(["e"] if x+w>=q.end.x-.1 else []),"colonia",i,j); x+=w
	x=q.position.x+34
	while x<q.end.x-1:
		var w:=R.randf_range(10,15); if q.end.x-(x+w)<8: w=q.end.x-x
		lot(Rect2(x,q.end.y-17,w,17),["s"]+(["e"] if x+w>=q.end.x-.1 else []),"colonia",i,j); x+=w
func cover_field(r:Rect2,n:int):
	for k in n:
		var p:=Vector3(R.randf_range(r.position.x,r.end.x),.17,R.randf_range(r.position.y,r.end.y)); var a=[0.0,PI/2][R.randi()%2]
		match k%4:
			0: prop("concrete_road_barrier",p,a,1.25); solid(p+Vector3(0,.5,0),Vector3(.96,.5,.3),a)
			1: for s in 3: prop("wooden_crate_01",p+Vector3(0,s*.42,0),a,1.25); solid(p+Vector3(0,.62,0),Vector3(.52,.62,.27),a)
			2: m.box(p+Vector3(0,.55,0),Vector3(1.3,.55,.28),1,g(.8),a,1.5); fm.box(p+Vector3(0,.55,0),Vector3(1.3,.55,.28),1,g(.8),a,1.5); solid(p+Vector3(0,.55,0),Vector3(1.3,.55,.28),a)
			3: for s in 2: prop("Barrel_01",p+Basis(Vector3.UP,a)*Vector3(s*.66-.33,0,0),s,1.2); solid(p+Vector3(0,.54,0),Vector3(.68,.54,.34),a)
func stall(p:Vector3,yaw:float):
	var B:=Basis(Vector3.UP,yaw); var tc:=col(["c92a2a","1864ab","2b8a3e","e8590c","9c36b5","ffd43b"][R.randi()%6]); m.box(p+Vector3(0,.45,0),Vector3(1.4,.45,.5),10,col("8b5a2b")*1.5,yaw,2); solid(p+Vector3(0,.45,0),Vector3(1.4,.45,.5),yaw)
	for k in 14: m.box(p+B*Vector3(R.randf_range(-1.25,1.25),.97,R.randf_range(-.4,.4)),Vector3(.1,.08,.1),15,col(["e03131","f08c00","ffd43b","2f9e44","a61e4d"][R.randi()%5]),R.randf())
	for s in [[-1.5,-.8],[1.5,-.8],[-1.5,.8],[1.5,.8]]: m.box(p+B*Vector3(s[0],1.15,s[1]),Vector3(.025,1.15,.025),15,g(.5))
	for qq in [m,fm]: qq.quad(p+B*Vector3(-1.7,2.15,1.1),B*Vector3(3.4,0,0),B*Vector3(0,.35,-1.1),15,tc); qq.quad(p+B*Vector3(1.7,2.15,-1.1),B*Vector3(-3.4,0,0),B*Vector3(0,.35,1.1),15,tc); qq.quad(p+B*Vector3(-1.7,2.14,-1.1),B*Vector3(3.4,0,0),B*Vector3(0,.0,2.2),15,tc*.5)
func flag(p:Vector3):
	m.cyl(p,.3,.3,.6,10,g(.9)); m.cyl(p+Vector3(0,.6,0),.08,.05,13,15,g(.9)); solid(p+Vector3(0,2,0),Vector3(.2,2,.2))
	for k in 3: var cc:=col(["006847","ffffff","ce1126"][k]); for s in [1,-1]: m.quad(p+Vector3(.08+k*1.3 if s>0 else .08+(k+1)*1.3,10.8,.0),Vector3(1.3*s,0,0),Vector3(0,2.4,0),15,cc)
func archw(c:Vector3,u:Vector3,w:float,h:float,tint:Color,trim:Color,la:=7):
	var nn:=u.cross(Vector3.UP); m.quad(c-u*w/2+nn*.06,u*w,Vector3(0,h,0),la,tint,1,Vector2(1,1),.3); fm.quad(c-u*w/2+nn*.1,u*w,Vector3(0,h,0),la,tint,1,Vector2(1,1),.3)
	for k in 10:
		var a0:=PI*k/10; var a1:=PI*(k+1)/10; var o:=c+Vector3(0,h,0)+nn*.06; var p0:=u*cos(a0)*w/2+Vector3(0,sin(a0)*w/2,0); var p1:=u*cos(a1)*w/2+Vector3(0,sin(a1)*w/2,0); m.tri(o,o+p0,o+p1,15,tint*.5 if la==7 else col("2a4a6a"))
		var q0:=o+p0+nn*.12; var dp:=p1-p0; m.quad(q0+dp,-dp,p0.normalized()*.35,0,trim); m.quad(o+p0,nn*.12+Vector3.ZERO,dp,0,trim*.8)
	for s in [-1,1]: m.box(c+u*s*(w/2+.17)+nn*.1+Vector3(0,h/2,0),Vector3(.18,h/2,.14),0,trim,atan2(-u.z,u.x))
func cathedral(c:Vector3):
	var W:=col("f7f3e8"); var T:=col("d9a441"); var X:=Vector3.RIGHT
	# nave orientada al norte (hacia el parque): fachada en -z
	bigbox(c+Vector3(0,6.5,4),Vector3(9,6.5,20),W)
	for s in [-1,1]:
		for k in 5: for qq in [m,fm]: qq.box(c+Vector3(s*9.4,5,-10+k*8),Vector3(.6,5,.7),0,W)
		for k in 4: archw(c+Vector3(s*9.02,4.5,-6+k*8),Vector3(0,0,-s),1.6,3.6,Color.WHITE,T,5)
		for qq in [m,fm]: qq.quad(c+Vector3(-9.3*s,13,24.3 if s>0 else -16.3),Vector3(0,0,-40.6*s) if false else Vector3(0,0,(-40.6 if s>0 else 40.6)),Vector3(9.3*s,3.2,0),13,Color.WHITE,2.2) 
	# fachada
	var f:=c+Vector3(0,0,-17); bigbox(f+Vector3(0,7.5,0),Vector3(10.5,7.5,1.2),W)
	var L:=Vector3.LEFT; archw(f+Vector3(0,0,-1.2),L,3.2,4.6,col("6b3f22"),T); for s in [-1,1]: archw(f+Vector3(s*6.6,0,-1.2),L,1.9,3.2,col("6b3f22"),T); archw(f+Vector3(s*6.6,7.5,-1.2),L,1.5,2.2,Color.WHITE,T,5)
	archw(f+Vector3(0,8.2,-1.2),L,2.2,2.4,Color.WHITE,T,5)
	for y in [6.9,14.6]: for qq in [m,fm]: qq.box(f+Vector3(0,y,-.1),Vector3(10.9,.22,1.5),0,T,0,3,true)
	for x in [-10.1,-3.4,3.4,10.1]: m.cyl(f+Vector3(x,0,-1.45),.38,.34,14.5,0,W,10)
	# torre central escalonada con campanas
	var y:=15.0; var w:=4.6
	for k in 4:
		var h:float=[6.0,5.2,4.4,3.4][k]; for qq in [m,fm]: qq.box(f+Vector3(0,y+h/2,1.5),Vector3(w/1.0,h/2,w),0,W); qq.box(f+Vector3(0,y+h,1.5),Vector3(w+.35,.2,w+.35),0,T,0,3,true)
		for d in [[L,Vector3(0,0,-w)],[X,Vector3(0,0,w)],[Vector3.BACK,Vector3(-w,0,0)],[Vector3.FORWARD,Vector3(w,0,0)]]: 
			var ce:Vector3=f+Vector3(0,y+.8,1.5)+d[1]; archw(ce,d[0],w*.62,h*.42,g(.1),T,15)
			if k==1: m.cyl(ce+Vector3(0,.5,0)+d[1].normalized()*-.3,.7,.35,1.0,15,col("8a6a2a"),10)
		for s in [[-1,-1],[1,-1],[1,1],[-1,1]]: m.cyl(f+Vector3(s[0]*w,y+h,1.5+s[1]*w),.35,.02,1.6,15,T,6)
		y+=h; w-=.85
	m.dome(f+Vector3(0,y,1.5),1.9,2.4,15,T,12); fm.dome(f+Vector3(0,y,1.5),1.9,2.4,15,T,6); m.box(f+Vector3(0,y+3.4,1.5),Vector3(.08,1.2,.08),15,T); m.box(f+Vector3(0,y+3.8,1.5),Vector3(.5,.08,.08),15,T)
	solid(f+Vector3(0,20,1.5),Vector3(4.6,5,4.6)); m.dome(c+Vector3(0,13,16),6,5,13,Color.WHITE,16); fm.dome(c+Vector3(0,13,16),6,5,13,Color.WHITE,8)
	for k in 3: m.box(f+Vector3(0,.0+k*.1,-3.6+k*.5),Vector3(6-k*.4,.1,1.2),10,g(.95))
func streetstuff(r:Rect2,i:int,j:int,t:String):
	var e:=.55; var x0:=r.position.x; var x1:=r.end.x; var z0:=r.position.y; var z1:=r.end.y; var y:=.15
	# postes y cables en el lado sur y oeste
	var nextx:=CityData.block(i+1,j).position.x+2.2 if i<6 else x1+12; var P:=[x0+2.2,x0+2.2+(x1-x0)*.5]
	for p in P: prop("pole",Vector3(p,y,z1-e),0); solid(Vector3(p,2,z1-e),Vector3(.15,2,.15))
	var seq:=[P[0],P[1],nextx]
	for k in 2: 
		for w in [[-.85,8.36,.018],[0,8.36,.018],[.85,8.36,.018],[-.4,7.22,.03],[.35,6.9,.045]]: wire(Vector3(seq[k],y+w[1],z1-e+w[0]*.0+w[0]*.25),Vector3(seq[k+1],y+w[1],z1-e+w[0]*.25),.55+w[2]*9,w[2])
	var zn:=CityData.block(i,j+1).position.y+2.5 if j<4 else z1+12
	for p in [z0+2.5]: prop("pole",Vector3(x0+e,y,p),PI/2); solid(Vector3(x0+e,2,p),Vector3(.15,2,.15))
	for w in [[0,8.36,.018],[.2,7.22,.035]]: wire(Vector3(x0+e+w[0],y+w[1],z0+2.5),Vector3(x0+e+w[0],y+w[1],zn),1.5,w[2])
	for k in 3: # acometidas a casas
		wire(Vector3(P[1],y+7.0,z1-e),Vector3(P[1]+(k-1)*9,y+5.4,z1-3),.5,.014)
	var n:=3
	for k in n: prop("lampost",Vector3(x0+(x1-x0)*(k+.5)/n,y,z0+e),0); solid(Vector3(x0+(x1-x0)*(k+.5)/n,2,z0+e),Vector3(.1,2,.1))
	for k in 2: prop("lampost",Vector3(x1-e,y,z0+(z1-z0)*(k+.5)/2),-PI/2); solid(Vector3(x1-e,2,z0+(z1-z0)*(k+.5)/2),Vector3(.1,2,.1))
	# placas de calle
	var s:=CityData.SW+.0
	if t in ["centro","colonia","periferia"]:
		for a in [[Vector3(x0+s+.4,3.0,z1-s+.09),X(1.5),CityData.av_sign(j+1,x0)],[Vector3(x1-s-1.9,3.0,z1-s+.09),X(1.5),CityData.av_sign(j+1,x0)],[Vector3(x0+s+1.9,3.0,z0+s-.09),X(-1.5),CityData.av_sign(j,x0)],[Vector3(x1-s-.4,3.0,z0+s-.09),X(-1.5),CityData.av_sign(j,x0)],[Vector3(x0+s-.09,3.0,z0+s+.4),Vector3(0,0,1.5),CityData.calle_sign(i)],[Vector3(x1-s+.09,3.0,z1-s-.4),Vector3(0,0,-1.5),CityData.calle_sign(i+1)]]:
			var id:int=a[2]; rect_sign(a[0],a[1],.2,Rect2((id%8)/8.0,1792/2048.0+int(id/8)*32/2048.0,1/8.0,31/2048.0),.3)
	for k in R.randi_range(2,5): var p:=Vector3(R.randf_range(x0+8,x1-8),y,[z0+e+.2,z1-e-.2][R.randi()%2]); var nm:String=["metal_trash_can","fire_hydrant","utility_box_01","planter_box_01"][R.randi()%4]; prop(nm,p,0 if p.z>r.get_center().y else PI); solid(p+Vector3(0,.45,0),Vector3(.45,.45,.25))
	if t in ["centro","colonia"]: for k in R.randi_range(1,4): var p:=Vector3(R.randf_range(x0+9,x1-9),y,z0+.9); tree(["primavera","laurel","flamboyan","palma"][R.randi()%4],p,.72); m.quad(p+Vector3(-.5,.012,.5),Vector3(1,0,0),Vector3(0,0,-1),11,col("5a4630"))
	# espectacular
	if R.randf()<.22 and t!="parque_central": var b:=Vector3(x1-9,y,z1-6); var ad:=R.randi()%4; for a in [[Vector3(-4,9.5,.12),X(8)],[Vector3(4,9.5,-.12),X(-8)]]: sg.quad(b+a[0],a[1],Vector3(0,4,0),0,Color(1,0,0),1,Vector2.ZERO,0,Rect2(ad/4.0,.75,.25,.125)); fs.quad(b+a[0],a[1],Vector3(0,4,0),0,Color(1,0,0),1,Vector2.ZERO,0,Rect2(ad/4.0,.75,.25,.125))
	# autos estacionados
	if CityData.parking_x(j): park_line(Vector3(x0+9,0,z0-1.25),Vector3(1,0,0),x1-x0-18,PI/2)
	if CityData.parking_x(j+1): park_line(Vector3(x0+9,0,z1+1.25),Vector3(1,0,0),x1-x0-18,-PI/2)
	if CityData.parking_z(i): park_line(Vector3(x0-1.25,0,z0+9),Vector3(0,0,1),z1-z0-18,0.0)
	if CityData.parking_z(i+1): park_line(Vector3(x1+1.25,0,z0+9),Vector3(0,0,1),z1-z0-18,PI)
func X(a:float)->Vector3: return Vector3(a,0,0)
func park_line(o:Vector3,d:Vector3,L:float,yaw:float):
	var s:=3.0
	while s<L: if R.randf()<.5: D.parking.append(Transform3D(Basis(Vector3.UP,yaw),o+d*s)); s+=6.2
	# orientacion: coche paralelo a la calle
func wire(a:Vector3,b:Vector3,sag:float,w:float):
	var prev:=a
	for k in range(1,7): var f:=k/6.0; var p:=a.lerp(b,f)-Vector3(0,sag*4*f*(1-f),0); var d:=p-prev; m.quad(prev,d,Vector3(0,w,0),15,g(.03)); m.quad(prev+d,-d,Vector3(0,w,0),15,g(.03)); prev=p
func bake_block(i:int,j:int):
	R.seed=hash(Vector2i(i*31+7,j*17+3)); shop_names=range(1,48).filter(func(x): return not x in [18,19,20,23,24,25,26,27,42]); 
	for k in shop_names.size(): var b:=R.randi()%shop_names.size(); var a=shop_names[k]; shop_names[k]=shop_names[b]; shop_names[b]=a
	m=MB.new(); sg=MB.new(); fm=MB.new(); fs=MB.new(); D=BlockData.new(); var r:=CityData.block(i,j); var c:=r.get_center(); O=Vector3(c.x,0,c.y); D.origin=O; var t:=CityData.btype(i,j)
	D.props={};D.trees={}
	if i==-2 and j==-1: shop_names=shop_names+[18,18,18,18]
	if i==1 and j==-1: shop_names=shop_names+[19,19,19,19]
	if t in ["centro","colonia","periferia"]: sidewalk(r); lots(r,i,j,t)
	else: special(t,r,i,j)
	streetstuff(r,i,j,t)
	for q in [m,sg,fm,fs]: for k in q.v.size(): q.v[k]-=O
	D.near=ArrayMesh.new(); m.add_to(D.near,"city"); sg.add_to(D.near,"signs"); D.far=ArrayMesh.new(); fm.add_to(D.far,"city"); fs.add_to(D.far,"signs"); farset.props[Vector2i(i,j)]=D.far; D.far=null
	ResourceSaver.save(D,"res://city/b_%d_%d.res"%[i,j],ResourceSaver.FLAG_COMPRESS)
	return [m.ix.size()/3,fm.ix.size()/3,r]
func roads():
	var q:=MB.new()
	# intersecciones
	for i in range(-7,8): for j in range(-5,6):
		var hx:=CityData.cw(i)/2; var hz:=CityData.aw(j)/2; rq(q,Vector3(CityData.cx(i)-hx,0,CityData.az(j)+hz),Vector3(2*hx,0,0),Vector3(0,0,-2*hz),hx,0,0)
	for j in range(-5,6): for i in range(-7,7):
		var x0:=CityData.cx(i)+CityData.cw(i)/2; var x1:=CityData.cx(i+1)-CityData.cw(i+1)/2; seg(q,Vector3(x0,0,CityData.az(j)),Vector3(x1-x0,0,0),CityData.aw(j)/2,1.0 if j==0 else .5)
	for i in range(-7,8): for j in range(-5,5):
		var z0:=CityData.az(j)+CityData.aw(j)/2; var z1:=CityData.az(j+1)-CityData.aw(j+1)/2; seg(q,Vector3(CityData.cx(i),0,z0),Vector3(0,0,z1-z0),CityData.cw(i)/2,.5)
	var ms:=ArrayMesh.new(); q.add_to(ms,"road"); ResourceSaver.save(ms,"res://city/roads.res",ResourceSaver.FLAG_COMPRESS)
func rq(q:MB,o:Vector3,u:Vector3,w:Vector3,hw:float,kind:float,_x:float): q.quad(o,u,w,0,Color(hw/16.0,kind,0),1)
func seg(q:MB,o:Vector3,d:Vector3,hw:float,kind:float):
	var L:=d.length(); var u:=d/L; var side:=u.cross(Vector3.UP); var n:=int(ceil(L/24.0)) # lado derecho
	var cuts:=[0.0,6.0]; for k in range(1,n): cuts.append(6.0+(L-12.0)*k/n)
	cuts.append(L-6.0); cuts.append(L)
	for k in cuts.size()-1:
		var a:float=cuts[k]; var b:float=cuts[k+1]; var bi:=q.v.size(); q.quad(o+u*a+side*hw,u*(b-a),-side*2*hw,0,Color(hw/16.0,kind,0),1)
		for z in [[0,hw,a],[1,hw,b],[2,-hw,b],[3,-hw,a]]: q.uv[bi+z[0]]=Vector2(z[1],z[2]); q.uv2[bi+z[0]]=Vector2(0,minf(z[2],L-z[2]))
func terrain():
	var q:=MB.new(); var xs:=[]; var zs:=[]; var x:=-1500.0
	while x<=1500: xs.append(x); x+=12.0 if absf(x)<800 else 40.0
	var z:=-1350.0
	while z<=1250: zs.append(z); z+=12.0 if z>-830 and z<700 else 40.0
	var hx:=CityData.cx(7)+CityData.cw(7)/2; var hz:=CityData.az(5)+CityData.aw(5)/2
	var W:=xs.size()
	for b in zs: for a in xs:
		var h:=CityData.height(a,b); var ins:=absf(a)<hx-10 and absf(b)<hz-10; q.v.push_back(Vector3(a,h-(.6 if ins else .03),b)); var n:=Vector3(CityData.height(a-4,b)-CityData.height(a+4,b),8,CityData.height(a,b-4)-CityData.height(a,b+4)).normalized(); q.n.push_back(n); q.t.append_array([1,0,0,1]); q.uv.push_back(Vector2(a,b)*.05); q.uv2.push_back(Vector2.ZERO); q.c.push_back(Color(CityData.path_mask(a,b),0,0))
	for b in zs.size()-1: for a in W-1:
		if absf(xs[a])<hx-16 and absf(xs[a+1])<hx-16 and absf(zs[b])<hz-16 and absf(zs[b+1])<hz-16: continue
		var k:int=b*W+a; q.ix.append_array([k,k+1,k+W+1,k,k+W+1,k+W])
	var ms:=ArrayMesh.new(); q.add_to(ms,"terrain"); ResourceSaver.save(ms,"res://city/terrain.res",ResourceSaver.FLAG_COMPRESS)
	# colision de cerros (malla) solo zona accesible
	var f:=PackedVector3Array()
	for k in range(0,q.ix.size(),3):
		var a:=q.v[q.ix[k]]; if absf(a.x)>1000 or a.z<-900 or a.z>720: continue
		for e in 3: f.push_back(q.v[q.ix[k+e]])
	var sh:=ConcavePolygonShape3D.new(); sh.set_faces(f); ResourceSaver.save(sh,"res://city/terrain_col.res",ResourceSaver.FLAG_COMPRESS)
func nav():
	# malla de navegación por manzana (calle+banquetas-obstáculos)
	var rx:={}; var boxes:=[]
	for i in range(-7,7): for j in range(-5,5):
		var b:BlockData=load("res://city/b_%d_%d.res"%[i,j]); boxes.append([i,j,b.boxes])
	for e in boxes:
		var i:int=e[0]; var j:int=e[1]; var x0:=CityData.cx(i); var x1:=CityData.cx(i+1); var z0:=CityData.az(j); var z1:=CityData.az(j+1); if i==-7: x0-=8; 
		if i==6: x1+=8
		if j==-5: z0-=8
		if j==4: z1+=8
		var src:=NavigationMeshSourceGeometryData3D.new(); var gx0:=x0-6; var gx1:=x1+6; var gz0:=z0-6; var gz1:=z1+6
		src.add_faces(PackedVector3Array([Vector3(gx0,0,gz0),Vector3(gx1,0,gz0),Vector3(gx1,0,gz1),Vector3(gx0,0,gz0),Vector3(gx1,0,gz1),Vector3(gx0,0,gz1)]),Transform3D())
		for o in boxes:
			if absi(o[0]-i)>1 or absi(o[1]-j)>1: continue
			if o[0]==i and o[1]==j: 
				var r:=CityData.block(i,j); src.add_faces(PackedVector3Array([Vector3(r.position.x,.15,r.position.y),Vector3(r.end.x,.15,r.position.y),Vector3(r.end.x,.15,r.end.y),Vector3(r.position.x,.15,r.position.y),Vector3(r.end.x,.15,r.end.y),Vector3(r.position.x,.15,r.end.y)]),Transform3D())
			var a:PackedFloat32Array=o[2]
			for k in range(0,a.size(),7):
				var c:=Vector3(a[k],a[k+1],a[k+2]); var h:=Vector3(a[k+3],a[k+4],a[k+5]); if c.x+h.x+h.z<gx0 or c.x-h.x-h.z>gx1 or c.z+h.z+h.x<gz0 or c.z-h.z-h.x>gz1: continue
				if c.y-h.y>2.0: continue
				var B:=Basis(Vector3.UP,a[k+6]); var p:=[]; for y in [-1,1]: for q in [[-1,-1],[1,-1],[1,1],[-1,1]]: p.append(c+B*Vector3(q[0]*h.x,y*h.y,q[1]*h.z))
				var F:=PackedVector3Array(); for f in [[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,6,7]]: for t in [f[0],f[1],f[2],f[0],f[2],f[3]]: F.push_back(p[t])
				src.add_faces(F,Transform3D())
				var ob:=PackedVector3Array([p[0],p[1],p[2],p[3]]); src.add_projected_obstruction(ob,c.y-h.y-.3,h.y*2+.3,true)
		var nm:=NavigationMesh.new(); nm.cell_size=.25; nm.cell_height=.1; nm.agent_radius=.5; nm.agent_height=1.7; nm.agent_max_climb=.3; nm.border_size=2.0; nm.edge_max_error=1.2
		nm.filter_baking_aabb=AABB(Vector3(snappedf(x0,.25)-2,-1,snappedf(z0,.25)-2),Vector3(snappedf(x1,.25)-snappedf(x0,.25)+4,5,snappedf(z1,.25)-snappedf(z0,.25)+4))
		NavigationServer3D.bake_from_source_geometry_data(nm,src); ResourceSaver.save(nm,"res://city/n_%d_%d.res"%[i,j],ResourceSaver.FLAG_COMPRESS); rx[Vector2i(i,j)]=nm.get_polygon_count()
	print("nav poligonos: ",rx.values().min()," .. ",rx.values().max())
func _init():
	var a:=OS.get_cmdline_user_args(); var tot:=[0,0,0]; var t0:=Time.get_ticks_msec()
	if a.is_empty() or a.has("blocks"):
		for i in range(-7,7): for j in range(-5,5): var r:Array=bake_block(i,j); tot[0]+=r[0];tot[1]+=r[1];tot[2]=maxi(tot[2],r[0])
		ResourceSaver.save(farset,"res://city/far.res",ResourceSaver.FLAG_COMPRESS); print("tris cerca total ",tot[0]," max manzana ",tot[2]," lejos ",tot[1])
	if a.is_empty() or a.has("ground"): roads(); terrain()
	if a.is_empty() or a.has("nav"): nav()
	print("ms ",Time.get_ticks_msec()-t0); quit()
