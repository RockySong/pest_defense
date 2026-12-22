extends Node3D
const F=preload("res://src/forge.gd")
const TITLE=["35 mm  AHEAD","88 mm  加农炮","微型速射导弹","14.5 mm  加特林"]
const MODEL=["AHEAD 机炮塔","加农炮塔","微型速射导弹塔","加特林机枪塔"]
const RATES=[600,48,360,1800]
const LOW=[300,48,360,900]
const HIGH=[1200,48,360,3000]
const STEP=[150,0,0,300]
const FORCE=[30.,290.,64.,13.]
const HEAT=[.073,.28,.105,.0135]
const SPEED=[56.,45.,52.,108.]
const SEEKER_DAMAGE=84.
const SEEKER_RADIUS=1.2
const SEEKER_SPLASH=.2
const SEEKER_REACQUIRE=16.
const SEEKER_FOCUS=1./15. # Radius as a fraction of the visible screen height.
const BURST_RADIUS=5.4
const BURST_SPINE_RADIUS=1.6
const HEAVY_RADIUS=5.1
const SPINUP=.46
const MAX_SPREAD=.036
# Base heat dissipation per second, its global +15% balance factor,
# and the easy-difficulty multiplier (70% of the original easy rate).
const COOLING=.226
const COOLING_BONUS=1.15
const EASY_COOLING=.7
const HUES=["47edff","ffaf42","90f682","ff6355"]
const STATIONS=[-2.55,2.55,7.65,-7.65]
var idx=0
var overdrive=false
var rate=0:
	get:
		if overdrive:
			if idx==1:return roundi(RATES[1]*1.5)
			if STEP[idx]>0:return HIGH[idx]
		return rate
var heat=0.
var delay=0.
var locked=0.
var heat_factor=1.
var cool_factor=1.
var free_shot=false
var swap_cd=0.
var disabled=0.
var webbed=0.
const WEB_TIME=3.
var slimed=0.
const SLIME_TIME=4.
const SLIME_SPREAD=.06
var kick=0.
var spin=0.
var spread=0.
var shots=0
var kills=0
var tracking
var flashes=[]
var muzzles=[]
var rotors=[]
var mount
var hull
var accent
var paint
var dark=Color("101a26")
var steel=Color("384f62")
var trim=Color("9eb4bc")
var white=Color("cedbcf")
var stripe=Color("ff961b")
var origin=Vector3.ZERO
var auto_rest=0.
var sequence=0

func install(i,parent):
	idx=i
	rate=RATES[i]
	origin=Vector3(STATIONS[i],6.45,0)
	accent=Color(HUES[i])
	paint=Color(["247b89","ae4931","587267","454a69"][i])
	position=origin
	hull=Node3D.new()
	add_child(hull)
	var g=F.new()
	g.rod(Vector3(0,-6.81,0),Vector3(0,-1.08,0),2.16,dark,1,12)
	g.rod(Vector3(0,-1.56,0),Vector3(0,-1.39,0),2.21,accent,2,12)
	g.rod(Vector3(0,-1.39,0),Vector3(0,-.88,0),2.26,steel,1,12)
	mount=g.finish(parent,origin)
	if idx==1:
		build_cannon(g)
	else:
		for s in [-1,1]:
			build_unit(g,s)
			muzzles.append(Vector3((.73 if idx==2 else .67)*s,-.65,-3.14 if idx==2 else -3.81))
	g.finish(hull,Vector3.ZERO,false)
	for muzzle in muzzles:
		var light=OmniLight3D.new()
		light.light_color=Color("ffbc65") if idx!=2 else Color("8dffcb")
		light.omni_range=[7.,11.,8.,5.5][idx]
		light.omni_attenuation=1.35
		light.light_energy=0.
		light.visible=false
		light.position=muzzle+Vector3.UP*(.69 if idx==1 else .45)
		hull.add_child(light)
		flashes.append(light)

