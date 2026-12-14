extends RefCounted
## Rounded mesh construction for the bike, headgear and articulated rider.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK

static func ellipsoid(k:Kit,c:Vector3,r:Vector3,tint:Color,ax:=Basis.IDENTITY,n:=20,m:=11) -> void:
	for i in range(m):
		var a:float=-PI*.49998+.99996*PI*i/m
		var b:float=-PI*.49998+.99996*PI*(i+1)/m
		for j in range(n):
			var d:=Vector3(sin(TAU*j/n),0.,cos(TAU*j/n))
			var e:=Vector3(sin(TAU*(j+1)/n),0.,cos(TAU*(j+1)/n))
			var p:=d*cos(a)+Y*sin(a)
			var q:=e*cos(a)+Y*sin(a)
			var u:=e*cos(b)+Y*sin(b)
			var v:=d*cos(b)+Y*sin(b)
			k.smooth_patch(c+ax*(p*r),c+ax*(q*r),c+ax*(u*r),c+ax*(v*r),ax*(p/r).normalized(),ax*(q/r).normalized(),ax*(u/r).normalized(),ax*(v/r).normalized(),tint)

static func ring(profile:Array,t:float,power:float) -> Vector3:
	return Vector3(signf(cos(t))*pow(absf(cos(t)),power)*profile[2],signf(sin(t))*pow(absf(sin(t)),power)*profile[3]+profile[1],profile[0])

static func loft(k:Kit,profiles:Array,tint:Color,power:=.73,segments:=24) -> void:
	# Ordered rings in the longitudinal plane. Each is z, y, half width,
	# half height. Normals use the adjoining ring for a shared tangent.
	var grid:=[]
	var normals:=[]
	for i in range(profiles.size()):
		var line:=PackedVector3Array()
		var ns:=PackedVector3Array()
		for j in range(segments):
			var t:=j*TAU/segments
			var point:=ring(profiles[i],t,power)
			var tangent:=ring(profiles[i],t+.021,power)-ring(profiles[i],t-.021,power)
			var slope:=ring(profiles[mini(profiles.size()-1,i+1)],t,power)-ring(profiles[maxi(0,i-1)],t,power)
			line.append(point)
			ns.append(tangent.cross(slope).normalized())
		grid.append(line)
		normals.append(ns)
	for i in range(grid.size()-1):
		for j in range(segments):
			var a:=(j+1)%segments
			k.smooth_patch(grid[i][j],grid[i][a],grid[i+1][a],grid[i+1][j],normals[i][j],normals[i][a],normals[i+1][a],normals[i+1][j],tint)
	for i in [0,-1]:
		var origin:=Vector3(0,profiles[i][1],profiles[i][0])
		for j in range(segments):
			k.tri(grid[i][j],grid[i][(j+1)%segments],origin,tint,-Z if i==0 else Z)

static func strut(n:Node3D,a:Vector3,b:Vector3,guidance:=Vector3.RIGHT) -> void:
	var d:=b-a
	var length:=d.length()
	if length<.0001:return
	var y:=d/length
	var z:=guidance.cross(y)
	if z.length_squared()<.0001:z=Z.cross(y)
	z=z.normalized()
	n.transform=Transform3D(Basis(y.cross(z),y*length,z),a)

static func rod(parent:Node3D,name1:String,r:float,c:Color,r2:float=-1.,metal:=false) -> Node3D:
	var kit:=Kit.new()
	kit.cylinder(Vector3.ZERO,Y,r,c,14,r2)
	var part:=kit.bake(parent,name1,Kit.solid(.28 if metal else .7,.457 if metal else .048))
	return part

static func bend(a:Vector3,b:Vector3,length1:float,length2:float,direction:Vector3) -> Vector3:
	# Two-link inverse kinematics. Keep the hand or foot fixed to its control.
	var length:=maxf(.001,a.distance_to(b))
	var d:=(b-a)/length
	var u:=clampf((length1*length1-length2*length2+length*length)/(2.*length),0.,length)
	var t:=direction.slide(d).normalized()
	return a+d*u+t*sqrt(maxf(.0,length1*length1-u*u))
