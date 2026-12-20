extends SceneTree
# Godot --headless --script res://tests/scoring_test.gd
const Pest=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
const S=preload("res://src/scoring.gd")
var g
var failed=false
var at=Vector3(0,6,-40)

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func bug(kind=Pest.MITE,offset=Vector3.ZERO):
	var e=g.make_pest(kind,at+offset)
	e.last_position=e.position
	g.bugs.append(e)
	return e

func shot(kind,owner,meters=20.,manual=true):
	var f=Arc.new(kind,at+Vector3.BACK*meters,at,1.,400.,5.1,owner,null,manual)
	f.position=at
	return f

func test_chain():
	g.begin()
	var p=g.points
	g.shot_damage(bug(),shot(Arc.STREAM,3),500.)
	check(p.streak==1 and p.combat==Pest.SCORE[Pest.MITE],"first kill")
	p.tick(2.49)
	g.shot_damage(bug(),shot(Arc.HEAVY,1,40.,false),500.)
	check(p.streak==1 and p.bonuses[S.RANGE]==0,"AI cannot earn player rewards")
	g.shot_damage(bug(),shot(Arc.HEAVY,1),500.)
	check(p.streak==2 and p.streak_award==50 and p.relay,"relay")
	p.tick(S.WINDOW)
	g.shot_damage(bug(),shot(Arc.STREAM,3),500.)
	check(p.streak==1 and p.streak_award==0,"timeout")
	for i in 10:g.shot_damage(bug(),shot(Arc.STREAM,3),500.)
	check(p.streak_award==60 and p.best_streak==11 and p.best_multi==1,"separate projectiles and streak cap")
	var saved={"score":p.combat,"rewards":p.snapshot()}
	g.begin(2,saved)
	check(g.score==p.combat and g.points.wave_points==0 and g.points.streak==0,"next wave")
	g.shot_damage(bug(),shot(Arc.STREAM,3),500.)
	g.begin(2,saved)
	check(g.points.snapshot()==p.snapshot(),"retry cannot duplicate points")
	g.begin(2,{"score":123})
	check(g.score==123 and g.points.best_streak==0,"legacy save")
	g.finish(true)
	check(g.score==123+roundi(g.hp*2.) and g.points.combat==123,"survival bonus excluded")

func test_shots():
	g.begin()
	var p=g.points
	var f=shot(Arc.BURST,0)
	var first=bug()
	var second=bug(Pest.APHID,Vector3.RIGHT*2.)
	var third=bug(Pest.HORNET,Vector3.LEFT*4.)
	g.start_burst(f,first)
	check(f.scored_kills==1,"initial contact")
	g.expand_burst(f,.04)
	g.expand_burst(f,.15)
	check(second.dead and third.dead and f.scored_kills==3,"multiple frames, one shell")
	check(p.bonuses[S.MULTI]==300 and p.feed[0].points==300 and p.feed[0].count==3,"multi reward")
	check(p.bonuses[S.STREAK]==30 and p.best_multi==3,"stacks with chain")
	g.begin()
	g.shot_damage(bug(),shot(Arc.STREAM,3),500.)
	for i in 3:bug()
	g.blast(shot(Arc.HEAVY,1),null)
	check(g.points.bonuses[S.STREAK]==100 and g.points.bonuses[S.MULTI]==300,"relay + triple-kill example")
	g.begin()
	var group=Pest.MidgeGroup.new(5)
	for i in 5:bug(Pest.MIDGE).midge_group=group
	g.blast(shot(Arc.SKY,-1,60.),null)
	check(g.kills==1 and g.points.best_multi==1 and g.points.combat==Pest.SCORE[Pest.MIDGE],"flock counted once")
	g.begin()
	for i in 2:
		bug()
		g.blast(shot(Arc.CLUSTER,-1,60.),null)
	check(g.points.bonuses[S.MULTI]==0 and g.points.bonuses[S.RANGE]==0,"separate submunitions")
	g.begin()
	for i in 6:bug()
	g.blast(shot(Arc.SKY,-1,60.),null)
	check(g.points.bonuses[S.MULTI]==1400,"multi cap")
	g.begin()
	var missile=shot(Arc.SEEKER,2,55.,false)
	missile.player_launched=true
	g.missile_impact(missile,bug())
	check(g.manual_kills==1 and g.points.bonuses[S.RANGE]==0,"player missile")

func test_accuracy():
	g.begin()
	var p=g.points
	var bee=bug(Pest.KILLER_BEE)
	var other=bug(Pest.MOSQUITO,Vector3.RIGHT*2.)
	g.send_flight(Arc.HEAVY,at+Vector3.BACK*5.,at,.1,300.,5.1,1,null,true)
	g.move_flights(.1)
	check(bee.hp>0 and other.dead and p.bonuses[S.FLAK]==80,"direct nonlethal hit, no splash credit")
	g.blast(shot(Arc.HEAVY,1,20.,false),bee)
	check(p.bonuses[S.FLAK]==80,"no AI flak")
	var locust=bug(Pest.LOCUST)
	locust.airborne=false
	g.blast(shot(Arc.HEAVY,1),locust)
	check(p.bonuses[S.FLAK]==80,"grounded locust")
	g.begin()
	for d in [29.,30.,50.]:g.shot_damage(bug(),shot(Arc.STREAM,3,d),500.)
	check(g.points.bonuses[S.RANGE]==60,"actual range curve")
	var spike=g.send_flight(Arc.SPINE,at,Vector3.ZERO,1.,20.,0.,-2)
	var before=g.points.wave_points
	g.intercept(spike)
	g.intercept(spike)
	check(g.points.wave_points==before+25,"intercept counted once")

func test_charm():
	g.begin()
	var p=g.points
	var victim=bug(Pest.RAT)
	var ally=bug(Pest.BEETLE,Vector3.RIGHT)
	ally.charmed=4.
	var enemy_bolt=g.send_flight(Arc.HEX,victim.position,ally.position,.1,45.,0.,-1,ally)
	enemy_bolt.hostile=true
	g.send_flight(Arc.HEX,ally.position,victim.position,.1,21.,0.,-1,victim)
	g.move_flights(.1)
	check(p.bonuses[S.CHARM]==10 and p.streak==0,"charm direction and fractional points")
	victim.hp=5.
	g.charmed_attack(victim,90.)
	check(p.bonuses[S.CHARM]==13 and p.combat==13+Pest.SCORE[Pest.RAT],"overkill and kill score")
	check(p.combat==p.wave_points and g.manual_kills==0,"charm does not extend manual streak")

func test_midge_immunity():
	g.begin()
	var m=bug(Pest.MIDGE)
	m.target=Pest.CORE_EDGE
	g.point_at(at)
	g.update_camera(0.)
	g.cast(0)
	check(m.charmed==0. and g.cds[0]==0.,"immune flock alone does not spend Q")
	var target=bug(Pest.APHID)
	g.perks.owned=["scent"]
	g.cast(0)
	check(m.charmed==0. and target.charmed==8. and g.cds[0]>0.,"enhanced charm affects only the aphid")
	var hp=g.hp
	g.invasion(m,.05)
	check(not m.dead and target.hp==target.max_hp and g.flights.is_empty(),"ignore charmed neighbor")
	m.position=m.target
	g.invasion(m,.05)
	check(m.dead and g.hp==hp-Pest.DAMAGE[Pest.MIDGE] and g.points.bonuses[S.CHARM]==0,"ram core without charm points")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	test_chain()
	test_shots()
	test_accuracy()
	test_charm()
	test_midge_immunity()
	print("Scoring test ", "FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
