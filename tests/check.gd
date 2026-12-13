extends Node
# Run with -- --verify, optionally in headless mode. No user preferences are written.
var game
var errors=0
func expect(value,caption):
	if not value:
		errors+=1
		push_error("FAIL "+caption)
	else:print("OK ",caption)

func start(g):
	game=g
	call_deferred("run")

func picture(filename):
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	game.get_viewport().get_texture().get_image().save_png("user://"+filename+".png")

func run():
	if "--bench" in OS.get_cmdline_user_args():
		await benchmark()
	elif DisplayServer.get_name()=="headless":
		await simulate()
	else:
		if "--invasion" in OS.get_cmdline_user_args():
			await invasion_preview()
			print("INVASION PREVIEW COMPLETE")
			game.shutdown()
			return
		if "--update-preview" in OS.get_cmdline_user_args():
			await update_preview()
			game.shutdown(0)
			return
		await picture("title")
		game.option("map")
		await picture("violet")
		game.option("map")
		await picture("frost")
		game.set_map(52341)
		game.option("book")
		await picture("book")
		game.option("back")
		game.begin()
		game.set_process(false)
		for i in 6:
			game.spawn(i,i).position=[Vector3(1.2,5.,-14),Vector3(-9,1.5,-18),Vector3(6,1,-19),Vector3(8,7,-17),Vector3(-2,.84,-13),Vector3(11,2.5,-26)][i]
		game.wave=6
		game.remaining=66
		game.firing=true
		for i in 38:
			game.tick(.033)
			game.hud.queue_redraw()
			if i%7==0:await get_tree().process_frame
		game.banner_t=0
		game.hud.queue_redraw()
		await picture("battle")
		for j in [1,2,3]:
			game.switch_to(j)
			game.point_at(Vector3(0,2,-22))
			for i in 8:game.tick(.032)
			game.hud.queue_redraw()
			await picture("view%d"%j)
		game.cast(2)
		for i in 35:game.tick(.033)
		game.hud.queue_redraw()
		await picture("cluster")
		game.center_threat()
		game.zoom=true
		for i in 13:game.tick(.033)
		game.hud.queue_redraw()
		await picture("zoom")
		game.pause()
		game.hud.queue_redraw()
		await picture("pause")
		game.finish(true)
		game.hud.queue_redraw()
		await picture("win")
		await update_preview()
	print("VERIFY COMPLETE errors=",errors)
	game.shutdown(1 if errors>0 else 0)

func invasion_preview():
	var g=game
	g.to_menu()
	await picture("title")
	g.option("difficulty0")
	await picture("easy")
	g.option("difficulty2")
	g.option("book")
	await picture("book")
	g.option("back")
	g.option("difficulty1")
	g.begin()
	g.set_process(false)
	g.wave=6
	g.remaining=203
	g.banner_t=0
	g.point_at(Vector3(0.,3.55,-20.))
	g.update_camera(.01)
	var queen=g.spawn(g.Pest.QUEEN,3,Vector3(-3.,0,-29.))
	var moth=g.spawn(g.Pest.MOTH,3,Vector3(3.9,0,-14.4))
	moth.position.y=6.83
	moth.rotation.y=-.335
	var ant=g.spawn(g.Pest.ANT,3,Vector3(-1.8,0,-12.73))
	ant.rotation.y=-.72
	var locust=g.spawn(g.Pest.LOCUST,3,Vector3(-8.,0,-12.8))
	locust.rotation.y=.86
	locust.position.y=6.51
	var a=g.spawn(g.Pest.LOCUST,3,Vector3(6.5,0,-18.))
	a.position.y=1.16
	a.airborne=false
	a.rotation.y=-.83
	for j in 5:
		var bug=g.spawn(g.Pest.ANT,3,Vector3(-9.+j*3.,0,-19.-2.*abs(j-2)))
		bug.rotation.y=-.49
	for e in g.bugs:
		e.last_position=e.position
		e.animate(.23)
	queen.stinger_timer=0.
	g.Swarm.queen_tick(g,.01)
	var orb=g.send_flight(g.Arc.VENOM,locust.position,g.camera.position-Vector3(0,1,1),1.65,19.,0.,-2)
	orb.make_venom(g.fx)
	for j in 18:
		g.fx.tick(.03)
		g.move_flights(.03)
	g.hud.queue_redraw()
	await picture("invasion")
	moth.mist_target=0
	moth.cooldown=0.
	g.Swarm.moth(g,moth,0.)
	for j in 24:
		g.fx.tick(.03)
		g.move_flights(.03)
	g.hud.queue_redraw()
	await picture("mist")
	for j in 22:
		g.fx.tick(.03)
		g.move_flights(.03)
	g.hud.queue_redraw()
	await picture("disabled")

