extends Node3D
## Local facade coordinates. The positive Z side faces the viewer and +Y is up.
const Kit = preload("res://src/presentation/mesh_kit.gd")
const Type = preload("res://src/presentation/type.gd")
const Course = preload("res://src/world/course.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const METAL := Color("#343945")
const WHITE := Color("#fff4db")
const GLASS := Color("#2b4354")
const LIT := Color("#ffd286")
const PALE := Color("#b2b5ae")
const CHARCOAL := Color("#242432")
const GREEN := Color("#23706a")
var random := RandomNumberGenerator.new()
var matte := Kit.solid(.88)
var glow := Kit.solid(.5,0.,true,true)
var coated := Kit.solid(.31,.26)
var both := Kit.solid(.72,0.,false,true)

static func billboard(parent:Node3D,pose:Transform3D,words:String,height:float,colour:=WHITE,face:=0,reach:=104.0) -> Label3D:
	var text := Label3D.new()
	text.name="Lettering"
	text.font=Type.face(face)
	text.text=words
	text.font_size=72
	text.pixel_size=height/51.0
	text.outline_size=0
	text.modulate=colour
	text.shaded=false
	text.double_sided=false
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	text.visibility_range_end=reach
	text.alpha_cut=Label3D.ALPHA_CUT_DISABLED
	text.transform=pose
	parent.add_child(text)
	return text

static func facade(track:Course,d:float,x:float,dy:=.128) -> Transform3D:
	var pitch:=track.basis_at(d)
	var front:=-pitch.x
	return Transform3D(Basis(Y.cross(front),Y,front),track.at(d,x,dy))

func part(mesh:Kit,title:String,material:Material,reach:=400.,shadow:=true) -> MeshInstance3D:
	if mesh.triangles.is_empty(): return null
	var node:=mesh.bake(self,title,material,shadow)
	node.visibility_range_end=reach
	node.visibility_range_end_margin=minf(12.,reach*.04)
	return node

static func instance(parent:Node3D,mesh:Mesh,pose:Transform3D,title:String,reach:float,shadow:=true) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=title
	piece.mesh=mesh
	piece.transform=pose
	if not shadow: piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visibility_range_end=reach
	piece.visibility_range_end_margin=minf(12.,reach*.04)
	parent.add_child(piece)
	return piece

static func panel(sheet:Kit,base:Vector3,w:float,h:float,tint:Color,axes:=Basis.IDENTITY) -> void:
	var x:=axes.x*w*.5
	var y:=axes.y*h*.5
	sheet.patch(base-x-y,base+x-y,base+x+y,base-x+y,tint,axes.z)

static func normal_at(a:float) -> Vector3:
	return Vector3(sin(a),0,cos(a))

static func ring(batch:Kit,centre:Vector3,a:float,b:float,r:float,thickness:float,h:float,tint:Color,steps:int) -> void:
	var dy:=Y*h
	for j in range(steps):
		var n:=normal_at(lerpf(a,b,float(j)/steps))
		var m:=normal_at(lerpf(a,b,float(j+1)/steps))
		var p:=centre+n*(r+thickness)
		var q:=centre+m*(r+thickness)
		var u:=centre+n*r
		var v:=centre+m*r
		batch.smooth_patch(p,q,q+dy,p+dy,n,m,m,n,tint)
		if thickness>0.:
			batch.patch(u+dy,p+dy,q+dy,v+dy,tint,Y)
			batch.patch(u,v,q,p,tint.darkened(.15),-Y)
			batch.patch(u,u+dy,v+dy,v,tint.darkened(.11),-(n+m).normalized())
			if j==0: batch.patch(u,p,p+dy,u+dy,tint,n.cross(Y))
			if j==steps-1: batch.patch(v,q,q+dy,v+dy,tint,Y.cross(m))
