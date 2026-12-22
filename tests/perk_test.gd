extends SceneTree
const Run=preload("res://src/perk_run.gd")
const Cards=Run.Catalog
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

func selection():
	var p=Run.new()
	var seen={}
	for map in 80:
		p.restore({},0,map)
		for wave in range(1,7):
			var threshold=Run.threshold(wave)
			check(not p.unlock(wave,threshold-1),"early unlock")
			check(p.unlock(wave,threshold) and not p.unlock(wave,999999),"one unlock")
			check(p.draw() and p.offers.size()==5,"five candidates")
			for id in p.offers:
				seen[id]=true
				check(Cards.eligible(id,p.owned) and p.offers.count(id)==1,"ineligible card")
			p.choose(map%5)
		check(p.owned.size()==6 and p.pending()==0,"six cards")
	check(seen.size()==Cards.CARDS.size(),"coverage")
	p.restore({},3,123)
	p.draw()
	var saved=p.snapshot()
	var prior=p.offers.duplicate()
	check(p.draw(true) and p.offers!=prior,"reroll")
	var rolled=p.offers.duplicate()
	p.restore(saved,3,123)
	check(p.offers==prior and p.draw(true) and p.offers==rolled,"snapshot RNG")
	check(p.draw(true) and not p.draw(true) and p.rerolls==0,"reroll cap")
	p.restore({"owned":["unknown"]},1,123)
	check(p.pending()==1,"retired card compensation")

func inputs():
	g.begin()
	g.points.earn(Run.BASE-1)
	g.tick(.02)
	check(g.perk_flare==0.,"no early flare")
	g.points.earn(1)
	g.tick(.02)
	check(g.perk_flare==.4,"unlock starts flare")
	for i in 7:g.tick(.05)
	check(is_equal_approx(g.perk_flare,.05),"no repeated flare")
	g.tick(.05)
	check(is_zero_approx(g.perk_flare) and g.perks.pending()==1,"flare ends after 400 ms")
	g.firing=true
	g.zoom=true
	key(KEY_P)
	var elapsed=g.elapsed
	g._process(.08)
	check(g.mode==g.PERKS and not g.firing and not g.zoom and elapsed==g.elapsed,"pause")
	var initial=g.perks.offers.duplicate()
	key(KEY_ESCAPE)
	key(KEY_P)
	check(g.perks.offers==initial,"no free reroll")
	key(KEY_F1)
	key(KEY_ESCAPE)
	check(g.mode==g.PERKS,"manual returns to cards")
	key(KEY_R)
	key(KEY_3)
	check(g.mode==g.PLAY and g.selected==0 and g.perks.owned.size()==1,"no input bleed")
	var saved=g.wave_snapshot()
	g.begin(2,saved)
	check(g.points.wave_points==0 and g.perks.pending()==0 and g.perks.rerolls==1,"continue")
	g.begin(4,{"score":88000})
	check(g.perks.pending()==3 and g.points.wave_points==0 and g.score==88000,"legacy")
	g.begin(6)
	check(g.perks.pending()==5 and g.score==0,"stage select")
	g.begin()
	g.remaining=0
	g.direct_wave(.01)
	check(g.perks.pending()==1 and g.intermission>0,"fallback")
	check(g.perk_flare==.4,"intermission flare")
	g.open_perks()
	check(g.perk_flare==0.,"menu clears flare")
	g.perk_action("pick0")
	var chosen=g.perks.owned.duplicate()
	g.start_wave()
	g.finish(false)
	g.option("begin")
	check(g.wave==2 and g.perks.owned==chosen and g.perks.pending()==0,"retry current wave")

func config_roundtrip():
	# Use the real ConfigFile codec without writing the player's progress.
	g.begin(3)
	g.open_perks()
	g.perk_action("pick0")
	g.perk_action("reroll")
	g.perk_action("close")
	g.perks.unlock(3,0,true)
	g.visitor_meters=[13,7,4]
	var data=g.wave_snapshot()
	var save=ConfigFile.new()
	save.set_value("1","checkpoint",data)
	var copy=ConfigFile.new()
	check(copy.parse(save.encode_to_text())==OK,"decode save")
	var next=g.perks.snapshot()
	g.perks.draw(true)
	var expected=g.perks.offers.duplicate()
	g.begin(4,copy.get_value("1","checkpoint"))
	check(g.perks.snapshot()==next and g.visitor_meters==[13,7,4],"preserve choices and counters")
	check(g.perks.draw(true) and g.perks.offers==expected,"next roll after continue")
	check(g.perks.pending()==2 and g.perks.rerolls==0,"no free rolls after load")

func effects():
	g.begin()
	var p=g.perks
	p.owned=Cards.CARDS.keys()
	p.owned.erase("solo")
	check(is_equal_approx(p.damage_factor(true),.85) and is_equal_approx(p.damage_factor(false),1.15),"auto")
	p.owned.erase("auto")
	p.owned.append("solo")
	check(p.damage_factor(true)==1.25 and p.damage_factor(false)==.8,"solo")
	p.owned.erase("solo")
	var t=g.towers[0]
	var u=g.towers[1]
	t.heat=.9
	u.heat=.9
	g.operate(t,.1)
	g.operate(u,.1)
	check(is_equal_approx(t.heat,.9-.1*.2599*1.2) and u.heat<t.heat,"cooling")
	g.switch_to(1)
	var heat=u.heat
	u.discharge(false)
	check(u.heat==heat and u.swap_cd==5.,"swap")
	u.heat=.999
	var muzzle=u.discharge(false)
	g.shoot(u,muzzle,Vector3.ZERO,null,false,.01)
	var shell=g.flights.back()
	check(u.locked==0 and u.heat==0 and p.nitro_used,"nitro")
	check(is_equal_approx(shell.r,4.08) and shell.direct_factor==1.25,"pierce")
	g.shoot(t,muzzle,Vector3.ZERO,null,false,.01)
	check(g.flights.back().r==6.75,"burst")
	g.shoot(g.towers[2],muzzle,Vector3.ZERO,null,false,.01)
	check(g.flights.back().redirects_left==2 and g.flights.back().guidance==1.15,"guide")
	var rotor=g.towers[3]
	rotor.spin=1.
	g.operate(rotor,.78)
	check(rotor.spin>.4,"coast")
	check(g.charm_duration(g.Pest.MITE)==8 and g.charm_duration(g.Pest.SCORPION)==4 and g.charm_duration(g.Pest.QUEEN)==0,"scent")
	var e=g.spawn(g.Pest.QUEEN,3)
	for f in g.flights:g.shot_damage(e,f,1.)
	check(e.max_hp-e.hp==63 and e.cross_hits.is_empty(),"cross")
	for kind in [g.Arc.WEB,g.Arc.SLIME]:
		var f=g.send_flight(kind,Vector3.UP,Vector3.ZERO,.01,0.,0.,-2)
		f.tower_id=0
	g.move_flights(.02)
	check(is_equal_approx(t.webbed,1.8) and is_equal_approx(t.slimed,2.4),"coat")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	g.difficulty=1
	selection()
	inputs()
	config_roundtrip()
	effects()
	print("Perk test ", "FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
