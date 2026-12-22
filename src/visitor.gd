extends Node3D
# NPCs are kept outside the enemy list, including while hunting.
const F=preload("res://src/forge.gd")
const Pest=preload("res://src/pest.gd")
const FRIEND=Color("77ff8b")
const AQUA=Color("38ecff")
enum { DRAGONFLY, FIREFLY, SCARAB }
const NAMES=["蜻蜓","雷光萤火虫","镜甲金龟"]
const FIRST=[2,1,2]
const INTERVAL=[20,35,45]
const FLEE_HITS=2
const NEXT_WAIT_FACTOR=.65
const STAY=[4.,6.,8.]
var species=DRAGONFLY
var stay=4.
enum { ORBIT, HUNT, EXIT, WAIT, REGROUP }

var state=ORBIT
var hits=0
var radius=.86
var last_position=Vector3.ZERO
var center=Vector3.ZERO
var phase=0.
var age=0.
var time_left=4.
var prey
var cargo
var escape_dir=Vector3.ZERO
var wings=[]
var legs=[]
var body
var segments=[]

func setup(p,preview=false):
	center=p
	stay=STAY[species]
	time_left=stay
	if preview:phase=0.
	position=orbit_point()
	last_position=position

func extend_stay():
	if state!=ORBIT or stay>STAY[species]:return
	time_left+=stay*.5
	stay*=1.5

func hunt(_g,_dt):
	pass

func orbit_point():
	var a=phase+age*1.55
	return center+Vector3(3.1*cos(a),.84*sin(a*2.),2.65*sin(a))

func befriend(duration):
	state=HUNT
	hits=0
	time_left=duration

func take_hit():
	if state!=ORBIT:return
	hits+=1
	if hits>=FLEE_HITS:depart()

func depart():
	state=EXIT
	prey=null
	time_left=2.1
	escape_dir=Vector3(1. if position.x>=0. else -1.,1.34,.64).normalized()

func advance(g,dt):
	last_position=position
	age+=dt
	if state not in [WAIT,REGROUP]:
		time_left-=dt
		if state!=EXIT and time_left<=0.:depart()
	match state:
		ORBIT:position=orbit_point()
		HUNT,WAIT,REGROUP:hunt(g,dt)
		EXIT:
			position+=escape_dir*dt*56.
			g.fx.beam(last_position,position,FRIEND if cargo else AQUA,.046,.13,.7)
	var v=position-last_position
	if v.length_squared()>.00001:
		rotation.y=lerp_angle(rotation.y,atan2(v.x,v.z),minf(1.,dt*10.))
		body.rotation.x=-.48*v.normalized().y
	animate_wings(false)
	return state==EXIT and time_left<=0.

func animate_wings(preview):
	for j in wings.size():
		wings[j].rotation.z=(-1. if j<wings.size()/2 else 1.)*(.09+(.24 if preview else .49)*sin(age*(6. if preview else 47.)+(j%2)*1.21))
	for j in 2:
		legs[j].rotation.z=(j*2-1)*(-.28 if cargo else .31)
	if cargo:
		cargo.position=Vector3.DOWN*(.53+cargo.radius*.68)
		cargo.rotation.z=.22*sin(age*12.)
