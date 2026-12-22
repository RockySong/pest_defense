extends Node3D
const F = preload("res://src/forge.gd")
const Colony=preload("res://src/colony.gd")
const BODY_SCALE=.67
const MOTH_FACTOR=1.5
const MOTH_STANDOFF=10.5*MOTH_FACTOR
const MOTH_WINDUP_DISTANCE=1.9*MOTH_FACTOR
const MOTH_REACH=MOTH_STANDOFF+MOTH_WINDUP_DISTANCE
const ANT_SPEED_FACTOR=1.67
const ANT_ROLL_RADIUS=.52
const ANT_BREATH_PERIOD=.8
# Airborne locusts launch venom when closer than this to their ground objective (was 26, -20%).
const LOCUST_RANGE=26.*.8
# Pests fighting charmed pests with HEX bolts: half the old damage, range = 0.8x the moth's reach.
const DUEL_DAMAGE_FACTOR=.25
const HEX_RANGE=MOTH_REACH*0.8
# Top of the central amber panel on the core's rim (Valley.platform).
const CORE_EDGE=Vector3(0,1.42,-5.54)
const PROBOSCIS_TIP=Vector3(0,-.74,3.4)
const DASH_TIME=.49
const BITE_TIME=.105
const ESCAPE_TIME=1.58
enum MosquitoMove { WEAVE, DASH, BITE, ESCAPE }
enum { HORNET, BEETLE, RAT, SPITTER, MITE, QUEEN, CATERPILLAR, MOSQUITO, MOTH, ANT, LOCUST, MIDGE, KILLER_BEE, SCORPION, APHID, ROACH }
const NAMES = ["裂颚黄蜂","重甲锹虫","棘背巨鼠","蚀液毒蝇","疾行蛛","渊甲虫后","巨型刺毛虫","赤腹母蚊","幻尘巨蛾","熔腹自爆蚁","变异蝗虫","耿直小咬","大型杀人蜂","剧毒蝎","弹蚜甜点","不死小强"]
const CHARM_IMMUNE=[QUEEN,MIDGE]
const BEETLE_HP=485.
const HEALTH = [128.,BEETLE_HP,388.,205.,93.,5700.,320.,149.,540.,81.,145.,30.,BEETLE_HP*2.,820.,52.,160.]
const SPEED = [4.7,1.68,7.3,2.63,6.4,1.12,2.36,3.64,2.16*MOTH_FACTOR,6.023*ANT_SPEED_FACTOR,4.13,6.3,10.4,5.65,2.48,5.3]
const DAMAGE = [24.,58.,29.,38.,19.,84.,34.,31.,0.,62.,19.,22.,56.,46.,0.,22.]
const SIZE = [.69,1.34,1.74,.88,.73,2.35,1.11,1.03,1.78,.97,1.13,.44,1.66,1.31,.58,.85]
const RADII = [.79,1.75,1.98,1.09,.79,3.18,1.23,1.13,3.12,.95,1.18,.49,2.02,1.98,.72,1.]
const GNAW_PERIOD=.62
const GNAW_DAMAGE=12.
const WEB_RANGE=26.
const LIFT = [0.,.91,.85,0.,.87,1.04,.89,0.,0.,.79,.77,0.,0.,.89,.91,.6]
const SCORE = [80,160,90,130,70,1200,155,115,200,95,120,40,420,360,45,110]
const FEIGN_TIME=4.
const FINISH_HP=50.
const REVIVE_FRACTION=.6
const RAGE_SPEED=1.8

# The group survives its first casualty. It holds no references to the pests.
class MidgeGroup:
	var alive:int
	var detonated=false

	func _init(size:int):
		alive=size

var midge_group:MidgeGroup
static var library={}
static var hit_material
static var ally_material
var kind=0
var hp=1.0
var max_hp=1.
var move_speed=1.
var radius=1.
var cooldown=0.
var meal_timer=0.
var healed=0.
var heal_time=0.
var slime_target=-1
var target=Vector3.ZERO
var altitude=0.
var flying=false
var sway=0.
var clock=0.
var phase=0.
var charmed=0.
var cross_hits={}
var stunned=0.
var recent=0.
var pulse=0.
var dead=false
var feign_left=0.
var revived=false
var thorax
var claws=[]
var feelers=[]
var wings=[]
var tail
var segments=[]
var head_glow
var abdomen_halo
var air_time=0.
var airborne=true
var jump_phase=0.
var jumps_left=0
var summon_timer=3.
var stinger_timer=2.4
var mist_target=-1
var web_timer=0.
var gnawing=false
var flight_center=Vector3.ZERO
var mosquito_move=MosquitoMove.WEAVE
var move_time=0.
var leg_start=Vector3.ZERO
var leg_end=Vector3.ZERO
var escape_side=Vector3.RIGHT
var charge=0.
var roll=0.
var last_position=Vector3.ZERO
var shell=Color("222235")
var joint=Color("120f22")
var bone=Color("ffdf94")
var hot=Color("ff2b0b")
var gold=Color("f9971f")

