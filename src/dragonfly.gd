extends "res://src/visitor.gd"
static var meshes=[]

func setup(p,preview=false):
	super.setup(p,preview)
	if meshes.is_empty():build_meshes()
	body=F.place(self,meshes[0])
	for j in 2:
		var side=j*2-1
		legs.append(F.place(body,meshes[1+j],Vector3(side*.16,-.22,0)))
		for pair in 2:
			wings.append(F.place(body,meshes[3+pair+2*j],Vector3(side*.18,.23,.22-.47*pair),false))

func build_meshes():
	var g=F.new()
	var shell=Color("10526b")
	var blue=Color("0ba5ac")
	g.egg(Vector3.ZERO,Vector3(.39,.42,.79),blue)
	g.egg(Vector3(0,.06,.76),Vector3(.53,.35,.38),shell)
	for s in [-1,1]:
		g.egg(Vector3(s*.32,.16,.84),Vector3(.287,.292,.273),AQUA,2)
		g.egg(Vector3(s*.36,.22,1.048),Vector3(.11,.134,.084),shell)
		g.rod(Vector3(s*.29,.28,.24),Vector3(s*.19,.31,.56),.056,FRIEND,2)
	for i in 10:
		var p=Vector3(0,.063+.036*i,-.58-.287*i)
		var r=.18-i*.009
		g.tube(p,p+Vector3(0,.036,-.31),r,r-.009,shell if i%2 else blue,4)
		g.rod(p,p+Vector3(0,.01,-.052),r*1.04,AQUA,2)
	g.egg(Vector3(0,.42,-3.45),Vector3(.142,.138,.28),AQUA,2)
	meshes.append(g.mesh())
	for s in [-1,1]:
		for j in 3:
			var knee=Vector3(.42*s,-.42,.57-j*.46)
			g.tube(Vector3(0,0,.25-j*.29),knee,.066,.043,shell,4)
			g.tube(knee,Vector3(.08*s,-1.05,.77-j*.5),.046,.014,blue,4)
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
				g.tri(hub,a,b,Color(.31,1.,.92,.43 if i%2 else .25),3)
				g.rod(a,b,.019,blue,4,5)
				g.rod(a,hub,.012,shell,4,5)
			g.rod(edge[1].lerp(edge[2],.77),edge[2],.031,AQUA,2)
			meshes.append(g.mesh())

func edible(e):
	return is_instance_valid(e) and not e.dead and e.flying and e.charmed<=0. \
		and e.kind not in [Pest.KILLER_BEE,Pest.SCORPION,Pest.QUEEN] \
		and (e.kind!=Pest.LOCUST or e.airborne)

func hunt(g,dt):
	if not edible(prey):
		prey=null
		for e in g.bugs:
			if edible(e) and (not prey or e.hp>prey.hp):prey=e
	if not prey:
		position=position.move_toward(orbit_point(),dt*6.)
		return
	var grasp=prey.position+Vector3.UP*(.53+prey.radius*.68)
	position=position.move_toward(grasp,dt*32.)
	if position.distance_to(grasp)>.3:return
	cargo=prey
	g.capture_prey(cargo)
	cargo.reparent(self,true)
	g.fx.impact(position,FRIEND,1.15)
	g.sound("swish",-10.,1.4)
	depart()
