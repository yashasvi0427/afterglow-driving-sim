extends RefCounted
## One indexed mesh per material batch. All shape functions take metres.
## bake() keeps the geometry local so city blocks and wheel hubs can be instanced.
var positions := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var tex := PackedVector2Array()
var triangles := PackedInt32Array()
var xform := Transform3D.IDENTITY
var use_frame := false
const UV0 := Vector2(0,0)
const UV1 := Vector2(1,0)
const UV2 := Vector2(1,1)
const UV3 := Vector2(0,1)
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

func frame(t: Transform3D) -> void:
	xform = t
	use_frame = true

func reset_frame() -> void:
	use_frame = false
	xform = Transform3D.IDENTITY

func vertex(p: Vector3, n: Vector3, colour: Color, uv: Vector2 = UV0) -> void:
	positions.append(xform * p if use_frame else p)
	normals.append(xform.basis * n if use_frame else n)
	colors.append(colour)
	tex.append(uv)

func face(k: int, flip: bool) -> void:
	triangles.append(k)
	triangles.append(k + (1 if flip else 2))
	triangles.append(k + (2 if flip else 1))
	triangles.append(k)
	triangles.append(k + (2 if flip else 3))
	triangles.append(k + (3 if flip else 2))

func patch(a:Vector3,b:Vector3,c:Vector3,d:Vector3, tint:Color, outward:=Vector3.ZERO, u0:=UV0, u1:=UV1, u2:=UV2, u3:=UV3) -> void:
	var k := positions.size()
	var cross := (b-a).cross(d-a)
	var n := cross.normalized() if outward == Vector3.ZERO else outward
	vertex(a,n,tint,u0)
	vertex(b,n,tint,u1)
	vertex(c,n,tint,u2)
	vertex(d,n,tint,u3)
	face(k,cross.dot(n)<0)

func gradient(a:Vector3,b:Vector3,c:Vector3,d:Vector3, low:Color, high:Color, n:Vector3) -> void:
	var k := positions.size()
	vertex(a,n,low,UV0)
	vertex(b,n,low,UV1)
	vertex(c,n,high,UV2)
	vertex(d,n,high,UV3)
	face(k,(b-a).cross(d-a).dot(n)<0.0)

func tri(a:Vector3,b:Vector3,c:Vector3, tint:Color, normal:=Vector3.ZERO) -> void:
	var k := positions.size()
	var cross := (b-a).cross(c-a)
	var n := cross.normalized() if normal == Vector3.ZERO else normal
	vertex(a,n,tint,UV0)
	vertex(b,n,tint,UV1)
	vertex(c,n,tint,UV2)
	var flip := cross.dot(n)<0.0
	triangles.append(k)
	triangles.append(k + (1 if flip else 2))
	triangles.append(k + (2 if flip else 1))

func smooth_patch(a:Vector3, b:Vector3, c:Vector3, d:Vector3, n0:Vector3, n1:Vector3, n2:Vector3, n3:Vector3, tint:Color, u0:=UV0, u1:=UV1, u2:=UV2, u3:=UV3) -> void:
	var k := positions.size()
	vertex(a,n0,tint,u0)
	vertex(b,n1,tint,u1)
	vertex(c,n2,tint,u2)
	vertex(d,n3,tint,u3)
	face(k,(b-a).cross(d-a).dot(n0+n1+n2+n3)<0.0)

func box(at: Vector3, size: Vector3, tint: Color, axes:=Basis.IDENTITY, bottom := true) -> void:
	var r := axes.x * size.x * .5
	var h := axes.y * size.y * .5
	var f := axes.z * size.z * .5
	var m := at-h
	var t := at+h
	patch(m-r+f,m+r+f,t+r+f,t-r+f,tint,axes.z)
	patch(m+r-f,m-r-f,t-r-f,t+r-f,tint,-axes.z)
	patch(m+r+f,m+r-f,t+r-f,t+r+f,tint,axes.x)
	patch(m-r-f,m-r+f,t-r+f,t-r-f,tint,-axes.x)
	patch(t-r+f,t+r+f,t+r-f,t-r-f,tint,axes.y)
	if bottom:
		patch(m-r-f,m+r-f,m+r+f,m-r+f,tint.darkened(.13),-axes.y)

