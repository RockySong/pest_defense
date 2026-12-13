extends Node3D
const F = preload("res://src/forge.gd")

const EXTENT=1.5
var rng = RandomNumberGenerator.new()
var terrain = FastNoiseLite.new()
var nests = []
var world_env
var seed_id = 0
const REGIONS=["暮谷前哨","紫霭断崖","霜蓝林场"]
var metal = Color("243242")
var mint = Color("48faff")
var amber = Color("ff9335")
var dark = Color("131e2b")
var beacon = Color("ff3828")
var cyan = Color("248391")

func build(id):
	seed_id=id
	rng.seed=id
	terrain.seed=id
	terrain.frequency=0.044/EXTENT
	terrain.fractal_octaves=3
	lighting()
	land()
	peaks()
	forest()
	infrastructure()
	colonies()
	platform()
	dust()

func lighting():
	world_env=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	var shade=ShaderMaterial.new()
	shade.shader=preload("res://art/horizon.gdshader")
	shade.set_shader_parameter("drift",rng.randf_range(0,7))
	shade.set_shader_parameter("palette",seed_id%3)
	sky.sky_material=shade
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a7c5e2")
	env.ambient_light_energy=0.65
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.75
	env.tonemap_white=5.1
	env.glow_enabled=true
	env.glow_intensity=0.36
	env.glow_strength=0.81
	env.glow_bloom=0.012
	env.glow_hdr_threshold=1.12
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled=true
	env.fog_light_color=Color(["7ba4bb","ad85be","75afc9"][seed_id%3])
	env.fog_light_energy=0.45
	env.fog_density=0.0063/EXTENT
	env.fog_sky_affect=0.08
	env.fog_sun_scatter=0.0
	env.fog_height=1.5
	env.fog_height_density=0.13
	env.adjustment_enabled=true
	env.adjustment_contrast=1.08
	env.adjustment_saturation=1.16
	world_env.environment=env
	add_child(world_env)
	var sunlight=DirectionalLight3D.new()
	add_child(sunlight)
	sunlight.light_color=Color(["ffce97","ffac92","b8ebff"][seed_id%3])
	sunlight.light_energy=1.9
	sunlight.light_specular=0.35
	sunlight.rotation_degrees=Vector3(-23,162,0)
	sunlight.shadow_enabled=true
	sunlight.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sunlight.directional_shadow_max_distance=86*EXTENT
	sunlight.shadow_bias=0.055
	var fill=DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees=Vector3(-42,-34,0)
	fill.light_color=Color("b0d9ff")
	fill.light_energy=0.54
	fill.light_specular=0.55

func height(x,z):
	return terrain.get_noise_2d(x,z)*1.16 + 0.19*sin((x*.37+z*.12)/EXTENT)

func land():
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row=97
	for j in 63:
		for i in row:
			var x=(i-48)*2.*EXTENT
			var z=(j-51)*2.*EXTENT
			surface.add_vertex(Vector3(x,height(x,z),z))
			if i>0 and j>0:
				var a=j*row+i
				for k in [a,a-1,a-row,a-1,a-row-1,a-row]: surface.add_index(k)
	surface.generate_normals()
	var mesh=surface.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://art/soil.gdshader")
	mat.set_shader_parameter("relief",float(seed_id%750))
	mesh.surface_set_material(0,mat)
	F.place(self,mesh,Vector3.ZERO,false)

func peaks():
	# Layered silhouettes with independent, broken basalt columns.
	var g=F.new()
	for layer in 3:
		for i in 46:
			var a=rng.randf_range(-2.18,2.18)
			var d=(73+layer*42+rng.randf_range(-8,8))*EXTENT
			var h=d*rng.randf_range(.10,.29)*(0.70+0.63*abs(sin(a*1.56-.24)))
			var width=(rng.randf_range(5,17)+layer*3)*EXTENT
			var p=Vector3(sin(a)*d,-5,-cos(a)*d)
			var c=Color("334859").lerp(Color("192938"),rng.randf())
			var tip=p+Vector3(rng.randf_range(-6,6),h,0)
			g.tube(p,tip,width*1.26,width*rng.randf_range(.12,.61),c,0,6)
			for j in 4:
				var off=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*width*.8
				g.tube(p+off,tip+off-Vector3.UP*h*rng.randf_range(.05,.6),width*.52,width*.34,c.lightened(rng.randf_range(.0,.055)),0,5)
	g.finish(self,Vector3.ZERO,false)

