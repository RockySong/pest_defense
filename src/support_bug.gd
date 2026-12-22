extends "res://src/visitor.gd"

const GOLD=Color("ffbc39")
const ARC=Color("43efff")
const FLASH_PERIOD=1.
const FLASH_TIME=.2
static var cache={}
var pulse_in=0.
var pulses=0
var lantern
var abdomen_halo
var floor_height=0.

func _init(type):
	species=type
	radius=1.04 if type==SCARAB else .76

func setup(p,preview=false):
	super.setup(p,preview)
	if not cache.has(species):cache[species]=craft()
	var parts=cache[species]
	body=F.place(self,parts[0])
	for i in 2:
		legs.append(F.place(body,parts[1+i]))
		wings.append(F.place(body,parts[3+i],Vector3((i*2-1)*.38,.3,.22),false))
	if species==FIREFLY:
		lantern=F.place(body,parts[5],Vector3(0,0,-1.1),false)
		abdomen_halo=F.lantern_halo(lantern,Vector3.ZERO,.67,Color.CYAN)
		update_lantern()

func craft():
	var g=F.new()
	var gold=species==SCARAB
	var shell=Color("e9a52c") if gold else Color("21458b")
	var edge=Color("fff19c") if gold else Color("59fcd6")
	var dark=Color("4c2451") if gold else Color("14214b")
	var shine=Color("ff6d35") if gold else Color("45ffb2")
	g.egg(Vector3.ZERO,Vector3(.84,.64,1.02) if gold else Vector3(.49,.48,.93),dark)
	g.egg(Vector3(0,.07,.81),Vector3(.67,.49,.56) if gold else Vector3(.54,.41,.42),shell)
	for s in [-1,1]:
		var eye=Vector3(s*.35,.19,1.13)
		g.egg(eye,Vector3(.21,.23,.15),dark)
		g.egg(eye+Vector3(0,.02,.09),Vector3(.145,.155,.093),ARC if gold else shine,F.LIGHT)
		var feeler=Vector3(.63*s,.84,1.2)
		g.rod(eye,feeler,.04,dark)
		g.egg(feeler,Vector3.ONE*.092,edge,F.LIGHT)
		if gold:
			g.egg(Vector3(.36*s,.23,-.21),Vector3(.54,.54,.99),shell,F.SHELL,Basis(Vector3.BACK,-s*.2),12)
			for j in 4:
				var c=Vector3(s*.76,.56,.28-j*.27)
				g.rod(c,c+Vector3(-s*.37,.19,-.18),.048,edge,F.STEEL)
			g.tube(Vector3(.28*s,-.1,1.1),Vector3(.47*s,.16,1.68),.14,.02,shell,F.SHELL)
		else:
			for j in 3:
				var c=Vector3(.42*s,.18,.23-j*.27)
				g.rod(c,c+Vector3(.02*s,.08,-.14),.052,shine,F.LIGHT)
	if gold:
		g.rod(Vector3(0,.72,.39),Vector3(0,.72,-.75),.052,dark)
		g.egg(Vector3(0,.64,.43),Vector3(.22,.15,.31),Color("34ecda"),F.SHELL)
		g.tube(Vector3(0,.31,1.1),Vector3(0,.94,1.57),.18,.018,GOLD,F.STEEL)
	var parts=[g.mesh()]
	for s in [-1,1]:
		for j in 3:
			var root=Vector3(.25*s,-.11,.55-.45*j)
			var knee=root+Vector3(s*(.84 if gold else .54),-.18,.23-j*.23)
			g.tube(root,knee,.107,.057,shell,F.SHELL)
			g.tube(knee,knee+Vector3(-s*.24,-.59,.14),.067,.019,dark,F.STEEL)
			g.egg(knee,Vector3.ONE*.093,edge,F.STEEL)
		parts.append(g.mesh())
	for s in [-1,1]:
		var tip=Vector3(1.8*s,.17,-1.49) if gold else Vector3(2.08*s,.25,-.94)
		var corners=[Vector3.ZERO,Vector3(.78*s,.2,.15),tip+Vector3(.1*s,0,.24),tip,tip+Vector3(-.27*s,0,-.28),Vector3(.74*s,0,-1.07)]
		var hub=tip*.54
		for i in corners.size():
			var a=corners[i]
			var b=corners[(i+1)%corners.size()]
			g.tri(hub,a,b,Color(edge,.39 if i%2 else .2),F.MEMBRANE)
			g.rod(a,b,.029,shell,F.STEEL)
			g.rod(a,hub,.013,edge,F.STEEL)
		g.rod(corners[2],tip,.041,shine,F.LIGHT)
		parts.append(g.mesh())
	if not gold:
		g.egg(Vector3.ZERO,Vector3(.51,.49,.73),Color.CYAN,F.LANTERN)
		g.egg(Vector3.ZERO,Vector3(.61,.59,.85),Color(.08,.73,1.,.14),F.MEMBRANE)
		for j in 3:
			var a=Vector3(0,0,-.28+.28*j)
			g.rod(a,a+Vector3.BACK*.057,.519,shell,F.SHELL,12)
		parts.append(g.mesh())
	return parts