func setup(t,strength=1.,preview=false):
	kind=t
	flying=t in [HORNET,SPITTER,MOSQUITO,MOTH,LOCUST,MIDGE,KILLER_BEE]
	max_hp=HEALTH[t]*(1. if t==MIDGE else strength)
	hp=max_hp
	radius=RADII[t]*BODY_SCALE
	move_speed=SPEED[t]*(1. if preview else randf_range(.88,1.15))
	phase=0. if preview else randf()*TAU
	altitude=6. if preview else randf_range(4.5,10.2)
	cooldown=1. if preview else randf_range(.3,1.25)
	if not library.has(t): craft()
	var models=library[t]
	scale=Vector3.ONE*SIZE[t]*BODY_SCALE
	thorax=F.place(self,models[0])
	if t==ANT:
		abdomen_halo=F.lantern_halo(thorax,Colony.ANT_ABDOMEN,.86,Color("ff981e"))
		light_abdomen()
	for j in (6 if t==ROACH else 2):
		claws.append(F.place(thorax,models[1+j]))
		if flying: wings.append(F.place(thorax,models[3+j],Vector3((2*j-1)*.32,.36,.16),false))
	if t==ROACH:
		for j in 2:feelers.append(F.place(thorax,models[7+j],Vector3(.26*(2*j-1),.29,1.34)))
	if t==CATERPILLAR:
		for i in 7:
			var part=F.place(self,models[3+i%2])
			part.scale=Vector3.ONE*(1.-.011*i*i)
			segments.append(part)
		head_glow=F.place(thorax,models[5],Vector3(0,.87,.36),false)
		head_glow.visible=false
		undulate()
	if t==RAT: tail=F.place(thorax,models[3],Vector3(0,.06,-1.15))
	if t==SCORPION:
		tail=F.place(thorax,models[3],Vector3(0,.12,-1.29))
		for p in Colony.TAIL_PATH:
			var hit=Node3D.new()
			tail.add_child(hit)
			hit.position=p
			hit.scale=Vector3.ONE*.52
			segments.append(hit)
	if hit_material==null:
		hit_material=overlay(Color(1,.59,.23,.57))
		ally_material=overlay(Color(.53,.065,1,.48))


func overlay(col):
	var m=StandardMaterial3D.new()
	m.albedo_color=col
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	return m

func craft():
	var g=F.new()
	match kind:
		HORNET: build_hornet(g)
		SPITTER: Colony.bottle_fly(g)
		BEETLE,QUEEN: build_beetle(g)
		RAT: build_rat(g)
		MITE: build_spider(g)
		CATERPILLAR: build_larva(g)
		MOSQUITO: build_mosquito(g)
		MOTH: Colony.moth(g)
		ANT: Colony.ant(g)
		LOCUST: Colony.locust(g)
		MIDGE: Colony.midge(g)
		KILLER_BEE: Colony.killer_bee(g)
		SCORPION: Colony.scorpion(g)
		APHID: Colony.aphid(g)
		ROACH: Colony.roach(g)
	var meshes=[g.mesh()]
	if kind==ROACH:
		for i in 6:
			Colony.roach_leg(g,i)
			meshes.append(g.mesh())
		for s in [-1,1]:
			Colony.roach_feeler(g,s)
			meshes.append(g.mesh())
		library[kind]=meshes
		return
	for side in [-1,1]:
		build_legs(g,side)
		meshes.append(g.mesh())
	if flying:
		for side in [-1,1]:
			build_wing(g,side)
			meshes.append(g.mesh())
	if kind==RAT:
		var p=Vector3.ZERO
		for i in 11:
			var q=Vector3(.42*sin(i*.56),-.55*sin(i*.34),-.24*(i+1))
			g.tube(p,q,.105-i*.007,.097-i*.007,Color("b16867"),4)
			p=q
		meshes.append(g.mesh())
	if kind==SCORPION:
		Colony.scorpion_tail(g)
		meshes.append(g.mesh())
	if kind==CATERPILLAR:
		for i in 2:
			build_segment(g,i)
			meshes.append(g.mesh())
		g.egg(Vector3.ZERO,Vector3.ONE*.32,Color("ffb33f"),2)
		meshes.append(g.mesh())
	library[kind]=meshes

func build_hornet(g):
	var color=gold
	var glow=hot
	var black=Color("1c192c")
	g.egg(Vector3.ZERO,Vector3(.56,.56,.8),black,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,.14,.18),Vector3(.58,.49,.57),color)
	g.egg(Vector3(0,.42,.0),Vector3(.31,.28,.66),black)
	g.egg(Vector3(0,-.09,.89),Vector3(.65,.59,.54),black,4,Basis.IDENTITY,16)
	# Segmented, hooked abdomen
	for j in 7:
		var f=j/6.
		var p=Vector3(0,-.14-.64*f*f,-.72-1.51*f)
		var size=.39+.31*sin(f*PI)-.19*f
		g.egg(p,Vector3(size,size,.43),[black,color,black,color,black,color,black][j],4,Basis(Vector3.RIGHT,-f*.49),14)
		for s in [-1,1]:
			if j%2==1: g.egg(p+Vector3(s*size*.87,.08,0),Vector3(.084,.18,.12),glow,2)
	g.tube(Vector3(0,-.68,-2.23),Vector3(0,-1.75,-2.53),.21,0.,bone,4)
	for side in [-1,1]:
		var s=float(side)
		var r=Basis(Vector3.FORWARD,-s*.54)
		var eye=Vector3(s*.38,.025,1.23)
		g.egg(eye,Vector3(.239,.35,.164),Color("9f111d"),4,r,14)
		g.egg(eye+Vector3(0,-.036,.058),Vector3(.19,.272,.133),glow,2,r,12)
		g.egg(eye+Vector3(.033,.092,.17),Vector3(.046,.052,.025),bone,2)
		g.tube(Vector3(s*.06,.16,1.31),Vector3(s*.74,.52,1.0),.128,.018,color,4)
		g.tube(Vector3(s*.15,.28,1.12),Vector3(s*.45,.89,1.39),.062,.04,black,4)
		g.tube(Vector3(s*.45,.89,1.39),Vector3(s*.94,1.07,1.61),.046,.009,black,4)
		g.egg(Vector3(s*.94,1.07,1.61),Vector3.ONE*.045,glow,2)
		g.tube(Vector3(s*.47,-.31,1.1),Vector3(s*.36,-.62,1.57),.19,.115,color,4)
		g.tube(Vector3(s*.36,-.62,1.57),Vector3(s*.044,-.71,1.82),.12,.004,bone,4)
		g.tube(Vector3(s*.36,-.62,1.57),Vector3(s*.13,-.49,1.58),.071,.001,bone,4)
		for i in 3:
			g.tube(Vector3(s*(.12+i*.085),-.36,1.32),Vector3(s*(.08+i*.073),-.57,1.49),.046,.002,bone,4)

func build_wing(g,s):
	if kind==SPITTER:
		Colony.bottle_wing(g,s)
		return
	if kind==MOTH:
		Colony.moth_wing(g,s)
		return
	if kind==LOCUST:
		Colony.locust_wing(g,s)
		return
	if kind in [MOSQUITO,MIDGE]:
		var v=[Vector3.ZERO,Vector3(1.62*s,.32,.13),Vector3(s*3.05,.4,-.33),Vector3(s*3.23,.37,-.61),Vector3(s*2.94,.32,-.83),Vector3(s*1.82,.18,-.84),Vector3(s*.65,0,-.48)]
		var mid=Vector3(1.56*s,.23,-.31)
		for j in v.size():
			var q=v[(j+1)%v.size()]
			g.tri(mid,v[j],q,Color(.52,.87,1.,.44 if j%2==0 else .25),3)
			g.rod(v[j],q,.017,Color("544867"),1,5)
			g.rod(mid,q,.009,Color("625f76"),1,4)
		return
	for j in 2:
		var base=Vector3(0,0,-.09*j)
		var end=Vector3(s*(2.58-.72*j),.26+.08*j,-.43-j*.98)
		var mid=base.lerp(end,.46)+Vector3(0,.074,.04)
		var e=Vector3(s*(2.28-.92*j),.21,-.94-j*.91)
		var b=Vector3(s*(1.12-.46*j),.06,-.82-j*.59)
		var outline=[base,mid,end,e,b]
		var center=(mid+b)*.5
		for i in 5:
			var a=outline[i]
			var q=outline[(i+1)%5]
			g.tri(center,a,q,Color(.53,.89,.94,.46 if i%2 else .33),3)
			g.rod(a,q,.023 if i<2 else .011,Color("46515b"),1,5)
			g.rod(center,q,.009,Color("76786a"),1,5)
		g.rod(base,end,.011,Color("fff5a1"),3,5)