func tree_mesh():
	var g=F.new()
	g.tube(Vector3.ZERO,Vector3.UP*6,.18,.04,Color("37282b"),0,6)
	for j in 5:
		var w=(1.63-j*.24)*rng.randf_range(.9,1.15)
		var h=1+j*1.04
		var c=Color("102f32").lerp(Color("245043"),j*.165)
		var apex=Vector3(0,h+2.55,0)
		var base=[]
		for i in 12:
			var angle=i*TAU/12.
			base.append(Vector3(cos(angle)*w,h+rng.randf_range(-.58,.17),sin(angle)*w)*(1. if i%2==0 else .76))
		for i in 12:
			g.tri(apex,base[i],base[(i+1)%12],c.lightened(rng.randf()*.04))
	return g.mesh()

func ground_detail(t):
	var g=F.new()
	if t==0:
		for j in 9:
			var a=rng.randf()*TAU
			var b=Vector3(sin(a),0,cos(a))
			var w=b.cross(Vector3.UP)*rng.randf_range(.03,.09)
			var p=b*rng.randf_range(.03,.43)
			g.tri(p-w,p+w,p*1.9+Vector3.UP*rng.randf_range(.18,.72),Color("496039").lerp(Color("90a455"),rng.randf()))
	elif t==1:
		g.egg(Vector3.ZERO,Vector3(.62,.47,.56),Color("45505a"),0,Basis(Vector3.UP,0.32),6)
		g.egg(Vector3(.4,.04,-.34),Vector3(.33,.25,.42),Color("354144"),0,Basis.IDENTITY,5)
	else:
		for j in 4:
			var b=Vector3(rng.randf_range(-.32,.32),0,rng.randf_range(-.28,.28))
			var p=b*1.37+Vector3.UP*rng.randf_range(.18,.68)
			g.tube(b,p,.043,.028,Color("274456"),0,5)
			g.egg(p,Vector3(.15,.104,.15),Color("21b5c5"),2,Basis.IDENTITY,6)
	return g.mesh()

func forest():
	for t in 3:
		var transforms=[]
		for i in 155:
			var a=rng.randf_range(-2.15,2.15)
			var d=rng.randf_range(57,94)*EXTENT
			var p=Vector3(d*sin(a),0,-d*cos(a))
			p.y=height(p.x,p.z)-.35
			var scale_factor=rng.randf_range(.6,2.14)*(.7 if abs(a-.19)<.19 else 1.)
			transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor),p))
		F.scatter(self,tree_mesh(),transforms,false)
	for t in 3:
		var transforms=[]
		for i in [2800,540,112][t]:
			var a=rng.randf_range(-1.97,1.97)
			var d=rng.randf_range(5.2,63.*EXTENT)
			var p=Vector3(d*sin(a),0,-d*cos(a))
			if abs(p.x)<2.55 or abs(abs(p.x)-abs(p.z)*.68)<1.36 or abs(abs(p.x)-abs(p.z)*1.42)<1.3: continue
			p.y=height(p.x,p.z)-.09
			var size=rng.randf_range(.37,1.32)
			if t==1 and d>46*EXTENT: size*=rng.randf_range(1,6)
			transforms.append(Transform3D(Basis(Vector3.UP,a*12.).scaled(Vector3.ONE*size),p))
		F.scatter(self,ground_detail(t),transforms,t==1)

func pylon(g,p,h):
	var top=p+Vector3.UP*h
	var width=h*.087
	for side in [-1,1]:
		var offset=Vector3.RIGHT*side*width
		g.rod(p+offset,top+offset*.37,.15,metal)
		for i in 5:
			var u=i*.2
			g.rod(p.lerp(top,u)+offset*(1.-u*.63),p.lerp(top,u+.2)-offset*(1.-(u+.2)*.63),.068,metal)
	g.box(top,Vector3(4.6,.35,.57),metal,1)
	g.box(top+Vector3.UP*.44,Vector3(1.3,.72,1.2),amber,1)
	g.rod(top,top+Vector3.UP*3.2,.078,dark)
	g.egg(top+Vector3.UP*3.2,Vector3.ONE*.19,beacon,2)
	g.box(top+Vector3(0,-.42,.3),Vector3(1.85,.09,.11),mint,2)