func update_preview():
	var g=game
	g.set_process(false)
	g.set_map(52341)
	g.begin()
	g.wave=3
	g.selected=3
	g.towers[0].mount.visible=true
	g.towers[3].mount.visible=false
	g.point_at(Vector3(-2.,2.02,-20.))
	g.update_camera(.01)
	g.banner_t=0.
	g.remaining=39
	var larva=g.spawn(g.Pest.CATERPILLAR,2)
	larva.position=Vector3(-8.81,1.13,-16.79)
	larva.rotation.y=1.07
	var mosquito=g.spawn(g.Pest.MOSQUITO,4)
	mosquito.position=Vector3(1.3,7.5,-12.6)
	mosquito.rotation.y=-1.12
	var confused=g.spawn(g.Pest.HORNET,3)
	confused.position=Vector3(-12.,6.53,-18.)
	confused.rotation.y=.72
	confused.charmed=7.4
	var m=g.spawn(g.Pest.MOSQUITO,1)
	m.position=Vector3(3.34,5.,-29.3)
	m.rotation.y=-.33
	var e=g.spawn(g.Pest.CATERPILLAR,5)
	e.position=Vector3(6.8,1.18,-18.)
	e.rotation.y=-1.28
	for bug in g.bugs:
		bug.last_position=bug.position
		bug.animate(.4)
	var spike=g.fire_spine(larva)
	for j in 20:
		g.fx.tick(.033)
		g.move_flights(.033)
	for j in 5:
		g.firing=true
		g.operate(g.towers[3],.033)
		g.fx.tick(.033)
		g.move_flights(.033)
	g.hud.queue_redraw()
	await picture("new_enemies")
	g.point_at(spike.position)
	g.update_camera(.0)
	g.hud.queue_redraw()
	await picture("spine")
	g.option("book")
	g.hud.queue_redraw()
	await picture("book")

func press(code):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	game.handle_input(event)

