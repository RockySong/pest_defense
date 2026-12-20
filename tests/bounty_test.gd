extends SceneTree
const B=preload("res://src/bounty.gd")
const Pest=preload("res://src/pest.gd")
var g
var failed=false

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func key(k):
	var event=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=k
	g.handle_input(event)

func offer():
	g.bounty.pending.append(Pest.KILLER_BEE)
	g.open_bounty()

func enemy(kind):
	var e=g.make_pest(kind,Vector3(0,4,-30))
	g.bugs.append(e)
	return e

func drops():
	g.begin(2)
	g.points.earn(8000)
	var bee=enemy(Pest.KILLER_BEE)
	var scorpion=enemy(Pest.SCORPION)
	var shell=g.send_flight(g.Arc.HEAVY,bee.position,bee.position,.5,10000.,6.,1,null,true)
	g.blast(shell,bee)
	g.hurt(bee,999.,1)
	g.firing=true
	g.tick(.02)
	check(g.mode==g.BOUNTY and g.bounty.pending==[Pest.KILLER_BEE,Pest.SCORPION],"double drop exactly once")
	var now=g.elapsed
	var streak=g.points.time_left
	var cards=g.perks.pending()
	key(KEY_P)
	g._process(.06)
	key(KEY_F1)
	key(KEY_ESCAPE)
	check(g.mode==g.BOUNTY and not g.firing and g.elapsed==now and streak==g.points.time_left,"modal pause, manual, input")
	key(KEY_3)
	check(g.mode==g.BOUNTY and g.bounty.pending.size()==1,"second drop queued")
	key(KEY_3)
	check(g.mode==g.PLAY and g.points.stacks==2 and g.selected==0 and g.perks.pending()==cards and cards>=1,"independent rewards")
	g.begin()
	g.hurt(enemy(Pest.BEETLE),10000.,0)
	g.hurt(enemy(Pest.QUEEN),100000.,0)
	g.hurt(enemy(Pest.SCORPION),10000.,1,false)
	g.tick(.02)
	check(g.mode==g.BOUNTY and g.bounty.pending==[Pest.SCORPION],"AI eligible, no ordinary or queen bounty")
	key(KEY_2)
	g.begin()
	g.hurt(enemy(Pest.KILLER_BEE),10000.,1)
	g.hp=0.
	g.tick(.02)
	check(g.mode==g.LOST,"defeat takes precedence")

func repairs():
	for pair in [[-4.,2.],[-2.,2.],[-1.,2.5],[0.,3.],[1.,4.5],[2.,6.],[32.,50.]]:
		check(B.percent(pair[0])==pair[1],"asymmetric normal curve")
	g.begin()
	offer()
	key(KEY_1)
	key(KEY_4)
	check(g.mode==g.BOUNTY and g.bounty.buying==0,"full core cannot waste a reward")
	g.hp=1000.
	var rng=RandomNumberGenerator.new()
	rng.seed=777
	g.bounty.rng.seed=777
	var goal=g.hp+roundf(B.percent(rng.randfn())*g.max_hp*.01)
	key(KEY_1)
	check(g.bounty.repair_target==goal and g.hp==1000.,"sample only upon selection")
	g.bounty.tick(g,1.)
	check(g.hp==1030.,"30 HP per second")
	g.base_hit(50.)
	g.bounty.tick(g,1.)
	check(g.hp==1010. and g.bounty.repair_target==goal,"damage leaves the goal unchanged")
	g.bounty.tick(g,99.)
	g.base_hit(1.)
	g.bounty.tick(g,1.)
	check(g.hp==goal-1. and g.bounty.repair_target==0.,"no healing after reaching goal")
	g.hp=g.max_hp-2.
	offer()
	key(KEY_1)
	check(g.bounty.repair_target==g.max_hp,"full health clamp")
	g.bounty.tick(g,.2)
	check(g.hp==g.max_hp,"no overhealing")