func infrastructure():
	var g=F.new()
	for sign_x in [-1,1]:
		var prev
		for j in 4:
			var a=sign_x*(.43+j*.39+rng.randf_range(-.09,.09))
			var p=Vector3(sin(a),0,-cos(a))*rng.randf_range(49,58)*EXTENT
			var h=rng.randf_range(9,19)
			pylon(g,p,h)
			for i in 4:
				var b=p+Vector3(rng.randf_range(-9,9),1,rng.randf_range(-4,3))
				var high=rng.randf_range(2,6)
				g.box(b,Vector3(5,high,4),metal,1)
				g.box(b+Vector3.UP*high*.5,Vector3(5.36,.36,4.21),dark,1)
				for window in 4:
					g.box(b+Vector3(-1.8+window*1.07,high*.31,2.02),Vector3(.79,.24,.03),amber if j%2 else mint,2)
			if prev!=null:
				for x in [-1.8,1.8]:
					var last=prev+Vector3.RIGHT*x
					for k in range(1,10):
						var f=k/9.
						var next=prev.lerp(p+Vector3.UP*h,f)+Vector3.RIGHT*x-Vector3.UP*2.2*sin(PI*f)
						g.rod(last,next,.047,dark,0,5)
						last=next
			prev=p+Vector3.UP*h
	# Signal spires and broken perimeter fence sections.
	for i in range(-7,8):
		var a=i*.224
		var p=Vector3(sin(a),0,-cos(a))*rng.randf_range(22,38)*EXTENT
		var rot=Basis(Vector3.UP,-a)
		if i%3!=0:
			for s in [-1,1]:
				var q=p+rot*Vector3(s*1.52,0,0)
				g.box(q,Vector3(.27,2.62,.34),metal,1,rot)
				g.box(q+Vector3.UP*1.34,Vector3(.236,.15,.23),amber,2)
			for j in 2: g.box(p+Vector3.UP*(.29+j*.43),Vector3(3.04,.22,.17),Color("687078"),1,rot)
			g.box(p+Vector3.UP*.79,Vector3(1.44,.05,.18),amber,2,rot)
	g.finish(self)

func colonies():
	var g=F.new()
	for i in 7:
		var a=(i-3)*[.305,.343,.274][seed_id%3]+rng.randf_range(-.095,.095)
		var p=Vector3(sin(a),0,-cos(a))*rng.randf_range(37.,48.)*EXTENT
		p.y=height(p.x,p.z)
		nests.append(p)
		for j in 11:
			var b=Vector3(cos(j*TAU/11.),0,sin(j*TAU/11.))
			var c=p+b*rng.randf_range(2.3,3.8)-Vector3.UP*.55
			var size=rng.randf_range(1.2,3.72)
			var tip=c+b*1.04+Vector3.UP*size
			g.tube(c,tip,1.05,.055,Color("392436"),4,6)
			g.tube(c-b*.42,tip-b*.21-Vector3.UP*.31,.52,.03,Color("ff4f18"),2,5)
			g.egg(c+b*.81+Vector3.UP*.75,Vector3(.42,.67,.43),Color("cd3b12"),4,Basis.IDENTITY,7)
		g.egg(p,Vector3(2.86,.56,2.86),Color("bf391a"),4)
	g.finish(self)

func platform():
	var g=F.new()
	g.xform.origin=Vector3(0,-2.28,0)
	g.rod(Vector3(0,-1,0),Vector3(0,2.8,0),5.6,metal,1,16)
	g.rod(Vector3(0,2.8,0),Vector3(0,2.91,0),5.63,cyan,2,16)
	g.rod(Vector3(0,2.91,0),Vector3(0,3.43,0),5.6,dark,1,16)
	for i in range(-8,9):
		var r=Basis(Vector3.UP,i*.215)
		var p=r*Vector3(0,3.37,-5.54)
		g.block(p,Vector3(1.1,.62,.46),.13,metal,1,r)
		g.box(p+Vector3.UP*.319,Vector3(.69,.021,.19),mint if i%3 else amber,2,r)
		var q=r*Vector3(0,0,-8.)
		g.box(q,Vector3(.24,1.45,.27),metal,1,r)
		g.box(q+Vector3.UP*.79,Vector3(.21,.16,.24),mint,2,r)
	g.finish(self)

func dust():
	var cloud=GPUParticles3D.new()
	var pm=ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(43.5,7,33)
	pm.gravity=Vector3(.07,.05,0)
	pm.initial_velocity_min=.24
	pm.initial_velocity_max=.87
	pm.direction=Vector3(.8,1,0)
	pm.scale_min=.3
	pm.scale_max=1.23
	cloud.process_material=pm
	cloud.lifetime=8.
	cloud.preprocess=5.
	cloud.amount=350
	cloud.visibility_aabb=AABB(Vector3(-53,-15,-45),Vector3(110,35,96))
	var g=F.new()
	g.egg(Vector3.ZERO,Vector3(.022,.038,.021),Color("ffb532"),2,Basis.IDENTITY,5)
	cloud.draw_pass_1=g.mesh()
	cloud.position=Vector3(0,5,-37)
	add_child(cloud)
