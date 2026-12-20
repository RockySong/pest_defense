extends SceneTree
const P=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
var g
var failed=false

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func down():
	g.begin(2)
	var e=g.spawn(P.ROACH,3,Vector3(0,0,-23.))
	g.hurt(e,1000.,1)
	check(not e.dead and e.feign_left==4. and e.hp==50.,"first hit cannot also finish")
	check(g.score==0 and g.kills==0 and g.towers[1].kills==0,"no false kill credit")
	return e

func test_finish():
	var e=down()
	check(g.closest(e.position)==null and g.closest(e.position,true)==null,"both AI priorities ignore")
	check(g.missile_target(e.position,true)==null and g.can_hit(e,true),"manual fire only")
	var missile=g.send_flight(Arc.SEEKER,e.position,e.position,1.,84.,1.2,2,e,false)
	missile.player_launched=true
	g.guide_missile(missile)
	check(missile.dead and e.hp==50.,"automatic lock dropped in flight")
	var food=g.spawn(P.APHID,3,e.position)
	for i in 30:g.Swarm.try_feed(g,food,1.)
	check(not food.dead and e.hp==50.,"no feeding during feign")
	g.hurt(e,80.,0,false)
	g.charmed_attack(e,90.)
	check(e.hp==50. and g.score==0,"no AI or ally damage and no charm points")
	g.hurt(e,49.,3)
	check(e.hp==1. and not e.dead,"partial finisher")
	g.hurt(e,1.,3)
	g.hurt(e,100.,3)
	check(e.dead and g.kills==1 and g.manual_kills==1 and g.towers[3].kills==1 and g.score==P.SCORE[P.ROACH],"one kill credited to finisher")

func test_auto_revive():
	var e=down()
	var speed=e.move_speed
	var pos=e.position
	g.remaining=0
	g.aphids_spawned=g.aphid_schedule[1].size()
	g.direct_wave(.01)
	check(g.intermission==0. and g.remaining_units()==1,"last roach blocks early wave clear")
	for i in 79:g.invasion(e,.05)
	check(e.position==pos and e.feign_left>0. and e.roll>3.,"motionless and upside down")
	g.invasion(e,.05)
	check(e.revived and is_equal_approx(e.hp,e.max_hp*.6) and is_equal_approx(e.move_speed,speed*1.8),"natural revival")
	check(g.closest(pos)==e and g.missile_target(pos,false)==e,"targetable after rising")
	g.hurt(e,1000.,0,false)
	check(e.dead and g.kills==1 and g.remaining_units()==0,"no third life")
	g.tick(.05)
	g.tick(.05)
	check(g.intermission>0.,"cleared after final death")

func test_charm():
	var e=down()
	var speed=e.move_speed
	g.point_at(e.position)
	g.update_camera(0.)
	g.cast(0)
	check(e.revived and e.charmed==6. and e.hp==e.max_hp and is_equal_approx(e.move_speed,speed*1.8),"Q restores full health and rage")
	var foe=g.spawn(P.BEETLE,3,e.position+Vector3.RIGHT*6.)
	g.invasion(e,.2)
	check(g.flights.size()==1 and g.flights[0].kind==Arc.HEX and g.flights[0].follow==foe,"fights for player")
	g.hurt(e,e.max_hp,2)
	check(e.dead and g.kills==1,"charm uses the only revival")

func test_missile():
	var e=down()
	g.switch_to(2)
	g.point_at(e.position)
	g.update_camera(0.)
	g.firing=true
	g.operate_missiles(g.towers[2],.02)
	check(g.flights.size()==1 and g.flights[0].manual and g.flights[0].follow==e,"direct missile override")
	for i in 30:g.move_flights(.03)
	check(e.dead and g.manual_kills==1,"manual missile finisher")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.muted=true
	g.set_process(false)
	g.set_map(52341)
	test_finish()
	test_auto_revive()
	test_charm()
	test_missile()
	print("Roach test ","FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