func build_beetle(g):
	var queen=kind==QUEEN
	var armor=Color("922e46") if queen else Color("245164")
	var seam=Color("fd3922") if queen else Color("ff7825")
	g.egg(Vector3(0,.11,-.44),Vector3(1.01,.85,1.27),joint)
	g.egg(Vector3(0,.14,.48),Vector3(1.02,.73,.79),shell)
	g.egg(Vector3(0,-.027,1.16),Vector3(.73,.51,.51),joint)
	for s in [-1,1]:
		g.egg(Vector3(.46*s,.36,-.52),Vector3(.62,.79,1.29),armor,4,Basis(Vector3.FORWARD,s*.22),14)
		g.egg(Vector3(.45*s,.35,.64),Vector3(.61,.52,.74),armor,4)
		g.egg(Vector3(s*.42,.014,1.51),Vector3(.21,.104,.13),seam,2,Basis(Vector3.FORWARD,-s*.4))
		for i in 4:
			var p=Vector3(s*(.89-i*.06),.59,.33-i*.47)
			g.tube(p,p+Vector3(s*.49,.52,-.3)*(1.5 if queen else 1.),.22,.01,bone if queen else shell,4)
			g.egg(p+Vector3(.077*s,.099,.07),Vector3(.136,.105,.162),seam,2)
		g.tube(Vector3(.42*s,-.22,1.35),Vector3(.76*s,-.16,2.02),.228,.14,armor,4)
		g.tube(Vector3(.76*s,-.16,2.02),Vector3(.24*s,.07,2.46),.165,0.,bone,4)
		g.tube(Vector3(.74*s,-.16,2.03),Vector3(.32*s,-.11,1.98),.093,0.,bone,4)
	g.tube(Vector3(0,.18,1.34),Vector3(0,.61,2.1),.29,.164,shell,4)
	g.tube(Vector3(0,.61,2.1),Vector3(0,1.37,2.32),.16,0.,bone,4)
	if queen:
		for i in 5:
			var p=Vector3((i-2)*.3,.82,-.38)
			g.tube(p,p+Vector3((i-2)*.41,1.58-abs(i-2)*.22,-.34),.255,.012,Color("ff732d"),4)
		g.egg(Vector3(0,.71,.99),Vector3(.32,.28,.31),hot,2)
		
func build_rat(g):
	var hide=Color("664548")
	var ear=Color("c26965")
	g.egg(Vector3(0,.19,-.54),Vector3(.76,.82,1.19),hide,0)
	g.egg(Vector3(0,.03,.52),Vector3(.7,.71,.97),Color("775450"),0)
	g.tube(Vector3(0,.14,.85),Vector3(0,-.28,1.93),.63,.21,hide,0,12)
	g.egg(Vector3(0,-.27,1.92),Vector3(.24,.138,.15),joint)
	g.egg(Vector3(0,-.46,1.56),Vector3(.25,.17,.39),Color("9a5052"))
	for s in [-1,1]:
		var r=Basis(Vector3.FORWARD,s*.36)
		g.egg(Vector3(s*.59,.62,.66),Vector3(.33,.414,.147),hide,0,r)
		g.egg(Vector3(s*.598,.65,.742),Vector3(.26,.333,.115),ear,0,r)
		g.egg(Vector3(s*.39,.185,1.31),Vector3(.18,.103,.174),hot,2,Basis(Vector3.FORWARD,-s*.63))
		g.tube(Vector3(s*.17,-.37,1.81),Vector3(s*.117,-.78,2.02),.09,.021,bone,4)
		for j in 4: g.rod(Vector3(s*.19,-.31,1.73),Vector3(s*.93,j*.111-.42,1.3+j*.13),.014,bone,0,4)
		for j in 7:
			var p=Vector3(s*.45,.51,.82-j*.32)
			g.tube(p,p+Vector3(s*.33,.49,-.51),.19,.0,Color("372836"),0,5)
			g.egg(p+Vector3(s*.14,.058,-.044),Vector3(.097,.11,.095),hot,2)
	for i in 5:
		g.tube(Vector3(0,.58,.57-.43*i),Vector3(0,1.39,.12-.5*i),.18,0.,bone,0,5)