func build_cannon(g):
	var center=Vector3(0,-.91,-1.56)
	g.xform.origin=center
	g.block(Vector3(0,-.07,.05),Vector3(1.72,.88,1.64),.18,dark)
	g.block(Vector3(0,0,-.03),Vector3(1.52,.98,1.47),.19,paint)
	g.block(Vector3(0,.04,.71),Vector3(1.29,.8,.19),.16,steel)
	for s in [-1,1]:
		g.block(Vector3(.68*s,.03,-.25),Vector3(.37,.68,1.51),.11,steel)
		g.box(Vector3(.68*s,.378,-.28),Vector3(.065,.021,1.06),stripe,1)
		g.box(Vector3(.48*s,.489,.07),Vector3(.055,.014,.88),accent,2)
		for j in 3:
			g.box(Vector3(.87*s,.06,.26-.17*j),Vector3(.024,.33,.077),stripe,1,Basis(Vector3.RIGHT,.49))
	for j in 6:
		g.block(Vector3(0,.49,.46-.16*j),Vector3(.63,.049,.09),.02,dark)
	# Recoil sleeve and raised collars around one continuous bore.
	g.rod(Vector3(0,0,-.6),Vector3(0,0,-1.43),.46,steel,1,16)
	g.rod(Vector3(0,0,-1.43),Vector3(0,0,-2.25),.32,dark,1,16)
	for z in [-.79,-.98,-1.17,-1.36]:
		g.rod(Vector3(0,0,z),Vector3(0,0,z-.073),.495,accent if z==-1.36 else dark,2 if z==-1.36 else 1,16)
	for z in [-1.57,-1.99]:
		g.rod(Vector3(0,0,z),Vector3(0,0,z-.065),.355,trim,1,16)
	# A recessed opening stays readable when viewing the muzzle in the atlas.
	var face=Vector3(0,0,-2.67)
	g.rod(Vector3(0,0,-2.14),Vector3(0,0,-2.23),.449,stripe,1,16)
	g.rod(Vector3(0,0,-2.23),Vector3(0,0,-2.26),.43,Color("04080e"),1,16)
	for j in 16:
		var a=Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/16.)
		var b=Vector3.RIGHT.rotated(Vector3.BACK,TAU*(j+1)/16.)
		var back=face+Vector3.BACK*.42
		g.quad(face+a*.43,back+a*.43,back+b*.43,face+b*.43,steel,1)
		g.quad(face+a*.43,face+b*.43,face+b*.26,face+a*.26,trim,1)
		g.quad(face+a*.26,face+b*.26,back+b*.26,back+a*.26,dark,1)
	for j in 3:
		g.box(Vector3(0,.427,-2.32-j*.124),Vector3(.18,.015,.065),dark,1)
	muzzles.append(center+face)
	g.xform=Transform3D.IDENTITY

