extends RefCounted
const Pest=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
const FX=preload("res://src/effects.gd")
const Tower=preload("res://src/tower.gd")
const REINFORCEMENTS=[Pest.HORNET,Pest.BEETLE,Pest.RAT,Pest.SPITTER,Pest.MITE,Pest.CATERPILLAR,Pest.MOSQUITO,Pest.MOTH,Pest.ANT,Pest.LOCUST]

# Summons replace part of the next scheduled group, keeping the wave total fixed.
static func queen_tick(g,dt):
	var q=g.queen
	if not is_instance_valid(q) or q.dead:return
	q.summon_timer-=dt
	q.stinger_timer-=dt
	if q.summon_timer<=0. and g.remaining>g.reserved:
		var amount=mini(g.remaining-g.reserved,randi_range(2,4))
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
		guided_sting(g,q.position+Vector3.UP*2.7)
		q.stinger_timer=randf_range(3.6,4.6)

static func guided_sting(g,origin):
	var end=g.towers[g.selected].origin-Vector3(0,1.63,1.25)
	var f=g.send_flight(Arc.GUIDED,origin,end,clampf(origin.distance_to(end)/17.,1.72,3.7),56.,0.,-2)
	f.radius=.98
	f.make_spine(g.fx)
	g.spines.append(f)
	g.fx.impact(origin,FX.MAGIC,2.45)
	g.sound("swish",-7.,.73)

# Each midge has its own phase, panel and approach path. Even under a spell
# it must physically reach its victim, and never shoots a HEX bolt.
static func midge(g,e,dt):
	e.charmed=maxf(0.,e.charmed-dt)
	var foe=g.closest(e.position) if e.charmed>0. else null
	if e.charmed>0. and not foe:return
	var dest=foe.position if foe else e.target
	var delta=dest-e.position
	var d=delta.length()
	var t=e.clock+e.phase
	var steer=clampf((d-2.)/14.,0.,1.)
	var side=delta.cross(Vector3.UP).normalized()
	var lateral=sin(3.37*t)+.61*cos(t*7.91+e.phase)
	var vertical=.7*sin(4.52*t+e.phase)+.45*cos(6.13*t)
	var drift=side*lateral+Vector3.UP*vertical
	var dir=(delta.normalized()+drift*steer*.72).normalized()
	e.position+=dir*minf(d,e.move_speed*(1.13+.29*sin(t*4.7))*dt)
	e.position.y=maxf(e.position.y,g.valley.height(e.position.x,e.position.z)+.5)
	e.rotation.y=atan2(dir.x,dir.z)
	e.thorax.rotation.z=-lateral*.44
	e.thorax.rotation.x=-asin(clampf(dir.y,-1.,1.))
	if d<14.:g.fx.beam(e.last_position,e.position,Color("ff255f"),.038,.15,.58)
	if d>(foe.radius+.46 if foe else .88):return
	e.dead=true
	g.resolve_midge(e,true)
	g.fx.burst(e.position,Color("ff2953"),1.9)
	g.sound("boom",-15.,1.6)
	if foe:g.charmed_attack(foe,76.)
	else:g.base_hit(Pest.DAMAGE[Pest.MIDGE])

static func killer_bee(g,e,dt):
	e.stinger_timer-=dt
	e.air_time-=dt
	var t=e.clock+e.phase
	if e.position.distance_to(e.target)<2. or (e.air_time<=0. and e.position.z> -40.):
		var s=-1. if e.position.x>0 else 1.
		e.target=Vector3(s*randf_range(6.,22.),randf_range(6.2,12.5),randf_range(-36.,-23.))
		e.air_time=randf_range(1.,2.35)
	var travel=e.position.direction_to(e.target)
	var drift=Vector3(sin(t*4.5)*.39,cos(t*5.1)*.62,sin(t*3.32)*.53)
	e.position+=(travel+drift).normalized()*e.move_speed*dt*(1.+.25*sin(5.9*t))
	e.position.z=minf(e.position.z,-21.)
	e.position.y=clampf(e.position.y,4.5,14.)
	e.rotation.y=lerp_angle(e.rotation.y,atan2(-e.position.x,-e.position.z),minf(dt*7.,1.))
	e.thorax.rotation.z=-travel.x*.48+.22*sin(t*5.)
	e.charge=clampf(1.-e.stinger_timer/.78,0.,1.)
	e.thorax.rotation.x=.32*e.charge
	if e.stinger_timer<=0.:
		guided_sting(g,e.position+Vector3.DOWN*1.15)
		e.stinger_timer=randf_range(5.,6.4)