func build_spider(g):
	g.egg(Vector3(0,.28,-.57),Vector3(.71,.66,.91),Color("5e274a"))
	g.egg(Vector3(0,.05,.43),Vector3(.63,.54,.64),shell)
	for s in [-1,1]:
		for i in 3:
			g.egg(Vector3(s*(.15+i*.166),.13+i*.055,1.-i*.095),Vector3.ONE*(.136-i*.024),hot,2)
			g.tube(Vector3(s*.31,.33,-.28-i*.25),Vector3(s*.5,.98,-.46-i*.34),.145,.01,Color("e42c51"),4)
		g.tube(Vector3(s*.34,-.17,.8),Vector3(s*.31,-.37,1.29),.21,.14,Color("ab3145"),4)
		g.tube(Vector3(s*.31,-.37,1.29),Vector3(s*.16,-.67,1.21),.14,0.,bone,4)

func build_legs(g,s):
	if kind in [MOTH,ANT,LOCUST]:
		Colony.legs(g,s,kind==MOTH,kind==LOCUST)
		return
	if kind in [MOSQUITO,MIDGE]:
		for j in 3:
			var knee=Vector3(s*(1.28+.32*sin(j*2.)),.18-j*.24,1.4-1.35*j)
			var foot=Vector3(s*(1.7-.21*j),-1.56+.15*j,1.45-1.91*j)
			var root=Vector3(.24*s,-.07,.41-.34*j)
			g.tube(root,knee,.084,.052,shell,4)
			g.egg(knee,Vector3.ONE*.088,bone)
			g.tube(knee,foot,.047,.024,joint,4)
			for n in 3:
				g.rod(knee.lerp(foot,.15+.27*n),knee.lerp(foot,.22+.27*n),.05,Color("e0f2ea"),4,6)
			g.tube(foot,foot+Vector3(-.37*s,-.36,-.25),.036,0.,joint,4)
		return
	if kind==CATERPILLAR:
		for j in 2:
			var a=Vector3(s*.47,-.31,.5-.65*j)
			g.tube(a,a+Vector3(s*.53,-.29,.19),.19,.123,shell,4)
			g.tube(a+Vector3(s*.53,-.29,.19),a+Vector3(s*.46,-.62,.38),.13,.018,bone,4)
		return
	var n=4 if kind in [MITE,SCORPION] else (2 if kind==RAT else 3)
	for i in n:
		var f=i/float(n-1)-.5
		var a=Vector3(s*.31,-.14,f*.99)
		var b=Vector3(s*(.93+.22*cos(f*PI)),.21,f*1.93)
		var c=Vector3(s*1.48,-.92,f*2.48)
		var w=.135
		var col=shell
		if flying:
			b=Vector3(s*(.76-f*.21),-.67,f*.92)
			c=Vector3(s*(.97-f*.44),-1.32+abs(f)*.3,f*2.43-.22)
			w=.083
			if kind==SPITTER:
				w=.058
				col=Color("124342")
		elif kind==RAT:
			a.z=f*1.88
			b=Vector3(s*.69,-.48,f*1.48)
			c=Vector3(s*.72,-.84,f*2.34+.28)
			w=.255
			col=Color("6e4845")
		elif kind==MITE:
			b=Vector3(s*(1.22+.31*cos(f*PI)),.72,f*2.6)
			c=Vector3(s*1.87,-.92,f*4.01)
		g.tube(a,b,w*1.32,w*.71,col,4)
		g.egg(b,Vector3.ONE*w*1.02,gold if flying and kind!=SPITTER else col)
		g.tube(b,c,w*.87,w*.23,joint if kind!=RAT else col,4)
		g.tube(c,c+Vector3(-.07*s,-.11,.26),w*.49,.002,Color("ca8565") if kind==RAT else joint,4)
		if not flying and kind!=RAT:
			g.tube(b,b+Vector3(s*.27,.22,.0),w,.01,bone,4)

func feign():
	feign_left=FEIGN_TIME
	hp=FINISH_HP
	charmed=0.
	stunned=0.
	heal_time=0.
	cross_hits.clear()
	thorax.rotation.x=0.
	thorax.material_overlay=null

func revive(allied):
	if feign_left<=0.:return
	feign_left=0.
	revived=true
	hp=max_hp if allied else max_hp*REVIVE_FRACTION
	move_speed*=RAGE_SPEED
	cooldown=.25
	recent=1.5