func build_unit(g,s):
	var x=s*.88
	var p=Vector3(x,-.65,-1.52)
	var r=Basis(Vector3.UP,s*.093)
	g.xform=Transform3D(r,p)
	g.block(Vector3(0,-.18,.15),Vector3(.86,.53,1.53),.111,dark)
	g.block(Vector3(0,-.15,.15),Vector3(.903,.35,1.19),.08,steel)
	g.block(Vector3(0,.013,-.12),Vector3(.715,.53,1.21),.112,paint)
	if idx==3:
		for z in 4:
			g.rod(Vector3(-.306,.305,-.38+z*.151),Vector3(.306,.305,-.38+z*.151),.044,trim,1,8)
	elif idx==2:
		for n in [-1,1]:g.block(Vector3(.186*n,.29,-.44),Vector3(.233,.15,.557),.054,paint)
	g.block(Vector3(0,.027,-.65),Vector3(.763,.552,.20),.093,dark)
	g.block(Vector3(0,.027,-.544),Vector3(.766,.554,.042),.093,stripe)
	g.block(Vector3(0,.028,.38),Vector3(.74,.57,.168),.09,trim)
	g.block(Vector3(0,.035,.476),Vector3(.696,.491,.095),.088,dark)
	g.block(Vector3(0,.027,.535),Vector3(.625,.43,.046),.07,paint)
	for k in 6:
		g.block(Vector3(.045*s,.292,.242-.093*k),Vector3(.348,.042,.052),.013,dark)
	for j in [-1,1]:
		g.block(Vector3(j*.26,.265,-.074),Vector3(.062,.082,.811),.015,steel)
		g.box(Vector3(j*.26,.309,-.002),Vector3(.036,.012,.452),accent,2)
		g.box(Vector3(.36*j,.052,.064),Vector3(.044,.151,.43),dark,1)
		g.box(Vector3(.385*j,.064,.077),Vector3(.011,.033,.34),accent,2)
		for k in [-1,1]:
			g.rod(Vector3(.236*j,.027+k*.14,.556),Vector3(.236*j,.027+k*.14,.572),.026,trim,1,6)
	g.block(Vector3(0,.102,.571),Vector3(.348,.145,.018),.017,dark)
	for k in 5:
		g.box(Vector3(-.128+k*.064,.102,.585),Vector3(.039,.074,.018),accent if k<4 else stripe,2)
	g.box(Vector3(.0,-.076,.566),Vector3(.17,.033,.017),white,1)
	for j in 4:
		g.box(Vector3(-s*.355,-.042,.34-j*.129),Vector3(.036,.215,.042),stripe,1,Basis(Vector3.RIGHT,.47))
	if idx==2:
		g.block(Vector3(.0,.04,-.93),Vector3(.814,.691,.73),.117,paint)
		g.block(Vector3(.0,.04,-1.31),Vector3(.842,.718,.18),.131,steel)
		for y in [-1,1]:
			for k in [-1,1]:
				g.rod(Vector3(.19*k,.042+.159*y,-1.27),Vector3(.19*k,.042+.159*y,-1.61),.146,dark,1,10)
				g.rod(Vector3(.19*k,.042+.159*y,-1.49),Vector3(.19*k,.042+.159*y,-1.54),.152,accent,2,10)
		for k in 3:
			g.block(Vector3(0,.397,-1.21+k*.172),Vector3(.54,.06,.066),.028,trim)
	else:
		var w=.173 if idx==3 else .143
		g.rod(Vector3(0,0,-.54),Vector3(0,0,-1.13),w*1.32,steel,1,12)
		for j in 3: g.rod(Vector3(0,0,-.75-j*.115),Vector3(0,0,-.805-j*.115),w*1.41,dark,1,12)
		if idx==3:
			var disk=F.new()
			for j in 6:
				var a=Vector3(.116,0,0).rotated(Vector3.BACK,TAU*j/6.)
				disk.rod(a,a+Vector3(0,0,-1.2),.048,trim,1,8)
			for z in [-.38,-1.02]:
				disk.rod(Vector3(0,0,z),Vector3(0,0,z-.076),.195,steel,1,12)
			rotors.append(disk.finish(hull,p+r*Vector3(0,0,-.98),false))
			rotors.back().basis=r
		else:
			g.rod(Vector3(0,0,-1.05),Vector3(0,0,-2.21),w*.79,dark,1,12)
			g.rod(Vector3(0,0,-1.13),Vector3(0,0,-1.65),w*.93,steel,1,12)
			for z in [-1.07,-1.27,-1.57,-1.86]:
				g.rod(Vector3(0,0,z),Vector3(0,0,z-.057),w*1.05,accent if z==-1.07 else trim,2 if z==-1.07 else 1,12)
			g.block(Vector3(0,0,-2.13),Vector3(w*2.15,w*2,.437),.072,steel)
			g.block(Vector3(0,0,-1.984),Vector3(w*2.21,w*2.07,.065),.072,stripe)
			for j in 3:
				g.box(Vector3(0,w,-2.09-.081*j),Vector3(w,.014,.052),dark,1)
	g.xform=Transform3D.IDENTITY

