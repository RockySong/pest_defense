extends SceneTree
const V=preload("res://src/visitor.gd")
const Pest=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
var g
var failed=false
var spot=Vector3(0,5,-28)

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func pest(kind,offset=Vector3.ZERO):
	var e=g.make_pest(kind,spot+offset)
	e.last_position=e.position
	g.bugs.append(e)
	return e

func visitor(type):
	g.visitor_meters[type]=V.INTERVAL[type]-1
	g.count_visitors(spot)
	var npc=g.visitors.back()
	npc.position=spot
	npc.last_position=spot
	return npc

func test_visitors():
	g.begin()
	for i in 70:g.count_visitors(spot)
	check(g.visitors.size()==2 and g.visitors[0].species==V.FIREFLY,"wave one")
	g.begin(2,{"dragonfly_meter":19})
	g.perks.owned=["friend"]
	g.visitor_meters[1]=34
	g.visitor_meters[2]=44
	var n=g.remaining_units()
	g.count_visitors(spot)
	check(g.visitors.size()==3 and g.remaining_units()==n,"shared spawn slot")
	check(g.closest(spot)==null and g.missile_target(spot,true)==null,"no AI priority")
	for i in 3:
		var npc=g.visitors[i]
		check(npc.stay==V.STAY[i]*1.5 and not g.can_hit(npc,false),"stay and AI exclusion")
		npc.extend_stay()
		check(npc.stay==V.STAY[i]*1.5,"no double extension")
		g.hurt(npc,8.,1,true)
		check(npc.state==V.EXIT and not g.can_hit(npc,true),"flee")
	g.count_visitors(spot)
	var saved=g.wave_snapshot()
	g.begin(3,saved)
	check(g.visitor_meters==[1,1,1] and g.visitors.is_empty(),"meter save")
	g.perks.owned.clear()
	var dragon=visitor(V.DRAGONFLY)
	dragon.befriend(6.)
	var moth=pest(Pest.MOTH)
	pest(Pest.KILLER_BEE)
	dragon.advance(g,.06)
	check(dragon.cargo==moth and g.kills==1,"capture excludes elite")
	g.begin()
	var n1=visitor(V.FIREFLY)
	g.point_at(spot)
	g.update_camera(0.)
	g.cast(0)
	check(n1.state==V.HUNT,"Q alliance")
	for i in 161:n1.advance(g,.05)
	check(n1.pulses==6 and n1.state==V.EXIT,"six pulses then leave")

func test_chain():
	g.begin()
	var npc=visitor(V.FIREFLY)
	var m=pest(Pest.MOSQUITO)
	m.mosquito_move=Pest.MosquitoMove.DASH
	var elite=pest(Pest.SCORPION,Vector3.RIGHT)
	var queen=pest(Pest.QUEEN,Vector3.RIGHT*2.)
	var charm=pest(Pest.HORNET)
	charm.charmed=3.
	for i in 4:pest(Pest.BEETLE,Vector3.RIGHT*(i+3))
	npc.discharge(g)
	check(g.bugs.filter(func(e):return e.max_hp-e.hp==18.).size()==5,"unique hits")
	check(m.stunned==1.2 and m.mosquito_move==Pest.MosquitoMove.WEAVE,"interrupt dash")
	check(elite.stunned==.6 and queen.stunned==0. and charm.hp==charm.max_hp,"immunities")
	m.charmed=2.
	g.invasion(m,.5)
	check(m.position==spot and m.charmed==1.5,"suspend movement only")
	g.invasion(m,.8)
	check(m.stunned==0.,"stun expires")
	g.begin()
	npc=visitor(V.FIREFLY)
	var beetle=pest(Pest.BEETLE,Vector3.RIGHT*13.)
	npc.discharge(g)
	check(beetle.hp==beetle.max_hp,"initial radius")

func impact(kind,power,idx=0):
	var f=g.send_flight(kind,spot,Vector3.UP*4.,.01,power,0.,-2)
	f.tower_id=idx
	if kind in [Arc.SPINE,Arc.GUIDED]:g.spines.append(f)
	g.move_flights(.02)
	check(g.flights.is_empty() and g.spines.is_empty(),"projectile cleanup")

func test_shield():
	g.begin(2)
	var npc=visitor(V.SCARAB)
	npc.befriend(8.)
	npc.advance(g,.05)
	check(g.shield.hp==0.,"travel delay")
	for i in 20:npc.advance(g,.05)
	check(g.shield.hp==180. and npc.state==V.EXIT,"deployed")
	var hp=g.hp
	impact(Arc.SLIME,0.,2)
	check(g.shield.hp==180.,"missile immunity")
	for k in [Arc.WEB,Arc.MIST,Arc.SLIME]:impact(k,0.)
	var t=g.towers[0]
	check(g.shield.hp==90. and t.webbed+t.slimed+t.disabled==0.,"statuses blocked")
	impact(Arc.GUIDED,56.)
	impact(Arc.ACID,14.)
	impact(Arc.WEB,0.)
	check(g.shield.hp==20. and t.webbed>0.,"insufficient protection")
	impact(Arc.SPINE,34.)
	check(g.shield.hp==0. and g.hp==hp-14. and g.intercepted==0,"overflow")
	g.shield.deploy(g)
	impact(Arc.VENOM,180.)
	check(g.shield.hp==0. and g.hp==hp-14.,"exact capacity")
	g.shield.deploy(g)
	g.base_hit(22.)
	check(g.hp==hp-36. and g.shield.hp==180.,"melee bypass")
	g.shield.tick(11.)
	g.shield.deploy(g)
	check(g.shield.time_left==12. and g.shield.hp==180.,"refresh")
	g.shield.tick(12.1)
	check(g.shield.hp==0. and not is_instance_valid(g.shield.panel),"expiry")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	test_visitors()
	test_chain()
	test_shield()
	print("NPC test ", "FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