func animate_roach(dt,t,showcase):
	var down=feign_left>0.
	roll=move_toward(roll,PI if down else 0.,dt*13.)
	thorax.rotation.z=roll+.035*sin(t)
	thorax.position.y=.57*sin(roll)+.04*cos(t*2.)
	for j in 2:
		var s=j*2-1
		feelers[j].rotation.z=s*(-.94*roll/PI+.1*sin(t*.37+s))
		feelers[j].rotation.y=.16*cos(t*.43+s)
	for i in 6:
		var side=1 if i%2 else -1
		# Front and rear legs alternate with the opposite middle leg.
		var step=t+(PI if i in [1,2,5] else 0.)
		if down:
			var twitch=pow(maxf(0.,cos(clock*6.+i*2.2)),5.)*sin(clock*47.)
			claws[i].rotation=Vector3(.38*twitch,side*.32,side*(-.42+.23*twitch))
		else:
			var stride=.45 if showcase else 1.
			claws[i].rotation=Vector3(0.,side*.23*cos(step)*stride,side*.26*maxf(0.,sin(step))*stride)

func light_abdomen():
	var breath=.5-.5*cos(TAU*clock/ANT_BREATH_PERIOD+phase)
	thorax.set_instance_shader_parameter("radiance",lerpf(.46,6.8,breath))
	abdomen_halo.set_instance_shader_parameter("power",breath*breath)

func animate(dt,showcase=false):
	heal_time=maxf(0.,heal_time-dt)
	clock+=dt
	var t=clock*(4.3 if showcase else 7.+move_speed*1.68)+phase
	for j in 2:
		var s=j*2-1
		claws[j].rotation.x=sin(t)*s*(.13 if flying else .29)
		claws[j].rotation.y=cos(t)*s*.13
		if flying: wings[j].rotation.z=s*(.36+sin(t*3.93)*.63)
	if tail: tail.rotation.y=sin(t*.56)*.26
	if kind==SCORPION:
		tail.rotation.y=.14*sin(clock*4.)*(1.-charge)
		tail.rotation.x=.06*cos(clock*5.)+charge*.96
		for j in 2:claws[j].rotation.y=(j*2-1)*(.1*sin(t)-charge*.19)
	thorax.position.y=.068*sin(t*2.) if not flying else .084*sin(t*.9)
	thorax.rotation.z=.044*cos(t)
	pulse=maxf(0,pulse-dt)
	recent=maxf(0,recent-dt)
	thorax.material_overlay=hit_material if pulse>0 else (ally_material if charmed>0 else null)
	if kind==ROACH:animate_roach(dt,t,showcase)
	if kind==CATERPILLAR:undulate()
	if kind==MOTH:
		for i in 2:
			var beat=clock*(3.7 if showcase else 6.4)+phase
			wings[i].rotation.z=(i*2-1)*(.085+sin(beat)*(.19+charge*.18))
			wings[i].rotation.y=(i*2-1)*(.18+cos(beat)*(.21+charge*.48))
	if kind==LOCUST:
		for i in 2:
			var side=i*2-1
			wings[i].rotation.y=lerp_angle(wings[i].rotation.y,0. if airborne else side*1.02,minf(dt*16.,1.))
			wings[i].rotation.z=side*(.27+.56*sin(clock*34.)) if airborne else -.31*side
			if not airborne:claws[i].rotation.x=.42*sin(TAU*jump_phase)
	if kind==ANT:
		light_abdomen()
		thorax.rotation.x=roll
		thorax.rotation.z=.044*cos(t)+sway
		thorax.scale.z=1.+.061*sin(clock*18.)
	if kind in [MOSQUITO,MIDGE,KILLER_BEE]:
		thorax.rotation.z+=sway
		for j in 2:
			wings[j].rotation.z=(2*j-1)*(.29+.72*sin(clock*51.6+phase))

func build_larva(g):
	var lime=Color("abd945")
	var face=Color("323127")
	g.egg(Vector3(0,.04,0),Vector3(.91,.83,.97),lime,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,.03,.46),Vector3(.86,.76,.68),face,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,-.25,.99),Vector3(.47,.29,.15),joint)
	for s in [-1,1]:
		g.egg(Vector3(.65*s,.24,.84),Vector3(.255,.314,.21),Color("b74519"))
		g.egg(Vector3(.61*s,.24,.93),Vector3(.209,.217,.16),Color("ff6c21"),2)
		g.egg(Vector3(.61*s,.25,1.077),Vector3(.055,.142,.035),joint)
		g.tube(Vector3(.17*s,.46,1.),Vector3(.95*s,.67,.59),.14,.02,lime,4)
		g.tube(Vector3(.59*s,-.25,.82),Vector3(.51*s,-.57,1.31),.18,.111,Color("ed7043"),4)
		g.tube(Vector3(.51*s,-.57,1.31),Vector3(.08*s,-.41,1.42),.122,0.,bone,4)
		for j in 3:
			g.tube(Vector3(s*(.06+j*.105),-.13,1.137),Vector3(s*(.07+j*.1),-.34,1.19),.064,0.,bone,4)
		g.tube(Vector3(.44*s,.48,.12),Vector3(.65*s,1.42,.53),.088,.03,shell,4)
		g.egg(Vector3(.65*s,1.42,.53),Vector3.ONE*.12,Color("ff7944"),2)

