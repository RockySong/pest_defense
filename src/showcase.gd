extends SubViewport

# The specimen has its own camera, light rig and world. Never tick a combat AI here.
const Pest=preload("res://src/pest.gd")
const Dragonfly=preload("res://src/dragonfly.gd")
const SupportBug=preload("res://src/support_bug.gd")
const Tower=preload("res://src/tower.gd")
const F=preload("res://src/forge.gd")
var camera=Camera3D.new()
var pivot=Node3D.new()
var model
var actor
var family
var frame_size=5.
var yaw=0.
var pitch=0.
var zoom=1.
var spinning=true
var dragging=false
var hold=0.
var bounds=AABB()

func _ready():
	size=Vector2i(1218,687)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(pivot)
	add_child(camera)
	camera.position.z=30.
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ccdfee")
	env.ambient_light_energy=.72
	camera.environment=env
	lamp(Vector3(-38,-32,0),Color("ffebc9"),1.5)
	lamp(Vector3(-19,138,0),Color("6adfff"),2.15)
	lamp(Vector3(18,54,0),Color("a3cdff"),.78)

func lamp(angles,col,energy):
	var l=DirectionalLight3D.new()
	add_child(l)
	l.rotation_degrees=angles
	l.light_color=col
	l.light_energy=energy

func exhibit(group,index):
	if model:model.free()
	family=group
	model=Node3D.new()
	pivot.add_child(model)
	match group:
		1:
			actor=Pest.new()
			model.add_child(actor)
			actor.setup(index,1.,true)
		2:
			actor=Dragonfly.new() if index==0 else SupportBug.new(index)
			model.add_child(actor)
			actor.setup(Vector3.ZERO,true)
			actor.position=Vector3.ZERO
		3:
			actor=Tower.new()
			model.add_child(actor)
			actor.install(index,model)
			actor.position=Vector3.ZERO
			turret_stand()
		4:
			actor=skill_model(index)
	bounds=AABB()
	measure(model,Transform3D.IDENTITY)
	model.position=-bounds.get_center()
	var s=bounds.size
	frame_size=maxf(s.y*1.31,maxf(s.x,s.z)*.83)
	if group==1 and actor.flying:
		model.position.y-=s.y*.09
		frame_size*=1.08
		if index==Pest.SPITTER:frame_size*=1.1
	elif group==1:
		# Leave room below the body for an extended leg during a full turn.
		model.position.y+=s.y*.065
		match index:
			Pest.MITE,Pest.APHID:frame_size*=1.26
			Pest.RAT,Pest.CATERPILLAR:frame_size*=.94
			_:frame_size*=1.13
	elif group==2 and index==0:
		model.position.y-=s.y*.2
		frame_size*=.91
	elif group==4:
		frame_size*=1.06 if index==0 else .79
	reset_view()

func measure(node,parent_pose):
	var pose=parent_pose*node.transform
	if node is MeshInstance3D and node.visible:
		var part=pose*node.get_aabb()
		bounds=bounds.merge(part) if bounds.has_surface() else part
	for child in node.get_children():measure(child,pose)

func reset_view():
	yaw=2.27 if family==3 else .85
	pitch=.32 if family==3 else .23
	if family==1 and actor.kind==Pest.MOTH:yaw=.28
	if family==1 and actor.kind==Pest.SPITTER:
		pitch=.43
		yaw=.55
	if family==1 and actor.kind==Pest.ROACH:
		pitch=.48
		yaw=.65
	zoom=1.
	hold=0.
	dragging=false
	orient()

func orient():
	pivot.basis=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,yaw)
	camera.size=frame_size/zoom

func drag(delta):
	yaw+=delta.x*.009
	pitch=clampf(pitch+delta.y*.009,-PI*.5,PI*.5)
	hold=2.5
	orient()

func magnify(factor):
	zoom=clampf(zoom*factor,.5,3.)
	orient()

func tick(dt):
	if dragging or not spinning:return
	hold=maxf(0.,hold-dt)
	if hold>0.:return
	yaw+=dt*.245
	orient()
	match family:
		1:
			actor.animate(dt if actor.kind==Pest.ANT else dt*.29,true)
			if actor.flying and actor.kind!=Pest.MOTH:
				for j in 2:
					actor.wings[j].rotation.z=(2*j-1)*(.18+.25*sin(actor.clock*15.))
		2:
			actor.age+=dt
			actor.animate_wings(true)
		3:
			for rotor in actor.rotors:rotor.rotate_object_local(Vector3.BACK,dt*.65)

