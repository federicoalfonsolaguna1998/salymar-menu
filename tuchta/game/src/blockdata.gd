class_name BlockData extends Resource
@export var origin:Vector3
@export var near:ArrayMesh
@export var far:ArrayMesh
@export var boxes:PackedFloat32Array   # cx,cy,cz,hx,hy,hz,yaw (colision y cobertura)
@export var props:Dictionary           # nombre -> Array[Transform3D]
@export var trees:Dictionary
@export var parking:Array[Transform3D]
@export var occ_v:PackedVector3Array
@export var occ_i:PackedInt32Array
