extends "res://src/visitor.gd"
static var mesh_sets={}
var paired=false
var is_mate=false
var partner
var entry_point
var meeting_point=Vector3.ZERO
var meeting_speed=0.
const HUNT_SPEED=32.

func setup(p,preview=false):
	super.setup(p,preview)
	if not mesh_sets.has(is_mate):mesh_sets[is_mate]=build_meshes()
	var meshes=mesh_sets[is_mate]
	body=F.place(self,meshes[0])
	for j in 2:
		var side=j*2-1
		legs.append(F.place(body,meshes[1+j],Vector3(side*.16,-.22,0)))
		for pair in 2:
			wings.append(F.place(body,meshes[3+pair+2*j],Vector3(side*.18,.23,.22-.47*pair),false))

func build_meshes():
	var g=F.new()
	var meshes=[]
	var shell=Color("e99406") if is_mate else Color("10526b")
	var paint=Color("ffeb14") if is_mate else Color("0ba5ac")
	var glow=Color("ffca13") if is_mate else AQUA
	var wing=Color("ffeb56") if is_mate else Color(.31,1.,.92)
	g.egg(Vector3.ZERO,Vector3(.39,.42,.79),paint)
	g.egg(Vector3(0,.06,.76),Vector3(.53,.35,.38),shell)
	for s in [-1,1]:
		g.egg(Vector3(s*.32,.16,.84),Vector3(.287,.292,.273),glow,2)
		g.egg(Vector3(s*.36,.22,1.048),Vector3(.11,.134,.084),Color("643714") if is_mate else shell)
		g.rod(Vector3(s*.29,.28,.24),Vector3(s*.19,.31,.56),.056,glow if is_mate else FRIEND,2)
	for i in 10:
		var p=Vector3(0,.063+.036*i,-.58-.287*i)
		var r=.18-i*.009
		g.tube(p,p+Vector3(0,.036,-.31),r,r-.009,shell if i%2 else paint,4)
		g.rod(p,p+Vector3(0,.01,-.052),r*1.04,glow,2)
	g.egg(Vector3(0,.42,-3.45),Vector3(.142,.138,.28),glow,2)
	meshes.append(g.mesh())
	for s in [-1,1]:
		for j in 3:
			var knee=Vector3(.42*s,-.42,.57-j*.46)
			g.tube(Vector3(0,0,.25-j*.29),knee,.066,.043,shell,4)
			g.tube(knee,Vector3(.08*s,-1.05,.77-j*.5),.046,.014,paint,4)
		meshes.append(g.mesh())
	for s in [-1,1]:
		for pair in 2:
			var sweep=.3-.99*pair
			var tip=Vector3(s*(3.13-.21*pair),.18,sweep)
			var edge=[Vector3.ZERO,Vector3(s*1.17,.15,sweep*.42+.22),tip+Vector3(0,0,.16),tip+Vector3(.12*s,0,-.08),tip-Vector3(.22*s,0,.32),Vector3(s*1.12,.04,sweep*.47-.46)]
			var hub=tip*.46
			for i in edge.size():
				var a=edge[i]
				var b=edge[(i+1)%edge.size()]
				g.tri(hub,a,b,Color(wing,.43 if i%2 else .25),3)
				g.rod(a,b,.019,paint,4,5)
				g.rod(a,hub,.012,shell,4,5)
			g.rod(edge[1].lerp(edge[2],.77),edge[2],.031,glow,2)
			meshes.append(g.mesh())
	return meshes

func edible(e):
	return is_instance_valid(e) and not e.dead and e.flying and e.charmed<=0. \
		and e.kind not in [Pest.KILLER_BEE,Pest.SCORPION,Pest.QUEEN] \
		and (e.kind!=Pest.LOCUST or e.airborne)

func best_prey(g):
	var claimed=[]
	for npc in g.visitors:
		if npc!=self and npc.species==DRAGONFLY and npc.state==HUNT and edible(npc.prey):
			claimed.append(npc.prey)
	var best=null
	for e in g.bugs:
		if edible(e) and e!=prey and e not in claimed and (not best or e.hp>best.hp):best=e
	return best