func benchmark():
	var g=game
	await get_tree().process_frame
	g.hud.click_at(g.hud.offset+Vector2(212,508)*g.hud.ratio)
	expect(g.mode==g.PLAY,"click start")
	press(KEY_4)
	press(KEY_BRACKETRIGHT)
	expect(g.selected==3 and g.towers[3].rate==2100,"key switch and rate")
	press(KEY_ESCAPE)
	expect(g.mode==g.PAUSE,"pause")
	press(KEY_F1)
	expect(g.mode==g.BOOK,"manual")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	expect(g.mode==g.PLAY,"resume")
	g.spawn_t=12.
	for j in 14:
		g.spawn(j%5,j%7)
	g.firing=true
	for j in 28:await get_tree().process_frame
	var ts=Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	var section=ts
	for j in 120:
		if j%30==29:
			print("30 frames: ",Time.get_ticks_msec()-section," ms. Process ",Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
			section=Time.get_ticks_msec()
			if "--profile" in OS.get_cmdline_user_args():
				if j==29:g.hud.hide()
				if j==59:g.valley.hide()
				if j==89:g.hide()
		if j%30==20:
			print("Render ms gpu ",RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())," cpu ",RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if j==45:press(KEY_F)
		if j==91:press(KEY_Q)
		if j==57:press(KEY_2)
		if j%15==0:press(KEY_C)
		await get_tree().process_frame
	print("120 frames took ",Time.get_ticks_msec()-ts," ms, shots ",g.towers[3].shots," kills ",g.kills)
	expect(g.towers[3].shots>0,"fire")

func simulate():
	var g=game
	g.set_process(false)
	g.begin()
	for i in [0,3]:
		g.switch_to(i)
		for j in 20:g.adjust_rate(1)
		expect(g.towers[i].rate==g.Tower.HIGH[i],"upper limit "+str(i))
		for j in 20:g.adjust_rate(-1)
		expect(g.towers[i].rate==g.Tower.LOW[i],"lower limit "+str(i))
	var a=g.spawn(0,0)
	a.position=Vector3(-6,4,-14)
	var b=g.spawn(2,5)
	b.position=Vector3(6,1,-13)
	for i in 4:
		g.switch_to(i)
		g.tick(.016)
		var ok=true
		for t in g.towers:
			if t.idx==i:continue
			if t.tracking!=g.closest(t.origin): ok=false
		expect(ok,"AI nearest handover "+str(i))
	g.point_at(a.position)
	g.update_camera(0.)
	g.cast(0)
	expect(a.charmed>0 and g.closest(a.position)==b,"charm excludes ally")
	var before=b.hp
	for f in g.flights:f.deactivate()
	g.flights.clear()
	g.invasion(a,.2)
	expect(b.hp==before and g.flights.size()==1,"charm attack is not instantaneous")
	for j in 20:g.move_flights(.04)
	expect(b.hp<before,"charmed damage")
	g.cast(1)
	g.cast(2)
	expect(g.flights.size()>=20,"air support")
	g.pause()
	g.resume()
	mechanics()
	expansion()
	var custom_seed=13855
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			custom_seed=arg.trim_prefix("--map=").to_int()
			g.set_map(custom_seed)
	for autoplay in [false,true]:
		g.difficulty=0 if "--easy" in OS.get_cmdline_user_args() else (2 if "--hard" in OS.get_cmdline_user_args() else 1)
		seed(custom_seed)
		g.begin()
		var step=.05
		var last=0
		for i in 15200:
			if g.mode!=g.PLAY:break
			if autoplay:
				var player=g.towers[g.selected]
				if player.locked>0 or player.disabled>0 or (player.idx==1 and player.delay>.6):
					for j in range(1,4):
						var spare=g.towers[(g.selected+j)%4]
						if spare.locked<=0 and spare.disabled<=0 and spare.heat<.84:
							g.switch_to(spare.idx)
							break
				var next=g.closest(g.camera.position)
				g.firing=next!=null
				if next:
					g.point_at(next.position)
					g.update_camera(.0)
					if g.bugs.size()>7 or next.kind==5:
						if g.cds[1]<=0.:g.cast(1)
						elif g.cds[2]<=0.:g.cast(2)
						elif g.cds[0]<=0. and next.kind!=5:g.cast(0)
			g.tick(step)
			if last!=g.wave:
				last=g.wave
				print("wave ",g.wave,"  core ",g.hp,"  kills ",g.kills,"  seconds ",g.elapsed)
			if i%200==0:await get_tree().process_frame
		if g.mode==g.WIN:
			expect(g.kills+g.detonated==924 and g.summoned>0,"exact encounter budget with queen minions")
			expect(g.elapsed>408 and g.elapsed<618,"longer campaign")
		print("summons=",g.summoned," / detonations=",g.detonated)
		print("auto-player=",autoplay," state=",g.mode," hp=",g.hp," kills=",g.kills," wave=",g.wave," elapsed=",g.elapsed)
		expect(g.mode==(g.WIN if autoplay else g.LOST),"balance")
	g.to_menu()
	var old_map=g.map_id
	g.option("map")
	expect(g.map_id!=old_map,"new map")
	await get_tree().process_frame

func mechanics():
	var g=game
	for i in 4:
		g.begin()
		g.switch_to(i)
		var pest=g.spawn(g.Pest.BEETLE,3)
		pest.charmed=9.
		pest.position=g.camera.position+Vector3(0.,-1.5,-24.)
		pest.last_position=pest.position
		g.point_at(pest.position)
		g.update_camera(.0)
		var init=pest.hp
		expect(g.aim()[0]==pest and g.closest(pest.position)==null,"player-only lock on confused pest "+str(i))
		g.hurt(pest,36.,i,false)
		g.firing=true
		g.operate(g.towers[i],.01)
		expect(pest.hp==init and g.flights.size()==1,"delayed shot and AI protection "+str(i))
		var f=g.flights.front()
		var mid=f.sample(.5)
		expect(mid.y>(f.a.y+f.sample(1.).y)*.5,"gravity curve "+str(i))
		for step in 55:g.move_flights(.04)
		expect(pest.hp<init and g.flights.is_empty(),"manual attack against confused target "+str(i))
		g.begin()
		g.switch_to(i)
		var larva=g.spawn(g.Pest.CATERPILLAR,3)
		larva.position=Vector3(-4,1.,-27.)
		larva.last_position=larva.position
		var spike=g.fire_spine(larva)
		for step in 12:g.move_flights(.05)
		g.point_at(spike.position)
		g.update_camera(.0)
		expect(g.aim()[0]==spike,"can select flying spine "+str(i))
		g.firing=true
		g.operate(g.towers[i],.01)
		for step in 50:g.move_flights(.065)
		expect(spike.dead and g.spines.is_empty() and g.intercepted==1 and g.hp==g.CORE,"spine interception "+str(i))
	g.begin()
	var attacker=g.spawn(g.Pest.CATERPILLAR,3)
	attacker.position=attacker.target
	attacker.cooldown=0.
	g.invasion(attacker,.05)
	expect(g.spines.size()==1 and attacker.segments.size()==7,"larva shoots flying spine")
	var thorn=g.spines.front()
	expect(thorn.duration>1.4 and thorn.sample(.5).y>(thorn.a.y+thorn.b.y)*.5,"spine visible arc")
	for step in 60:g.move_flights(.05)
	expect(g.hp==g.CORE-g.Pest.DAMAGE[attacker.kind] and g.spines.is_empty(),"missed spine hits base once")
	g.begin()
	g.switch_to(3)
	var gatling=g.towers[3]
	g.firing=true
	for j in 2:g.operate(gatling,.029)
	var local_a=gatling.to_local(g.flights[0].a)
	var local_b=gatling.to_local(g.flights[1].a)
	expect(local_a.x*local_b.x<0 and gatling.flashes.all(func(l):return l.light_energy>0.),"both sides fire independently")
	var fly=g.spawn(g.Pest.MOSQUITO,3)
	fly.position=Vector3(0,7,-35)
	fly.flight_center=fly.position
	fly.target=Vector3(0,6,-9)
	var x_range=Vector2.ZERO
	var y_range=Vector2(7,7)
	for j in 250:
		g.invasion(fly,.04)
		x_range=Vector2(minf(x_range.x,fly.position.x),maxf(x_range.y,fly.position.x))
		y_range=Vector2(minf(y_range.x,fly.position.y),maxf(y_range.y,fly.position.y))
	expect(x_range.y-x_range.x>3. and y_range.y-y_range.x>2. and fly.position.z> -13,"mosquito weaves, dives and approaches")

func expansion():
	var g=game
	g.to_menu()
	for i in 3:
		press(KEY_1+i)
		expect(g.difficulty==i,"title difficulty "+str(i))
		g.begin()
		var expected_hp=900. if i==2 else 1800.
		var factor=.5 if i==0 else 1.
		expect(g.max_hp==expected_hp and g.hp==expected_hp,"initial core health")
		g.hp-=10.
		g.remaining=0
		g.direct_wave(.01)
		expect(g.hp==expected_hp,"repair respects cap")
		var ok=true
		for t in g.towers:
			t.discharge(false)
			ok=ok and is_equal_approx(t.heat,g.Tower.HEAT[t.idx]*factor)
			t.heat=.999
			t.discharge(true)
			ok=ok and is_equal_approx(t.locked,2.25*factor)
		expect(ok,"all towers and AI heat scaling")
		var subject=g.spawn(g.Pest.BEETLE,3)
		g.point_at(subject.position)
		g.update_camera(0.)
		for k in 3:g.cast(k)
		expect(g.cds==[22.*factor,32.*factor,26.*factor],"all skill cooldowns")
		g.to_menu()
	press(KEY_2)
	g.begin()
	var scaled=true
	for k in g.Pest.NAMES.size():
		var e=g.spawn(k,3)
		scaled=scaled and is_equal_approx(e.scale.x,g.Pest.SIZE[k]*.67) and is_equal_approx(e.radius,g.Pest.RADII[k]*.67)
	expect(scaled,"all 11 models and collision radii scaled")
	expect(g.valley.nests.all(func(n):return Vector2(n.x,n.z).length()>=55.49 and Vector2(n.x,n.z).length()<=72.01),"expanded map spawn radius")
	expect(g.WAVES==[90,114,144,168,192,216] and g.DENSITY==1.5,"triple wave counts and increased rate")
	g.begin()
	var moth=g.spawn(g.Pest.MOTH,3)
	moth.position=g.camera.position+Vector3(0,0,-10.5)
	moth.target=moth.position
	g.invasion(moth,.02)
	expect(moth.mist_target==0 and g.towers[0].disabled==0.,"moth picks nearest tower")
	for j in 23:g.invasion(moth,.05)
	expect(g.flights.size()==1 and g.towers[0].disabled==0.,"mist must travel to tower")
	g.switch_to(3)
	for j in 25:g.move_flights(.05)
	var t=g.towers[0]
	expect(t.disabled==5. and g.towers[3].disabled==0. and g.hp==g.CORE,"mist disables original tower only")
	g.operate(t,2.)
	g.switch_to(0)
	g.firing=true
	g.operate(t,2.99)
	expect(t.shots==0 and t.disabled>0.,"both AI and player blocked before 5 s")
	g.operate(t,.02)
	expect(t.shots>0 and t.disabled==0.,"tower recovers after 5 s")
	g.begin()
	var ant=g.spawn(g.Pest.ANT,3)
	ant.position=ant.target
	g.invasion(ant,.016)
	expect(ant.dead and g.hp==g.CORE-g.Pest.DAMAGE[g.Pest.ANT] and g.detonated==1,"ant self-destructs at core")
	g.begin()
	var locust=g.spawn(g.Pest.LOCUST,3)
	locust.position=Vector3(0,6,-27)
	locust.target=Vector3(0,6,-9)
	locust.cooldown=0.
	locust.air_time=1.2
	g.invasion(locust,.05)
	expect(g.flights.size()==1 and g.flights[0].kind==g.Arc.VENOM and is_instance_valid(g.flights[0].model),"airborne locust launches brown venom")
	var landed=false
	var leaped=false
	var relaunch=false
	for j in 112:
		g.invasion(locust,.05)
		if not locust.airborne and locust.jump_phase==0.:landed=true
		if landed and not locust.airborne and locust.position.y>2.3:leaped=true
		if leaped and locust.airborne:relaunch=true
	expect(landed and leaped and relaunch,"locust flight landing jump and takeoff")
	g.begin()
	g.wave=6
	g.remaining=7
	var queen=g.spawn(g.Pest.QUEEN,3,Vector3(0,0,-27.))
	queen.summon_timer=0.
	queen.stinger_timer=0.
	g.Swarm.queen_tick(g,.02)
	var nearby=true
	for e in g.bugs:
		if e==queen:continue
		nearby=nearby and e.kind!=g.Pest.QUEEN and Vector2(e.position.x,e.position.z+27.).length()<=5.81
	expect(nearby and g.summoned>=2 and g.summoned+g.remaining==7,"queen summons nearby within budget")
	var sting=g.spines[0]
	g.switch_to(3)
	g.move_flights(.25)
	expect(sting.kind==g.Arc.GUIDED and sting.b.x< -3.,"queen stinger follows station switch")
	g.point_at(sting.position)
	g.update_camera(0.)
	g.firing=true
	for j in 8:
		g.point_at(sting.position)
		g.update_camera(.04)
		g.operate(g.towers[3],.04)
		g.move_flights(.04)
	for j in 48:g.move_flights(.04)
	expect(g.intercepted==1 and g.spines.is_empty() and g.hp==g.CORE,"guided stinger destroyed in flight")

