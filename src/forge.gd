extends RefCounted
# Batch procedural geometry into a few indexed surfaces per animated part.
const STONE = 0
const STEEL = 1
const LIGHT = 2
const MEMBRANE = 3
const SHELL = 4
const LANTERN = 5
const UP = Vector3.UP
const TAU_F = TAU
static var mats = {}
static var primitives = {}
static var halo_mesh
var parts = {}
var xform = Transform3D.IDENTITY

static func material(k):
	if mats.has(k): return mats[k]
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if k == STEEL:
		m.metallic = 0.47
		m.roughness = 0.36
	if k == SHELL:
		m.metallic = 0.31
		m.roughness = 0.27
		m.rim_enabled = true
		m.rim = 0.44
		m.rim_tint = 0.38
	if k == LIGHT or k == LANTERN:
		var sh = Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 tint;
void vertex(){ tint=pow(COLOR.rgb,vec3(2.2)); }
"""
		if k == LANTERN:
			sh.code += """
instance uniform float radiance = 0.15;
void fragment(){ ALBEDO=tint*radiance*(0.42+0.58*abs(dot(NORMAL,VIEW))); }"""
		else:
			sh.code += "void fragment(){ ALBEDO=tint*3.8; }"
		var sm = ShaderMaterial.new()
		sm.shader = sh
		mats[k] = sm
		return sm
	if k == MEMBRANE:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.19
		m.rim_enabled = true
		m.rim = 1.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats[k] = m
	return m

# A soft additive halo remains visible in the atlas and with post-processing off.
static func lantern_halo(parent,at,radius,tint):
	if halo_mesh==null:
		halo_mesh=QuadMesh.new()
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://src/lantern_halo.gdshader")
		halo_mesh.material=mat
	var halo=place(parent,halo_mesh,at,false)
	halo.scale=Vector3.ONE*radius
	halo.extra_cull_margin=radius*3.
	halo.set_instance_shader_parameter("tint",tint)
	return halo

func bucket(k):
	if not parts.has(k): parts[k] = [[],[],[],[]]
	return parts[k]

func tri(a,b,c,col,k=0):
	var ar = bucket(k)
	var n = (c-a).cross(b-a).normalized()
	var base = ar[0].size()
	for p in [a,b,c]:
		ar[0].append(xform*p)
		ar[1].append(xform.basis*n)
		ar[2].append(col)
	ar[3].append_array([base,base+1,base+2])

func quad(a,b,c,d,col,k=0):
	tri(a,b,c,col,k)
	tri(a,c,d,col,k)

func shape(key,meshgen,p,s,r,col,k):
	if not primitives.has(key):
		primitives[key] = meshgen.call().get_mesh_arrays()
	var arr = primitives[key]
	var ar = bucket(k)
	var mat = xform.basis*r*Basis.from_scale(s)
	var normal = mat.inverse().transposed()
	var center = xform*p
	var base = ar[0].size()
	var verts = arr[Mesh.ARRAY_VERTEX]
	var norms = arr[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		ar[0].append(mat*verts[i]+center)
		ar[1].append((normal*norms[i]).normalized())
		ar[2].append(col)
	for i in arr[Mesh.ARRAY_INDEX]:
		ar[3].append(i+base)

func box(p,s,c,k=0,r=Basis.IDENTITY):
	shape("box",func(): return BoxMesh.new(),p,s,r,c,k)

func egg(p,s,c,k=4,r=Basis.IDENTITY,q=10):
	shape("o"+str(q),func():
		var m = SphereMesh.new()
		m.radial_segments=q
		m.rings=int(q*0.56)
		return m,p,s*2.0,r,c,k)

static func along(v):
	var d = v.normalized()
	var a = (Vector3.FORWARD if abs(d.z)<0.9 else Vector3.RIGHT).cross(d).normalized()
	return Basis(a,d,a.cross(d))

func tube(a,b,width,end_width,c,k=0,q=8):
	var d=b-a
	if d.length_squared()<0.0000001: return
	var ratio=snappedf(end_width/width,0.01)
	shape("t%d_%s"%[q,ratio],func():
		var m=CylinderMesh.new()
		m.radial_segments=q
		m.rings=0
		m.height=1
		m.bottom_radius=1
		m.top_radius=ratio
		return m,(a+b)*0.5,Vector3(width,d.length(),width),along(d),c,k)

func rod(a,b,w,c,k=1,q=8):
	tube(a,b,w,w,c,k,q)

# Chamfered housing. Profile runs around the front face, extrusion along Z.
func block(p,s,cut,c,k=1,rot=Basis.IDENTITY):
	var x=s.x*0.5
	var y=s.y*0.5
	var h=Vector3(0,0,s.z*0.5)
	var f=min(cut,min(x,y)*0.95)
	var v=[Vector3(-x+f,y,0),Vector3(x-f,y,0),Vector3(x,y-f,0),Vector3(x,-y+f,0),Vector3(x-f,-y,0),Vector3(-x+f,-y,0),Vector3(-x,-y+f,0),Vector3(-x,y-f,0)]
	for i in 8:
		var a=v[i]
		var b=v[(i+1)%8]
		tri(p+rot*h,p+rot*(a+h),p+rot*(b+h),c,k)
		tri(p-rot*h,p+rot*(b-h),p+rot*(a-h),c,k)
		quad(p+rot*(a+h),p+rot*(a-h),p+rot*(b-h),p+rot*(b+h),c,k)

func mesh():
	var m = ArrayMesh.new()
	for k in parts:
		var arr=[]
		arr.resize(Mesh.ARRAY_MAX)
		var a=parts[k]
		arr[Mesh.ARRAY_VERTEX]=PackedVector3Array(a[0])
		arr[Mesh.ARRAY_NORMAL]=PackedVector3Array(a[1])
		arr[Mesh.ARRAY_COLOR]=PackedColorArray(a[2])
		arr[Mesh.ARRAY_INDEX]=PackedInt32Array(a[3])
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		m.surface_set_material(m.get_surface_count()-1,material(k))
	parts.clear()
	return m

static func place(parent,m,p=Vector3.ZERO,shadows=true):
	var node=MeshInstance3D.new()
	node.mesh=m
	node.position=p
	if not shadows: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func finish(parent,p=Vector3.ZERO,shadows=true):
	return place(parent,mesh(),p,shadows)

static func scatter(parent,m,transforms,shadows=true):
	if transforms.is_empty(): return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=m
	mm.instance_count=transforms.size()
	for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
	var inst=MultiMeshInstance3D.new()
	inst.multimesh=mm
	if not shadows: inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst
