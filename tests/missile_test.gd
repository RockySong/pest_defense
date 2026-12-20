extends SceneTree

const Pest=preload("res://src/pest.gd")
var g
var tower
var size
var failed=false

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func place(e,offset,depth):
	var pixel=size*.5+offset*size.y*g.Tower.SEEKER_FOCUS
	e.position=g.camera.project_position(pixel,depth)
	e.last_position=e.position

func launch():
	tower.delay=0.
	var count=g.flights.size()
	g.operate_missiles(tower,.02)
	check(g.flights.size()==count+1,"one missile launched")
	return g.flights.back()

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	g.begin()
	g.switch_to(2)
	tower=g.towers[2]
	size=g.get_viewport().get_visible_rect().size
	var fast=g.spawn(Pest.ANT,0)
	var far=g.spawn(Pest.MIDGE,1)
	var behind=g.spawn(Pest.MOSQUITO,2)
	behind.position=g.camera.position+g.camera.basis.z*36.
	place(fast,Vector2(.78,0),20.)
	place(far,Vector2(-.28,.3),50.)
	check(g.missile_target(tower.origin,true)==fast,"baseline favors charging ant")
	check(g.missile_focus()==far,"screen distance wins over range and threat")
	g.operate_missiles(tower,.02)
	check(g.flights.is_empty(),"aiming alone never fires")
	g.firing=true
	var first=launch()
	check(first.follow==far and first.player_launched and not first.manual,"focused shot keeps normal guidance")
	check(launch().follow==far,"sustained aim can concentrate fire")
	place(fast,Vector2(0,.14),20.)
	check(launch().follow==fast and first.follow==far,"new aim changes only the next shot")
	fast.hp=1000.
	behind.dead=true
	place(fast,Vector2(1.4,0),20.)
	place(far,Vector2(.87,.87),50.)
	check(g.missile_focus()==null and launch().follow==fast,"outside circular ring, automatic allocation")
	fast.hp=1.
	far.hp=1000.
	check(launch().follow==far,"auto allocation respects in-flight damage")
	fast.hp=1000.
	place(far,Vector2(0,-.8),50.)
	check(g.missile_focus()==far,"inside ring")
	g.camera.fov=35.
	check(g.missile_focus()==null,"zoom uses projected screen distance")
	g.camera.fov=58.
	far.charmed=3.
	check(g.missile_focus()==null,"nearby charmed pests are ignored")
	place(far,Vector2.ZERO,50.)
	var direct=launch()
	check(direct.follow==far and direct.manual,"explicit charm override")
	far.charmed=0.
	g.selected=0
	var ai=launch()
	check(ai.follow==fast and not ai.player_launched,"AI ignores player reticle")
	if not failed:print("Missile test OK")
	g.shutdown(1 if failed else 0)
