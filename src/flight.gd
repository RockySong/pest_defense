extends RefCounted
# One gameplay object per visible shot. Time and curves are in game units.
const Forge=preload("res://src/forge.gd")
enum { BURST, HEAVY, SEEKER, ACID, SKY, CLUSTER, STREAM, SPINE, HEX, MIST, VENOM, GUIDED, WEB, MOLTEN, SLIME }
const SIZE=[.042,.105,.059,.143,.27,.104,.034,.08,.069,.11,.105,.107,.051,.117,.16]
const COLOR=["ffbe43","ffad41","89ffe6","9aff37","ffcf57","ff8925","ff3922","ff5574","e16bff","86d9fa","83461e","ec57ff","b3edff","ff6416","c0ff37"]
const FALL=[5.6,6.3,6.4,4.3,5.2,5.8,4.6,4.6,5.1,.7,3.64,1.74,3.2,11.8,4.7]
const BURST_TIME=.16
static var spike_mesh
static var venom_mesh
static var guided_mesh
static var web_mesh
var tower_id=-1
var hostile=false
var kind
var a
var b
var position
var previous
var t=0.
var duration
var power
var r
var owner
var follow
var redirects_left=1
var guidance=1.
var direct_factor=1.
var player_launched=false
var scored_kills=0
var manual
var dead=false
var curve=0.
var radius=.79
var model
var color
var last_trail
var trail_timer=0.
var burst_age=-1.
var burst_hits
var burst_pests=0
var spine_hit=false

func _init(type,start,end,seconds,strength,area,source,lock,is_player):
	kind=type
	a=start
	b=end
	position=start
	previous=start
	last_trail=start
	duration=seconds
	power=strength
	r=area
	owner=source
	follow=lock
	manual=is_player
	player_launched=is_player
	color=Color(COLOR[kind])
	if kind==SEEKER:curve=randf_range(-2.4,2.4)

func make_spine(parent):
	if spike_mesh==null:
		var g=Forge.new()
		g.tube(Vector3.DOWN*.68,Vector3.UP*.93,.164,.004,Color("571331"),4)
		g.tube(Vector3.UP*.41,Vector3.UP*1.17,.105,.0,Color("ff9954"),2)
		for i in 5:
			var side=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)
			var tip=side*.39+Vector3.DOWN*.73
			g.tube(Vector3.UP*.25,tip,.096,.008,Color("ec3055"),4,5)
			g.tube(Vector3.UP*.14+side*.028,tip+side*.07,.046,.0,Color("ff6032"),2,5)
		g.egg(Vector3.ZERO,Vector3.ONE*.21,Color("ff594d"),2)
		spike_mesh=g.mesh()
	if kind==GUIDED and guided_mesh==null:
		var g=Forge.new()
		g.tube(Vector3.DOWN*.69,Vector3.UP*1.58,.21,.006,Color("952489"),4)
		g.egg(Vector3.ZERO,Vector3(.32,.51,.32),Color("db47ff"),2)
		for j in 4:
			var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/4.)
			g.tube(Vector3.UP*.41,d*.62-Vector3.UP*.81,.135,.009,Color("53153e"),4)
			g.rod(Vector3.DOWN*.36,d*.62-Vector3.UP*.81,.043,Color("ff779b"),2,5)
		guided_mesh=g.mesh()
	model=Forge.place(parent,guided_mesh if kind==GUIDED else spike_mesh,position,false)
	model.basis=Forge.along(b-a)

func make_web(parent):
	if web_mesh==null:
		var g=Forge.new()
		for j in 8:
			var a=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/8.)
			var b=a.rotated(Vector3.UP,TAU/8.)
			g.rod(Vector3.UP*.34,a*1.23,.023,color,2,4)
			for r in [.39,.75,1.1]:
				var h=Vector3.UP*(1.23-r)*.28
				g.rod(a*r+h,b*r+h,.014,color,2,4)
		web_mesh=g.mesh()
	model=Forge.place(parent,web_mesh,position,false)
	model.basis=Forge.along(b-a)

func make_venom(parent):
	if venom_mesh==null:
		var g=Forge.new()
		g.egg(Vector3.ZERO,Vector3.ONE*.37,Color("8b481c"),4,Basis.IDENTITY,12)
		for i in 9:
			var d=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/9.)
			g.egg(d*.313+Vector3.UP*.135*sin(i*7.),Vector3.ONE*.107,Color("cb833e"),4,Basis.IDENTITY,6)
		venom_mesh=g.mesh()
	model=Forge.place(parent,venom_mesh,position,false)

func deactivate():
	dead=true
	if is_instance_valid(model):model.queue_free()
	model=null

func sample(u):
	var point=a.lerp(b,u)
	# Falling arcs. Free rounds lose more height than guided or area effects.
	var lift=1.
	if kind==STREAM or kind==BURST:lift=.64
	point.y+=FALL[kind]*duration*duration*u*(lift-u)
	if kind==SEEKER:
		# Reach the homing section earlier without changing arrival time.
		point.x+=curve*sin(PI*minf(1.,u*guidance))
	if kind==GUIDED:
		point.x+=sin(u*TAU)*1.73*sin(u*PI)
	return point

func advance(dt):
	previous=position
	t+=dt
	if t<0:return
	position=sample(minf(t/duration,1.))
	trail_timer-=dt

func draw_trail(fx):
	var w=SIZE[kind]
	if kind==MIST:
		if trail_timer<=0.:
			fx.mist(position,1.+t/duration*1.73)
			trail_timer=.071
		return
	if is_instance_valid(model):
		model.position=position
		if previous.distance_squared_to(position)>.00001:
			model.basis=Forge.along(position-previous)*Basis(Vector3.UP,t*6.)
	if trail_timer<=0 or dead or t>=duration:
		var fast=kind==BURST or kind==STREAM
		if kind==SEEKER:
			fx.beam(last_trail,position,Color("24d8b5"),w*1.38,.23,.36)
		if kind==MOLTEN:
			fx.emit("orb",position,Color("ffdb69"),Vector3.ONE*.32,.084,-.58,1.1)
			fx.beam(last_trail,position,Color("ff3008"),.15,.24,.58)
		fx.beam(last_trail,position,color,w*(1. if manual or owner<0 or kind==SEEKER else .68),.072 if fast else .14,.82)
		if not dead and kind!=VENOM:fx.emit("orb",position,color,Vector3.ONE*w*(2.24 if fast else 1.73),.044)
		last_trail=position
		trail_timer=.02 if fast else .028