func cycle(dt,cooling=1.):
	swap_cd=maxf(0.,swap_cd-dt)
	slimed=maxf(0.,slimed-dt)
	disabled=maxf(0.,disabled-dt)
	if locked>0:
		locked=maxf(0,locked-dt)
		heat=locked/(2.25*heat_factor)
	else: heat=maxf(0,heat-dt*COOLING*COOLING_BONUS*cool_factor*cooling)
	# Slowing the firing clock also covers a round already reloading. Only
	# the webbed fraction of the last frame runs at half speed.
	var fire_dt=dt-minf(webbed,dt)*.5
	webbed=maxf(0.,webbed-dt)
	delay=maxf(-fire_dt,delay-fire_dt)
	auto_rest=maxf(0,auto_rest-fire_dt)
	kick=move_toward(kick,0,dt*6.6)
	hull.position.z=kick*.18
	hull.rotation.x=kick*.022
	for light in flashes:
		if light.visible:
			light.light_energy=move_toward(light.light_energy,0,dt*54.)
			light.visible=light.light_energy>0.

# Zoom keeps the motor running without firing. Short pauses settle the barrels
# faster than the motor coasts down, so controlled bursts stay accurate.
func drive(dt,trigger,pre_spin,coast=1.):
	var ready=locked<=0. and disabled<=0.
	var running=ready and (trigger or pre_spin)
	spin=move_toward(spin,1. if running else 0.,dt/(SPINUP if running else .78*coast))
	var firing=ready and trigger
	spread=move_toward(spread,1. if firing else 0.,dt/(1.8 if firing else .36))
	for rotor in rotors:rotor.rotate_object_local(Vector3.BACK,spin*dt*rate*.009)

func firing_rate():
	if idx!=3:return float(rate)
	return lerpf(float(LOW[3]),float(rate),spin)

func dispersion():
	var base=.0015+MAX_SPREAD*spread*spread if idx==3 else 0.
	return base+(SLIME_SPREAD if slimed>0. and idx!=2 else 0.)

func spread_point(muzzle,point):
	# Sample an even disk without consuming the wave generator's random sequence.
	var aim=point-muzzle
	if aim.length_squared()<.001:return point
	var radius=aim.length()*dispersion()*sqrt(fposmod(shots*.754877666,1.))
	var angle=shots*2.39996323
	return point+F.along(aim)*Vector3(cos(angle)*radius,0,sin(angle)*radius)

func change(step):
	if overdrive:return
	rate=clampi(rate+step*STEP[idx],LOW[idx],HIGH[idx])

func set_overdrive(active):
	if overdrive==active:return
	var old_rate=firing_rate()
	overdrive=active
	# Keep progress through the current reload and the AI cannon's firing cycle.
	if delay>0.:delay*=old_rate/firing_rate()
	if idx==1:auto_rest*=old_rate/firing_rate()
	if active:
		heat=0.
		locked=0.

func discharge(auto_fire):
	delay+=60./firing_rate()
	if not overdrive:
		if free_shot and not auto_fire:
			free_shot=false
			swap_cd=5.
		else:heat=minf(1,heat+HEAT[idx]*heat_factor)
	if heat>=.999: locked=2.25*heat_factor
	kick=[.67,1.,.5,.19][idx]
	var barrel=shots%muzzles.size()
	var light=flashes[barrel]
	light.light_energy=[4.6,9.,5.,2.8][idx]*(.7 if auto_fire else 1.)
	light.visible=true
	shots+=1
	if auto_fire:
		sequence+=1
		if sequence>=[5,1,4,32][idx]:
			auto_rest=[.96,1.98,.91,1.42][idx]
			if idx==1 and overdrive:auto_rest/=1.5
			sequence=0
	return hull.global_transform*muzzles[barrel]