func beam(a:Vector3,b:Vector3,width:float,height:float,tint:Color,up:=Y) -> void:
	var axis := (b-a).normalized()
	if axis == Vector3.ZERO: return
	var side := up.cross(axis)
	if side.length_squared() < 0.0001:
		side = Z.cross(axis)
	side = side.normalized()
	box((a+b)*0.5, Vector3(width,height,a.distance_to(b)),tint,Basis(side,axis.cross(side),axis))

func cylinder(a:Vector3,b:Vector3,r:float,tint:Color,sides:=12,end_radius:=-1.0,cap:=true,smooth:=true) -> void:
	var y := (b-a).normalized()
	if y == Vector3.ZERO: return
	var x := y.cross(Z if absf(y.z)<.95 else X).normalized()
	var z := x.cross(y)
	var r2 := r if end_radius<0.0 else end_radius
	var start := x
	for i in range(1,sides+1):
		var phi := TAU*i/sides
		var finish := x*cos(phi) + z*sin(phi)
		var u := a + start*r
		var v := a + finish*r
		var w := b + finish*r2
		var q := b + start*r2
		var incline := y*(r-r2)/a.distance_to(b)
		if smooth:
			var n := (start+incline).normalized()
			var n2 := (finish+incline).normalized()
			smooth_patch(u,v,w,q,n,n2,n2,n,tint)
		else:
			patch(u,v,w,q,tint,((start+finish)*0.5+incline).normalized())
		if cap:
			tri(u,v,a,tint,-y)
			if r2 > 0: tri(q,w,b,tint,y)
		start = finish

func line(points: PackedVector3Array, radius:float, tint:Color, sides:=6) -> void:
	for i in range(points.size()-1):
		cylinder(points[i],points[i+1],radius,tint,sides,-1,false)

func torus(at: Vector3, normal: Vector3, major: float, minor: float, tint: Color, steps:=36, slices:=6) -> void:
	var a := normal.cross(Y if absf(normal.y)<.96 else Z).normalized()
	var b := normal.cross(a)
	for i in range(steps):
		var t0 := i*TAU/steps
		var t1 := (i+1)*TAU/steps
		var r0 := a*cos(t0) + b*sin(t0)
		var r1 := a*cos(t1) + b*sin(t1)
		for j in range(slices):
			var s0 := j*TAU/slices
			var s1 := (j+1)*TAU/slices
			var n0 := r0*cos(s0)+normal*sin(s0)
			var n1 := r1*cos(s0)+normal*sin(s0)
			var n2 := r1*cos(s1)+normal*sin(s1)
			var n3 := r0*cos(s1)+normal*sin(s1)
			smooth_patch(at+r0*major+n0*minor, at+r1*major+n1*minor, at+r1*major+n2*minor, at+r0*major+n3*minor,n0,n1,n2,n3,tint)

func build(material: Material = null) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if triangles.is_empty():
		return mesh
	var args := []
	args.resize(Mesh.ARRAY_MAX)
	args[Mesh.ARRAY_VERTEX] = positions
	args[Mesh.ARRAY_NORMAL] = normals
	args[Mesh.ARRAY_COLOR] = colors
	args[Mesh.ARRAY_TEX_UV] = tex
	args[Mesh.ARRAY_INDEX] = triangles
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,args)
	if material:
		mesh.surface_set_material(0,material)
	return mesh

func bake(parent: Node3D, title: String, material: Material = null, shadow:=true) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = build(material)
	if not shadow:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

static func solid(roughness:=0.8, metal:=0.0, glow:=false, both:=false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metal
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if both:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
