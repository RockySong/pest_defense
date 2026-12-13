extends RefCounted
const Pest=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
const FX=preload("res://src/effects.gd")
const REINFORCEMENTS=[Pest.HORNET,Pest.BEETLE,Pest.RAT,Pest.SPITTER,Pest.MITE,Pest.CATERPILLAR,Pest.MOSQUITO,Pest.MOTH,Pest.ANT,Pest.LOCUST]

# Summons replace part of the next scheduled group, keeping the wave total fixed.
static func queen_tick(g,dt):
	var q=g.queen
	if not is_instance_valid(q) or q.dead:return
	q.summon_timer-=dt
	q.stinger_timer-=dt
	if q.summon_timer<=0. and g.remaining>0:
		var amount=mini(g.remaining,randi_range(2,4))
		var azimuth=randf()*TAU
		for j in amount:
			var offset=Vector3.RIGHT.rotated(Vector3.UP,azimuth+j*TAU/amount)*randf_range(2.95,5.8)
			var p=q.position+offset
			p.z=minf(p.z,-8.)
			var minion=g.spawn(REINFORCEMENTS.pick_random(),3,p)
			g.fx.beam(q.position+Vector3.UP,minion.position,FX.MAGIC,.114,.57)
			g.remaining-=1
			g.summoned+=1
		g.spawn_t+=g.group_interval()*amount/4.
		g.fx.circle(q.position-Vector3.UP*.78,FX.MAGIC,5.6,.88)
		g.sound("charm",-13.,.68)
		q.summon_timer=randf_range(7.,10.)
	if q.stinger_timer<=0.:
		var origin=q.position+Vector3.UP*2.7
		var end=g.towers[g.selected].origin-Vector3(0,1.63,1.25)
		var f=g.send_flight(Arc.GUIDED,origin,end,clampf(origin.distance_to(end)/17.,1.72,3.7),56.,0.,-2)
		f.radius=.98
		f.make_spine(g.fx)
		g.spines.append(f)
		g.fx.impact(origin,FX.MAGIC,2.45)
		g.sound("swish",-7.,.73)
		q.stinger_timer=randf_range(5.7,7.4)

static func moth(g,e,d):
	if d>1.9:return
	if e.mist_target==-2:
		if e.cooldown>0:return
		e.mist_target=-1
	if e.mist_target==-1:
		var nearest=INF
		for t in g.towers:
			var distance=t.origin.distance_squared_to(e.position)
			if t.disabled<=0. and distance<nearest:
				nearest=distance
				e.mist_target=t.idx
		if e.mist_target==-1:return
		e.cooldown=1.04
	var tower=g.towers[e.mist_target]
	e.charge=clampf(1.-e.cooldown,0.,1.)
	e.rotation.y=atan2(tower.origin.x-e.position.x,tower.origin.z-e.position.z)
	if e.cooldown<=0.:
		var f=g.send_flight(Arc.MIST,e.position,tower.origin-Vector3(0,.39,.94),1.19,0.,0.,-2)
		f.tower_id=tower.idx
		g.fx.mist(e.position,2.2)
		g.sound("air",-13.,1.44)
		e.charge=0.
		e.cooldown=7.5
		e.mist_target=-2

static func ant(g,e,d):
	if d>.72:return
	e.dead=true
	g.detonated+=1
	g.fx.burst(e.position+Vector3.UP*.32,FX.FIRE,4.12)
	g.fx.scatter_shell(e.position,e.radius)
	g.sound("boom",-7.,1.28)
	g.base_hit(Pest.DAMAGE[Pest.ANT])

static func locust(g,e,dt):
	var path=e.target-e.position
	path.y=0.
	var distance=path.length()
	var direction=path.normalized() if distance>.1 else Vector3.ZERO
	var ground=g.valley.height(e.position.x,e.position.z)+e.footing()
	e.air_time-=dt
	if e.airborne:
		if distance>1.1:
			e.position+=direction*e.move_speed*dt
			e.position+=direction.cross(Vector3.UP)*sin(e.clock*3.2+e.phase)*dt*1.85
		var height=e.altitude+.76*sin(e.clock*2.8+e.phase)
		var blend=clampf(e.air_time/.83,0.,1.)
		e.position.y=lerpf(e.position.y,lerpf(ground,height,blend),minf(1.,dt*7.))
		if distance<26. and e.cooldown<=0. and e.air_time>.63 and e.position.y>ground+1.:
			var end=g.towers[g.selected].origin-Vector3(0,1.36,1.48)
			var f=g.send_flight(Arc.VENOM,e.position,end,clampf(e.position.distance_to(end)/15.,1.58,3.4),Pest.DAMAGE[e.kind],0.,-2)
			f.make_venom(g.fx)
			g.sound("acid",-16.,.72)
			e.cooldown=4.3
		if e.air_time<=0.:
			e.airborne=false
			e.jumps_left=randi_range(2,3)
			e.jump_phase=0.
			e.air_time=.25
			e.position.y=ground
			g.fx.impact(e.position,Color("aa9b57"),.58)
	else:
		if e.air_time>0.:
			e.position.y=ground
		else:
			var amount=minf(dt/.48,1.-e.jump_phase)
			e.jump_phase+=amount
			e.position+=direction*minf(distance,amount*5.45)
			ground=g.valley.height(e.position.x,e.position.z)+e.footing()
			e.position.y=ground+2.86*4.*e.jump_phase*(1.-e.jump_phase)
			e.thorax.rotation.x=(e.jump_phase-.5)*.94
			if e.jump_phase>=.999:
				e.jumps_left-=1
				e.jump_phase=0.
				e.air_time=.27
				e.thorax.rotation.x=0.
				if distance<1.9 and e.cooldown<=0.:
					g.base_hit(Pest.DAMAGE[e.kind])
					e.cooldown=1.9
				if e.jumps_left==0:
					e.airborne=true
					e.air_time=randf_range(2.9,4.1)
					e.cooldown=maxf(.63,e.cooldown)
	if distance>.45:e.rotation.y=atan2(path.x,path.z)
	else:e.rotation.y=atan2(-e.position.x,-e.position.z)