func orbit_point():
	var p=super.orbit_point()
	if species==SCARAB:
		p.y=lerpf(floor_height+.96,center.y,clampf(.72+sin(phase+age*1.6),0.,1.))
	return p

func update_lantern():
	# Keep exact frame boundaries (e.g. 1.2 seconds) on the next state.
	var lit=fposmod(age+.000001,FLASH_PERIOD)<FLASH_TIME
	lantern.set_instance_shader_parameter("radiance",11. if lit else .085)
	abdomen_halo.visible=lit
	abdomen_halo.set_instance_shader_parameter("power",1. if lit else 0.)

func animate_wings(preview):
	super.animate_wings(preview)
	if lantern:update_lantern()
	if species==SCARAB and not preview and (state==EXIT or (state==ORBIT and position.y<floor_height+1.5)):
		for side in 2:
			wings[side].rotation.y=-(side*2-1)*.89
			legs[side].rotation.z=(side*2-1)*(-.45)
	else:
		for wing in wings:wing.rotation.y=0.

func befriend(_duration):
	super.befriend(8.)

func hunt(g,dt):
	if species==SCARAB:
		var home=Vector3(0,5.,-5.)
		position=position.move_toward(home,dt*36.)
		if position.distance_to(home)<.1:
			g.shield.deploy(g)
			depart()
		return
	var target=g.closest(position)
	if target:position=position.move_toward(target.position+Vector3.UP*2.,dt*10.)
	pulse_in-=dt
	if pulse_in<=0. and pulses<6:
		pulse_in+=1.5
		pulses+=1
		discharge(g)

func discharge(g):
	var struck=[]
	var origin=position
	for hop in 5:
		var chosen=null
		var best=INF
		for e in g.bugs:
			if not g.can_hit(e,false) or e in struck:continue
			var d=e.position.distance_to(origin)
			if d>(12. if hop==0 else 8.):continue
			var rank=d+(15. if e.stunned>0 else 0.)
			if rank<best:
				best=rank
				chosen=e
		if not chosen:break
		struck.append(chosen)
		var dest=chosen.position
		var last=origin
		for j in range(1,7):
			var p=origin.lerp(dest,j/6.)
			if j<6:p+=Vector3(.25*cos(j*5.),.32*sin(j*4.),.18*sin(j*7.))
			g.fx.beam(last,p,ARC,.071,.21,.83)
			last=p
		g.fx.impact(dest,ARC,.73)
		if chosen.kind!=Pest.QUEEN:
			chosen.stunned=1.2 if chosen.kind not in [Pest.KILLER_BEE,Pest.SCORPION] else .6
			if chosen.kind==Pest.MOSQUITO:chosen.resume_weave()
		g.hurt(chosen,18.,-1,false)
		origin=dest
	if not struck.is_empty():g.sound("swish",-13.,1.64)