func weapons():
	g.begin()
	g.towers[0].rate=450
	g.towers[3].rate=1500
	g.towers[1].delay=1.2
	for tower in g.towers:
		tower.heat=1.
		tower.locked=2.
	offer()
	key(KEY_2)
	g.adjust_rate(-1)
	check(is_equal_approx(g.towers[1].delay,.8),"accelerate existing reload")
	for t in g.towers:
		t.delay=0.
		t.spin=1.
		var rpm=[1200,72,360,3000][t.idx]
		check(t.rate==rpm and t.firing_rate()==rpm,"max settings and 1.5x cannon")
		t.discharge(true)
		check(is_equal_approx(t.delay,60./rpm),"actual shot interval")
		if t.idx==1:check(is_equal_approx(t.auto_rest,1.32),"AI cannon cadence")
		for i in 100:t.discharge(false)
		check(t.heat==0. and t.locked==0.,"no overheating")
	g.bounty.tick(g,9.9)
	check(g.towers[1].rate==72,"10 seconds active")
	g.bounty.tick(g,.11)
	for t in g.towers:
		check(not t.overdrive and t.rate==[450,48,360,1500][t.idx],"original RPM restored")
		t.discharge(false)
		check(t.heat>0.,"normal heat resumes")
	offer()
	key(KEY_2)
	offer()
	key(KEY_2)
	check(g.bounty.seconds==20. and g.towers[1].rate==72,"extend duration only")

func ledger():
	g.begin()
	g.points.earn(1000)
	for i in 2:
		offer()
		key(KEY_3)
	var p=g.points
	for i in 100:p.earn(1)
	check(is_equal_approx(p.factor(),1.1025) and p.combat==1110 and p.wave_points==1110,"fractional awards, no retroactive bonus")
	p.reward(g.Scoring.MULTI,100)
	check(p.bonuses[g.Scoring.MULTI]==111 and p.feed[0].points==111,"bonus and feed with prior fraction")
	g.hp=500.
	p.combat=249
	offer()
	key(KEY_4)
	check(g.bounty.buying==0 and g.mode==g.BOUNTY,"insufficient score")
	p.combat=749
	key(KEY_4)
	check(g.bounty.buying==2,"affordable clamp")
	key(KEY_ESCAPE)
	check(p.combat==749 and g.bounty.buying==0 and g.mode==g.BOUNTY,"cancel without charge")
	p.combat=50500
	key(KEY_4)
	check(g.bounty.buying==200,"200 cap")
	key(KEY_LEFT)
	key(KEY_ENTER)
	check(g.mode==g.PLAY and g.hp==699. and p.combat==750 and p.wave_points==1221,"confirmed amount and progress")
	g.hp=g.max_hp-1.
	offer()
	key(KEY_4)
	check(g.bounty.buying==1,"missing HP clamp")
	key(KEY_ENTER)
	check(g.hp==g.max_hp and p.combat==500,"only pay for missing HP")
	g.finish(true)
	check(g.score==500+roundi(g.hp*2.*1.1025),"final score")
	p.stacks=22
	check(is_equal_approx(p.factor(),2.92526072),"22 stacked awards")

func checkpoints():
	g.begin(2)
	g.hp=500.
	g.points.stacks=2
	g.points.earn(3)
	g.bounty.repair_target=1300.
	offer()
	key(KEY_2)
	g.remaining=0
	g.direct_wave(.02)
	check(g.intermission>0. and g.hp==700.,"wave clear")
	g.tick(1.)
	check(g.bounty.seconds==10. and g.hp==700.,"intermission preserves timers")
	var saved=g.wave_snapshot()
	g.begin(3,saved)
	check(g.points.stacks==2 and g.points.wave_points==0 and g.points.combat==3,"score checkpoint")
	check(g.bounty.seconds==10. and g.towers[1].rate==72 and g.bounty.repair_target==1300.,"effect checkpoint")
	g.begin(2,{"score":251})
	check(g.bounty.seconds==0. and g.bounty.repair_target==0. and g.towers[1].rate==48 and g.points.stacks==0 and g.score==251,"legacy and reset")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.muted=true
	g.set_process(false)
	g.difficulty=1
	drops()
	repairs()
	weapons()
	ledger()
	checkpoints()
	print("Bounty test ","FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