# A cutaway of the station keeps the guns visible from both sides.
func turret_stand():
	actor.mount.position=Vector3(0,-1.25,-.94)
	actor.mount.scale=Vector3(.63,.105,.63)
	var g=F.new()
	var p=Vector3(0,-1.34,-.94)
	g.tube(p,p+Vector3.UP*.26,1.32,1.04,actor.steel,F.STEEL,12)
	g.rod(p+Vector3.UP*.26,p+Vector3.UP*.31,1.06,actor.accent,F.LIGHT,12)
	g.block(Vector3(0,-.86,-.91),Vector3(2.48,.45,1.04),.12,actor.dark)
	g.block(Vector3(0,-.63,-.67),Vector3(1.12,.78,1.02),.14,actor.paint)
	g.block(Vector3(0,-.26,-.64),Vector3(.76,.22,.75),.08,actor.steel)
	g.box(Vector3(0,-.25,-1.026),Vector3(.49,.081,.04),actor.accent,F.LIGHT)
	for j in 5:
		g.box(Vector3(0,-.54+j*.047,-.15),Vector3(.72,.022,.05),actor.dark,F.STEEL)
	for side in [-1,1]:
		var joint=Vector3(1.17*side,-.73,-1.1)
		var v=Vector3.RIGHT*side
		g.rod(joint,joint+v*.26,.29,actor.steel,F.STEEL,12)
		g.rod(joint+v*.26,joint+v*.29,.22,actor.dark,F.STEEL,12)
		g.rod(joint+v*.29,joint+v*.3,.12,actor.accent,F.LIGHT,12)
	for j in 12:
		var r=Basis(Vector3.UP,TAU*j/12.)
		g.box(p+r*Vector3(0,-.31,1.3),Vector3(.49,.4,.064),actor.steel,F.STEEL,r)
		g.box(p+r*Vector3(0,-.27,1.34),Vector3(.26,.062,.03),actor.accent,F.LIGHT,r)
	g.finish(model,Vector3.ZERO,false)

# The three area effects have no persistent mesh in combat. Build collectible
# miniatures with the same palette and materials as the guns and projectiles.
func skill_model(index):
	var g=F.new()
	var metal=Color("385068")
	var gold=Color("ffad36")
	if index==0:
		var violet=Color("aa51ff")
		g.egg(Vector3.ZERO,Vector3.ONE*.67,Color("6627a3"),F.SHELL)
		g.egg(Vector3.ZERO,Vector3.ONE*.91,Color(.79,.38,1.,.26),F.MEMBRANE)
		for j in 3:
			var tilt=Basis(Vector3.UP,j*TAU/3.)*Basis(Vector3.RIGHT,.77)
			for i in 48:
				var a=tilt*Vector3.RIGHT.rotated(Vector3.UP,i*TAU/48.)*1.56
				var b=tilt*Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/48.)*1.56
				g.rod(a,b,.045,gold if i%12<4 else violet,F.STEEL if i%12<4 else F.LIGHT)
				if i%16==0:g.egg(a,Vector3.ONE*.125,gold,F.LIGHT)
		for i in 8:
			var v=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)
			g.rod(v*.72+Vector3.DOWN*.28,v*.72+Vector3.UP*.28,.046,violet,F.LIGHT)
	else:
		var accent=gold if index==1 else Color("28e8ce")
		capsule(g,Vector3.ZERO,1.,accent,metal)
		if index==2:
			for j in 8:
				var center=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/8.)*1.12
				capsule(g,center+Vector3.DOWN*(.56+.43*(j%2)),.39,accent,metal)
	var item=g.finish(model,Vector3.ZERO,false)
	if index>0:item.rotation.z=-.54
	return item

func capsule(g,p,s,accent,metal):
	var v=Vector3.UP*s
	g.rod(p-v*.83,p+v*.95,.43*s,Color("e3ede8"),F.STEEL,12)
	g.tube(p-v*1.7,p-v*.83,.055*s,.43*s,accent,F.STEEL,12)
	for y in [-.82,.17,.76]:
		g.rod(p+v*y,p+v*(y+.15),.448*s,metal,F.STEEL,12)
	g.rod(p+v*.32,p+v*.41,.452*s,accent,F.LIGHT,12)
	g.tube(p+v*.95,p+v*1.37,.37*s,.49*s,metal,F.STEEL,12)
	g.tube(p+v*1.38,p+v*1.86,.36*s,.03*s,accent,F.LIGHT)
	for j in 4:
		var side=Vector3.RIGHT.rotated(Vector3.UP,j*PI*.5)*s
		g.tri(p+v*.29+side*.4,p+v*1.32+side*.85,p+v*1.1+side*.28,accent,F.STEEL)
		g.rod(p+v*.29+side*.4,p+v*1.32+side*.85,.045*s,metal)
