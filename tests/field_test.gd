extends SceneTree
# Run separately from the balance bot with --headless -s res://tests/field_test.gd.
var g
var failed=false

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func key(code):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	g.handle_input(e)

func mouse(button,down=true):
	var e=InputEventMouseButton.new()
	e.button_index=button
	e.pressed=down
	e.position=g.hud.offset+g.hud.ratio*Vector2(420,330)
	g.handle_input(e)

func check_manual():
	var m=g.hud.manual
	g.begin()
	var elapsed=g.elapsed
	var rate=g.towers[0].rate
	seed(739)
	var expected=randi()
	seed(739)
	key(KEY_F1)
	check(g.mode==g.BOOK and m.tab==0,"F1")
	key(KEY_RIGHT)
	check(m.page==1,"next chapter")
	key(KEY_F2)
	check(m.tab==1,"F2 from manual")
	check(m.viewer.actor.kind==g.Pest.APHID,"first pest")
	key(KEY_LEFT)
	check(m.viewer.actor.kind==g.Pest.QUEEN and m.page==15,"wrap to queen")
	key(KEY_RIGHT)
	check(m.viewer.actor.kind==g.Pest.APHID and m.page==0,"wrap to aphid")
	for tab in 5:
		m.choose("tab"+str(tab))
		var names=m.titles(g)
		check(names.size()==m.RECORDS[tab].size(),"missing entries")
		for i in names.size():
			m.choose("item"+str(i))
			if tab==1:
				var kind=m.viewer.actor.kind
				check(names[i]==g.Pest.NAMES[kind] and names.count(names[i])==1,"unique matching pest model")
				check("".join(m.wrapped[0])==m.RECORDS[1][kind][1],"matching pest description")
				check(m.stats(g).begins_with("基础生命  %d "%g.Pest.HEALTH[kind]),"matching pest health")
				check(m.stats(g).contains("魅惑免疫")==(kind in g.Pest.CHARM_IMMUNE),"matching charm immunity")
			check(m.viewer.bounds.has_volume() and m.wrapped.size()==3,"model or text missing")
			for lines in m.wrapped:check(lines.size()<=3,"text overflow")
			g._process(.04)
	check(expected==randi(),"preview changed gameplay RNG")
	var v=m.viewer
	var start=v.yaw
	g._process(.05)
	check(v.yaw!=start,"automatic rotation")
	mouse(MOUSE_BUTTON_WHEEL_UP)
	check(v.zoom>1. and g.towers[0].rate==rate,"zoom changed weapon RPM")
	mouse(MOUSE_BUTTON_LEFT)
	var move=InputEventMouseMotion.new()
	move.relative=Vector2(33,27)
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	g.handle_input(move)
	mouse(MOUSE_BUTTON_LEFT,false)
	check(v.pitch>.3 and not v.dragging,"drag")
	key(KEY_R)
	key(KEY_SPACE)
	start=v.yaw
	g._process(.05)
	check(v.zoom==1. and start==v.yaw,"reset and pause rotation")
	key(KEY_ESCAPE)
	check(g.mode==g.PAUSE and not is_instance_valid(v),"return from book")
	key(KEY_ESCAPE)
	check(g.mode==g.PLAY and g.elapsed==elapsed and not g.firing,"battle advanced")
	check(m.RECORDS[1].size()==16,"pest atlas")
	print("Manual: ",m.RECORDS[0].size()," chapters, 26 entries, input and paused battle checked")

func check_waves():
	var other=g.plan_aphids(78412)
	for i in 6:
		check(g.wave_total(i,78412)==g.WAVES[i]+other[i].size(),"saved map preview")
		g.begin(i+1)
		var total=g.wave_total(i)
		check(g.remaining_units()==total,"incorrect initial wave total")
		var seen=0
		var last=0
		var extras=0
		var roaches=0
		var groups={}
		var settled=0
		for step in 300:
			if g.remaining==0:break
			var first=g.bugs.size()
			g.spawn_t=0.
			g.direct_wave(.5)
			check(g.remaining_units()==total-settled,"inconsistent remaining count")
			for e in g.bugs.slice(first):
				if e.kind==g.Pest.ROACH:roaches+=1
				if e.kind!=g.Pest.QUEEN:e.dead=true
				if e.midge_group:
					if groups.has(e.midge_group):continue
					groups[e.midge_group]=true
				if e.dead:settled+=1
				if e.kind==g.Pest.APHID:
					check(seen-last>=7 and seen-last<=10,"aphid gap outside 7..10")
					extras+=1
					last=seen
				else:seen+=1
		check(g.remaining==0 and seen==g.WAVES[i] and seen+extras==total,"incorrect spawn totals")
		check(roaches==[0,4,6,8,10,12][i],"roach count")
		check(seen-last<10 and groups.size()==2*ceili((i+1)*.5),"missing aphids or midges")
		if i==5:
			check(g.summoned>0,"test did not exercise queen reinforcements")
			g.queen.dead=true
		check(g.remaining_units()==0,"unresolved targets")
		print("Wave ",i+1," = ",seen," + ",extras," aphids = ",total)

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	g.set_map(52341)
	check_manual()
	check_waves()
	print("Field test ", "FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