func plan_hunt(g):
	if not edible(prey):
		prey=null
		prey=best_prey(g)
	if paired or not prey:return
	var second=best_prey(g)
	if not second:return
	# One mate per alliance. Share its remaining time without another Q bonus.
	paired=true
	var mate=g.Dragonfly.new()
	g.add_child(mate)
	mate.paired=true
	mate.is_mate=true
	mate.phase=phase+PI
	mate.setup(center)
	partner=mate
	mate.partner=self
	mate.befriend(time_left)
	mate.prey=second
	mate.enter_from_edge(g.camera)
	g.visitors.append(mate)

func enter_from_edge(camera):
	# Cross the edge even if the prey is outside the current view.
	var size=camera.get_viewport().get_visible_rect().size
	var local=camera.to_local(prey.position)
	var right=local.x>=0.
	var depth=clampf(-local.z,12.,26.)
	var edge=Vector2(size.x if right else 0.,size.y*.18)
	position=camera.project_position(edge,depth)+camera.global_basis.x*(7. if right else -7.)
	last_position=position
	entry_point=camera.project_position(size*Vector2(.84 if right else .16,.29),depth)
	rotation.y=atan2(entry_point.x-position.x,entry_point.z-position.z)

func depart():
	# A failed hunt releases a waiting partner, but never interrupts its chase.
	var other=partner
	partner=null
	super.depart()
	if is_instance_valid(other):
		other.partner=null
		if other.cargo:other.depart()

func screen_distance(camera):
	if camera.is_position_behind(position):return INF
	var middle=camera.get_viewport().get_visible_rect().get_center()
	return camera.unproject_position(position).distance_squared_to(middle)

func rendezvous(camera):
	# Choose once at the second catch. Panning must not swap roles mid-flight.
	var mover=self if screen_distance(camera)>=partner.screen_distance(camera) else partner
	var anchor=mover.partner
	var side=1. if camera.to_local(mover.position).x>=camera.to_local(anchor.position).x else -1.
	var gap=clampf(anchor.position.distance_to(camera.position)*.2,2.5,5.)
	mover.meeting_point=anchor.position+camera.global_basis.x*side*gap+Vector3.UP*.65
	mover.meeting_speed=clampf(mover.position.distance_to(mover.meeting_point)/.65,10.,48.)
	mover.state=REGROUP

func regroup(camera,dt):
	position=position.move_toward(meeting_point,meeting_speed*dt)
	if position.distance_to(meeting_point)>.01:return
	var other=partner
	depart()
	escape_dir=(camera.global_basis*Vector3(.36,1.,.38)).normalized()
	other.escape_dir=escape_dir

func hunt(g,dt):
	if state in [WAIT,REGROUP]:
		if not is_instance_valid(partner):depart()
		elif state==REGROUP:regroup(g.camera,dt)
		else:body.rotation.x=lerp_angle(body.rotation.x,0.,minf(1.,dt*6.))
		return
	if not is_same(prey,null) and (not is_instance_valid(prey) or prey.dead):
		depart()
		return
	plan_hunt(g)
	if entry_point!=null:
		position=position.move_toward(entry_point,dt*HUNT_SPEED)
		if position.is_equal_approx(entry_point):entry_point=null
		return
	if not prey:
		position=position.move_toward(orbit_point(),dt*6.)
		return
	var grasp=prey.position+Vector3.UP*(.53+prey.radius*.68)
	position=position.move_toward(grasp,dt*HUNT_SPEED)
	if position.distance_to(grasp)>.3:return
	cargo=prey
	prey=null
	g.capture_prey(cargo)
	cargo.reparent(self,true)
	g.fx.impact(position,FRIEND,1.15)
	g.sound("swish",-10.,1.4)
	if not is_instance_valid(partner):
		depart()
		return
	state=WAIT
	if partner.cargo:rendezvous(g.camera)