static func scorpion(g,e,d,dt):
	var close=d<.82
	if close:e.rotation.y=lerp_angle(e.rotation.y,atan2(-e.position.x,-e.position.z),minf(dt*12.,1.))
	if d>30.:
		e.cooldown=maxf(e.cooldown,.65)
		return
	if close and e.cooldown>1.46:e.cooldown=1.05
	e.charge=clampf(1.-e.cooldown/.54,0.,1.)*(1. if close else .46)
	if e.cooldown>0.:return
	var tip=e.tail.to_global(Pest.Colony.STING)
	if close:
		var edge=e.target.normalized()*5.56+Vector3.UP*1.33
		g.fx.beam(tip,edge,FX.LIME,.105,.19)
		g.fx.impact(edge,FX.LIME,2.)
		g.base_hit(Pest.DAMAGE[Pest.SCORPION])
		e.cooldown=1.46
	else:
		var end=g.towers[g.selected].origin-Vector3(0,1.63,1.25)
		g.send_flight(Arc.ACID,tip,end,clampf(tip.distance_to(end)/18.,.69,2.1),14.,0.,-2)
		g.fx.impact(tip,FX.LIME,1.24)
		e.cooldown=2.82
	g.sound("acid",-13.,.81)

static func slime_tower(g,e,limit=INF):
	var best=-1
	var cost=INF
	for t in g.towers:
		if t.idx==2:continue
		var d=e.position.distance_to(t.origin)
		if d>limit:continue
		var rank=d+(30. if t.slimed>0. or t.disabled>0. else 0.)
		if rank<cost:
			cost=rank
			best=t.idx
	return best

static func aphid(g,e):
	if e.cooldown>0.:return
	var idx=slime_tower(g,e,18.)
	if idx<0:return
	e.slime_target=idx
	var end=g.towers[idx].origin-Vector3(0,.69,1.46)
	var origin=e.position+Vector3.UP*.25
	e.rotation.y=atan2(end.x-origin.x,end.z-origin.z)
	var f=g.send_flight(Arc.SLIME,origin,end,origin.distance_to(end)/14.,0.,0.,-2)
	f.tower_id=idx
	e.cooldown=5.5
	e.recent=1.3
	g.fx.impact(origin,f.color,.88)
	g.sound("acid",-16.,1.29)

# One roll per aphid, independent of frame rate and nearby crowd size.
static func try_feed(g,aphid,dt):
	aphid.meal_timer-=dt
	if aphid.meal_timer>0.:return false
	aphid.meal_timer=.65
	var eater=null
	var nearest=3.6
	for e in g.bugs:
		if e.dead or e.kind==Pest.APHID or e.charmed>0. or e.hp>=e.max_hp:continue
		var distance=e.position.distance_to(aphid.position)-e.radius
		if distance<nearest:
			nearest=distance
			eater=e
	if not eater or randf()>.45:return false
	aphid.dead=true
	g.aphids_eaten+=1
	var gain=minf(eater.max_hp-eater.hp,randf_range(.55,1.)*2.*Tower.SEEKER_DAMAGE)
	eater.hp+=gain
	eater.healed=gain
	eater.heal_time=.94
	eater.recent=1.3
	g.fx.beam(aphid.position,eater.position,FX.LIME,.088,.24,.76)
	g.fx.impact(aphid.position,FX.LIME,1.)
	g.fx.circle(eater.position,FX.LIME,maxf(.45,eater.radius),.42)
	g.sound("pop",-15.,.77)
	return true

static func throw_web(g,e):
	var nearest=Pest.WEB_RANGE
	var target=null
	for t in g.towers:
		var distance=e.position.distance_to(t.origin)
		if distance<nearest and t.disabled<=0. and t.webbed<=0.:
			nearest=distance
			target=t
	if not target:return
	var p=e.position+Vector3.UP*.34
	var end=target.origin-Vector3(0,.68,1.75)
	var web=g.send_flight(Arc.WEB,p,end,clampf(nearest/19.,.48,1.38),0.,0.,-2)
	web.tower_id=target.idx
	web.make_web(g.fx)
	e.web_timer=5.8
	e.recent=1.3
	g.sound("swish",-15.,1.48)

static func gnaw(g,e,dt):
	e.gnawing=true
	e.rotation.y=lerp_angle(e.rotation.y,atan2(-e.position.x,-e.position.z),minf(1.,dt*12.))
	if e.cooldown<=0.:
		e.cooldown=Pest.GNAW_PERIOD
		g.base_hit(Pest.GNAW_DAMAGE)
		var bite=e.position.normalized()*5.65
		bite.y=Pest.CORE_EDGE.y
		g.fx.impact(bite,FX.FIRE,1.32)
		g.sound("pop",-15.,.68)
	var lunge=maxf(0.,cos(TAU*e.cooldown/Pest.GNAW_PERIOD))
	e.thorax.position.z=.31*lunge
	e.thorax.rotation.x=-.08-.24*lunge

