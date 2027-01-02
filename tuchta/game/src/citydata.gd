class_name CityData
## Datos maestros de la ciudad: retícula inspirada en la traza real (avenidas corren O-P, calles N-S).
const NI := 7   # calles -7..7
const NJ := 5   # avenidas -5..5
const SW := 2.7 # banqueta
static func cx(i:int)->float: return i*96.0 + [0.,5.,-4.,7.,-6.,3.,-3.,0.][absi(i)]*signf(i+0.001)
static func az(j:int)->float: return j*82.0 + [0.,-4.,6.,-3.,5.,0.][absi(j)]*signf(j+0.001)
static func cw(i:int)->float: return 13.0 if i==0 else (11.4 if absi(i)%2==0 else (8.0 if absi(i) in [1,3] else 11.4))
static func aw(j:int)->float: return 19.0 if j==0 else (11.4 if absi(j) in [1,3,5] else 8.4)
static func nth(n:int)->String: return ["Central","1a","2a","3a","4a","5a","6a","7a"][n]
static func cname(i:int)->String: return "Calle Central" if i==0 else nth(absi(i))+" Calle "+("Oriente" if i>0 else "Poniente")
static func aname(j:int,x:float=0)->String:
	if j==0: return "Av. Central "+("Oriente" if x>=0 else "Poniente")
	return nth(absi(j))+" Av. "+("Sur" if j>0 else "Norte")
static func calle_sign(i:int)->int: return 12 if i==0 else (12+absi(i) if i<0 else 19+i)
static func av_sign(j:int,x:float)->int: return (0 if x<0 else 1) if j==0 else (1+absi(j) if j<0 else 6+j)
static func signaled(i:int,j:int)->bool: return j==0 or (i==0 and absi(j)<4) or (absi(j)==3 and absi(i) in [2,4]) 
static func parking_x(j:int)->bool: return aw(j)>11.0 and j!=0
static func parking_z(i:int)->bool: return cw(i)>11.0
## rectangulo de manzana (incluye banqueta)
static func block(i:int,j:int)->Rect2:
	var x0:=cx(i)+cw(i)/2; var x1:=cx(i+1)-cw(i+1)/2; var z0:=az(j)+aw(j)/2; var z1:=az(j+1)-aw(j+1)/2
	return Rect2(x0,z0,x1-x0,z1-z0)
const TYPES := {
	Vector2i(0,-1):"parque_central", Vector2i(-1,-1):"palacio", Vector2i(0,0):"catedral", Vector2i(-5,-1):"marimba",
	Vector2i(-7,0):"plaza_kristal", Vector2i(6,-1):"plaza_americas", Vector2i(1,1):"mercado", Vector2i(-3,0):"gasolinera",
	Vector2i(4,-1):"gasolinera", Vector2i(2,2):"taller", Vector2i(2,-2):"comandancia", Vector2i(-2,-3):"clinica",
	Vector2i(5,3):"bodegas", Vector2i(-6,3):"baldio", Vector2i(3,-4):"obra", Vector2i(-3,-4):"cancha", Vector2i(-6,-3):"parque", Vector2i(4,1):"parque"}
static func btype(i:int,j:int)->String:
	if TYPES.has(Vector2i(i,j)): return TYPES[Vector2i(i,j)]
	if i<=-7 or i>=6 or j<=-5 or j>=4: return "periferia"
	if absi(j)>=3 or i<=-6 or i>=5 or j==2 and i<-1: return "colonia"
	return "centro"
## Zonas para HUD
static func zone(p:Vector3)->String:
	if p.z < az(-5)-60: return "Mirador del Sumidero" if p.y>12 else "Camino al Mirador"
	if absf(p.x)>cx(7)+30 or p.z>az(5)+30: return "Afueras de Tuchta"
	for k in TYPES:
		if block(k.x,k.y).grow(6).has_point(Vector2(p.x,p.z)):
			return {"parque_central":"Parque Central","palacio":"Palacio de Gobierno","catedral":"Catedral de San Marcos","marimba":"Parque de la Marimba","plaza_kristal":"Plaza Kristal","plaza_americas":"Plaza Américas","mercado":"Mercado del Centro","gasolinera":"Gasolinera Sur Gas","taller":"Taller El Güero","comandancia":"Comandancia","clinica":"Clínica Santa Rosa","bodegas":"Bodegas de Oriente","baldio":"Terracería Poniente","obra":"Obra Negra","cancha":"Canchas del Norte","parque":"Parque Jardín"}[TYPES[k]]
	var i:=clampi(int(floor(p.x/96.0)),-7,6); var j:=clampi(int(floor(p.z/82.0)),-5,4)
	match btype(i,j):
		"centro": return "Centro"
		"colonia": return ["Col. Las Ceibas","Col. San Roque","Col. El Cerrito","Col. Xamaipak"][(i+j*3+40)%4]
	return "Periferia"
static func street(p:Vector3)->String:
	var bi:=0; var bd:=1e9; for i in range(-NI,NI+1): 
		if absf(p.x-cx(i))<bd: bd=absf(p.x-cx(i)); bi=i
	var bj:=0; var bz:=1e9; for j in range(-NJ,NJ+1): 
		if absf(p.z-az(j))<bz: bz=absf(p.z-az(j)); bj=j
	return cname(bi) if bd<bz else aname(bj,p.x)
## Terreno: plano en la ciudad; cerros al norte (Sumidero) y sur (Mactumatzá)
static func path_x(z:float)->float: return 48.0+sin((z+440.0)*0.016)*70.0*smoothstep(-470.0,-560.0,z)
static func height(x:float,z:float)->float:
	var ex:=maxf(0.0,absf(x)-740.0); var zn:=maxf(0.0,-445.0-z); var zs:=maxf(0.0,z-445.0)
	var n:=sin(x*0.011)*cos(z*0.013)*0.5+sin(x*0.027+z*0.021)*0.28+sin(x*0.061-z*0.047)*0.12
	var h:=0.0
	h+=smoothstep(30.0,620.0,zn)*(230.0+70.0*n)+smoothstep(0.0,120.0,zn)*maxf(0.0,7.0+9.0*n)
	h+=smoothstep(40.0,700.0,zs)*(180.0+80.0*n)+smoothstep(0.0,120.0,zs)*maxf(0.0,5.0+8.0*n)
	h+=smoothstep(30.0,700.0,ex)*(70.0+60.0*n)
	if zn>0.0: # camino al mirador: se talla en la ladera hasta una meseta
		var pd:=absf(x-path_x(z)); var ph:=minf(34.0,zn*0.135); var w:=6.5
		if z<-690.0: w=34.0
		var k:=1.0-smoothstep(w,w+26.0,pd)
		if z<-760.0: k*=1.0-smoothstep(760.0,800.0,-z)
		h=lerpf(h,ph,k)
	return h
static func path_mask(x:float,z:float)->float:
	if z>-441.0 or z<-770.0: return 0.0
	return 1.0-smoothstep(4.5 if z>-690.0 else 26.0,7.5 if z>-690.0 else 34.0,absf(x-path_x(z)))
## Puntos de interes
const POI := {"casa":Vector3(143.6,0.17,235.8),"ropa":Vector3(-113,0.17,-11.0),"armeria":Vector3(118,0.17,-11.0),"taller":Vector3(214,0.17,224),"clinica":Vector3(-142,0.15,-178)}