func build_segment(g,j):
	var peel=Color("86b83a") if j==0 else Color("aacc33")
	g.egg(Vector3.ZERO,Vector3(.97,.81,.68),peel,4,Basis.IDENTITY,12)
	g.egg(Vector3(0,0,-.34),Vector3(.83,.74,.49),Color("28503b"))
	for s in [-1,1]:
		g.egg(Vector3(.91*s,.025,0),Vector3(.122,.29,.28),joint)
		g.egg(Vector3(.995*s,.04,0),Vector3(.06,.16,.14),Color("ffd342"),2)
		g.tube(Vector3(.52*s,-.33,0),Vector3(.77*s,-.93,.18),.215,.092,Color("53402e"),4)
	for i in range(-2,3):
		var d=Vector3.UP.rotated(Vector3.FORWARD,i*.59)
		var a=d*.75
		var b=d*(1.72 if i%2==0 else 1.48)-Vector3.BACK*.25
		g.egg(a,Vector3.ONE*.211,Color("262637"),4,Basis.IDENTITY,7)
		g.tube(a,a.lerp(b,.72),.145,.066,Color("592146"),4,6)
		g.tube(a.lerp(b,.66),b,.084,.0,Color("ff5732"),2,6)
		for sign_z in [-1,1]:
			g.tube(a,b*.76+Vector3(0,0,sign_z*.33),.045,0.,bone,0,4)

func undulate():
	for i in segments.size():
		var seg=segments[i]
		var a=clock*5.8-i*1.12+phase
		seg.position=Vector3(.32*sin(a*.53),.03+.24*maxf(0.,sin(a)),-.84*(i+1)+.101*cos(a))
		seg.rotation.z=.126*sin(a)
		seg.material_overlay=thorax.material_overlay
	head_glow.visible=charge>0
	head_glow.scale=Vector3.ONE*(.55+charge*.9)
	thorax.position.y+=.33*charge
	thorax.rotation.x=-.29*charge

func build_mosquito(g):
	var ruby=Color("b71246")
	var red=Color("ff255b")
	var pearl=Color("c1e0dd")
	g.egg(Vector3.ZERO,Vector3(.48,.55,.77),shell,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,.22,.16),Vector3(.31,.38,.53),Color("44515d"))
	g.tube(Vector3(0,.1,.2),Vector3(0,.06,1.07),.29,.127,joint,4)
	g.egg(Vector3(0,.038,.96),Vector3(.454,.396,.434),shell)
	# Curved, translucent-looking red abdomen with dark chitin bands.
	for j in 8:
		var u=j/7.
		var p=Vector3(0,.18-.8*u*u,-.57-.29*j)
		var size=.24+.36*sin(PI*u)
		g.egg(p,Vector3(size*.86,size,.395),ruby if j>0 else joint,4,Basis(Vector3.RIGHT,-u*.5),12)
		var axis=Vector3(0,-.11*u,-.25)
		g.rod(p-axis*.15,p+axis*.15,size*1.009,joint,4,12)
		for s in [-1,1]:
			g.egg(p+Vector3(s*.84*size,-.04,.08),Vector3(.062,.085,.082),red if j%2 else pearl,2)
	g.tube(Vector3(0,-.08,1.21),Vector3(0,-.61,2.97),.085,.025,joint,4)
	g.tube(Vector3(0,-.6,2.95),PROBOSCIS_TIP,.046,.001,red,2)
	for s in [-1,1]:
		var p=Vector3(s*.31,.117,1.19)
		g.egg(p,Vector3(.258,.282,.236),ruby,4,Basis.IDENTITY,12)
		g.egg(p+Vector3(0,.0,.06),Vector3(.211,.225,.19),red,2)
		g.egg(p+Vector3(.042,.077,.237),Vector3.ONE*.044,pearl,2)
		g.tube(Vector3(s*.15,.24,1.08),Vector3(s*.71,.84,1.99),.035,.01,shell,4)
		g.tube(Vector3(s*.16,-.1,1.11),Vector3(s*.19,-.39,1.85),.056,.003,pearl,4)
		g.rod(Vector3(.17*s,.49,.3),Vector3(.19*s,.44,-.47),.038,pearl,4)
		g.egg(Vector3(s*.43,.15,-.21),Vector3(.094,.124,.25),red,2)