static func moth(g,e,d):
	if d>Pest.MOTH_WINDUP_DISTANCE:return
	if e.mist_target==-2:
		if e.cooldown>0:return
		e.mist_target=-1
	if e.mist_target>=0 and not in_mist_range(e,g.towers[e.mist_target]):
		e.mist_target=-1
		e.charge=0.
	if e.mist_target==-1:
		var nearest=INF
		for t in g.towers:
			var distance=t.origin.distance_squared_to(e.position)
			if in_mist_range(e,t) and distance<nearest:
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

static func in_mist_range(e,tower):
	var delta=tower.origin-e.position
	return tower.disabled<=0. and Vector2(delta.x,delta.z).length()<=Pest.MOTH_REACH

static func ant(g,e,d):
	if d>.72:return
	e.dead=true
	g.detonated+=1
	ant_burst(g,e,false)
	g.base_hit(Pest.DAMAGE[Pest.ANT])

static func ant_burst(g,e,shot_down):
	var origin=e.position+Vector3.UP*.44
	g.fx.burst(origin,FX.FIRE,3.25 if shot_down else 4.12)
	g.fx.scatter_shell(e.position,e.radius)
	g.sound("boom",-14. if shot_down else -7.,1.28)
	for i in 12:
		var spray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)*randf_range(2.,7.)
		spray.y=randf_range(.3,4.3)
		g.fx.emit("orb",origin,Color("ff9d24"),Vector3.ONE*.19,.37,-.78,1.,spray)
	if not shot_down:return
	var count=randi_range(4,6)
	var angle=randf()*TAU
	for j in count:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,angle+j*TAU/count+randf_range(-.36,.36))
		var end=origin+dir*randf_range(3.4,9.4)
		end.y=g.valley.height(end.x,end.z)+.09
		g.send_flight(Arc.MOLTEN,origin,end,randf_range(.64,1.14),8.,1.22,-2)

# The ranged bolt shared by charmed pests and by the pests that turn on them.
# hostile=false: a charmed pest shooting a normal pest.
# hostile=true:  a normal pest dropping its own attack to shoot a charmed pest.
static func hex_fight(g,e,foe,dt,hostile):
	var dir=foe.position-e.position
	var distance=dir.length()
	var flat=Vector2(dir.x,dir.z).length()
	e.rotation.y=lerp_angle(e.rotation.y,atan2(dir.x,dir.z),minf(1,dt*9.))
	if hostile:
		if e.kind==Pest.MOSQUITO:e.resume_weave()
		if distance>Pest.HEX_RANGE:
			var push=Vector3(dir.x,0,dir.z)
			if flat>.001:e.position+=push/flat*dt*e.move_speed*1.3
		if e.flying:e.position.y=lerpf(e.position.y,e.altitude,minf(1.,dt*2.5))
		else:e.position.y=g.valley.height(e.position.x,e.position.z)+e.footing()
	else:
		if distance>Pest.HEX_RANGE:
			e.position+=dir.normalized()*dt*e.move_speed*1.3
		if not e.flying:e.position.y=g.valley.height(e.position.x,e.position.z)+e.footing()
	if e.kind==Pest.KILLER_BEE:
		e.position.z=minf(e.position.z,-21.)
		distance=e.position.distance_to(foe.position)
	if distance<=Pest.HEX_RANGE and e.cooldown<=0:
		var f=g.send_flight(Arc.HEX,e.position,foe.position,clampf(distance/31.,.22,1.26),(59.+Pest.DAMAGE[e.kind])*Pest.DUEL_DAMAGE_FACTOR,0.,-1,foe)
		f.hostile=hostile
		e.cooldown=.69

const ANT_WAVE_LENGTH=11.
const ANT_WAVE_ANGLE=.72
const ANT_WAVE_FADE=6.

# The self-destruct ant barrels toward the core along a rolling S-curve.
# The weave fades out near the core so it still detonates reliably.
static func ant_roll(g,e,dt):
	var path=e.target-e.position
	path.y=0.
	var distance=path.length()
	if distance>.001:
		var dir=path/distance
		var fade=clampf(distance/ANT_WAVE_FADE,0.,1.)
		var wave=e.clock*TAU*e.move_speed/ANT_WAVE_LENGTH+e.phase
		var angle=ANT_WAVE_ANGLE*fade*sin(wave)
		var heading=dir.rotated(Vector3.UP,angle)
		var step=minf(distance,e.move_speed*dt)
		e.position+=heading*step
		e.roll+=step/Pest.ANT_ROLL_RADIUS
		e.rotation.y=lerp_angle(e.rotation.y,atan2(heading.x,heading.z),minf(1.,dt*14.))
		e.sway=lerpf(e.sway,-sin(angle)*.38,minf(1.,dt*12.))
	var rest=e.target-e.position
	rest.y=0.
	return rest.length()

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
		if distance<Pest.LOCUST_RANGE and e.cooldown<=0. and e.air_time>.63 and e.position.y>ground+1.:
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