func footing():
	return LIFT[kind]*SIZE[kind]*BODY_SCALE

func resume_weave():
	mosquito_move=MosquitoMove.WEAVE
	move_time=0.
	flight_center=position
	altitude=position.y
	sway=0.

func start_escape():
	mosquito_move=MosquitoMove.ESCAPE
	move_time=0.
	leg_start=position
	leg_end=Vector3(randf_range(-12.,12.),randf_range(6.6,10.4),randf_range(-40.,-33.))
	escape_side=(leg_end-leg_start).cross(Vector3.UP).normalized()
	if sin(phase)<0.:escape_side=-escape_side

# Returns true only on the frame when the proboscis reaches the core.
func fly_mosquito(dt):
	move_time+=dt
	match mosquito_move:
		MosquitoMove.WEAVE:
			weave(dt)
			if move_time>=1.42 and position.distance_to(CORE_EDGE)<16.5+sin(phase)*2.:
				mosquito_move=MosquitoMove.DASH
				move_time=0.
				leg_start=position
				var direction=position.direction_to(CORE_EDGE)
				leg_end=CORE_EDGE-direction*PROBOSCIS_TIP.length()*scale.x
				rotation.y=atan2(direction.x,direction.z)
				thorax.rotation.x=-asin(clampf(direction.y,-1.,1.))-atan2(-PROBOSCIS_TIP.y,PROBOSCIS_TIP.z)
				sway=0.
		MosquitoMove.DASH, MosquitoMove.BITE:
			thorax.rotation.z=0.
			thorax.position.y=0.
			if mosquito_move==MosquitoMove.DASH:
				var u=minf(1.,move_time/DASH_TIME)
				position=leg_start.lerp(leg_end,u*(.66+.34*u))
				if u>=1.:
					mosquito_move=MosquitoMove.BITE
					move_time=0.
					return true
			elif move_time>=BITE_TIME:
				start_escape()
		MosquitoMove.ESCAPE:
			var u=minf(1.,move_time/ESCAPE_TIME)
			var ripple=sin(TAU*2.25*u)
			var offset=escape_side*(2.62*ripple)+Vector3.UP*(2.1+.73*cos(TAU*2.*u))
			var previous=position
			position=leg_start.lerp(leg_end,u)+offset*sin(PI*u)
			var tangent=position-previous
			rotation.y=lerp_angle(rotation.y,atan2(tangent.x,tangent.z),minf(1.,dt*18.))
			thorax.rotation.x=-atan2(tangent.y,Vector2(tangent.x,tangent.z).length())
			sway=-.53*ripple*escape_side.x
			if u>=1.:
				phase=randf()*TAU
				resume_weave()
	return false

func weave(dt):
	var delta=target-flight_center
	delta.y=0.
	var distance=delta.length()
	var t=clock+phase
	var dir=delta.normalized() if distance>.01 else Vector3.BACK
	flight_center+=dir*minf(distance,dt*move_speed*(1.+.45*sin(2.3*t)))
	var cruise=clampf(distance/18.,0.,1.)
	var spread=(.5+.5*cruise)*minf(move_time*1.6,1.)
	var turn=sin(1.81*t+.79*sin(.93*t))+.38*sin(3.65*t)
	var dive=sin(2.24*t+.63*cos(t))+.31*sin(4.54*t)
	var goal=flight_center+Vector3(turn*3.17,0,1.53*cos(2.55*t))*spread
	goal.y=lerpf(flight_center.y,lerpf(target.y,altitude,cruise)+dive*(1.23+cruise*.69),minf(move_time*1.6,1.))
	var motion=goal-position
	position=position.lerp(goal,1.-exp(-dt*8.6))
	sway=lerpf(sway,clampf(-motion.x*.61,-.66,.66),minf(1.,dt*6.))
	var face=Vector3(-position.x,0,-position.z).normalized()+motion*.66
	rotation.y=lerp_angle(rotation.y,atan2(face.x,face.z),minf(1.,dt*5.))
	thorax.rotation.x=clampf(-motion.y*.32,-.4,.4)
