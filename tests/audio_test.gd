extends SceneTree

var g
var mix
var failed=false

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func key(code):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	g.handle_input(event)

func mouse(x,y,pressed=true,button=MOUSE_BUTTON_LEFT):
	var event=InputEventMouseButton.new()
	event.position=g.hud.offset+g.hud.ratio*Vector2(x,y)
	event.pressed=pressed
	event.button_index=button
	g.handle_input(event)

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	g.muted=false
	AudioServer.set_bus_mute(0,false)
	mix=g.mix
	mix.enabled=true
	for i in 3:mix.set_level(i,100)
	for deck in g.music.decks:check(deck.bus=="Music","music route")
	for player in g.channels:check(player.bus=="Battle","combat route")
	if g.motor:check(g.motor.bus=="Battle","rotor route")
	check(mix.players.size()==15,"full cue set")
	for id in mix.players:
		var p=mix.players[id]
		check(p.bus=="Interface",id+" bus")
		check(p.stream.get_length()>0. and p.stream.get_length()<(.5 if id.begins_with("ui_") else 1.),id+" duration")
		check(p.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,id+" plays once")

	mouse(800,450)
	check(mix.players.ui_click.playing,"menu click")
	g.option("audio")
	check(g.mode==g.AUDIO,"open audio")
	mouse(708,342)
	var drag=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=g.hud.offset+g.hud.ratio*Vector2(903,342)
	g.handle_input(drag)
	check(mix.levels==[50,100,100],"live slider drag")
	mouse(903,342,false)
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")),linear_to_db(.5)),"actual gain")
	key(KEY_DOWN)
	key(KEY_LEFT)
	mouse(800,550,true,MOUSE_BUTTON_WHEEL_DOWN)
	check(mix.levels==[50,95,95],"keys and wheel")
	mouse(708,550)
	mouse(500,550,false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Battle")),"zero mutes battle")
	key(KEY_M)
	check(AudioServer.is_bus_mute(0),"global mute")
	key(KEY_M)
	check(not AudioServer.is_bus_mute(0) and mix.levels==[50,95,0],"unmute preserves individual levels")
	var prefs=ConfigFile.new()
	mix.write(prefs)
	var copy=load("res://src/audio_mix.gd").new()
	copy.read(prefs)
	check(copy.levels==mix.levels,"settings round trip")
	copy.read(ConfigFile.new())
	check(copy.levels==[100,100,100],"old settings defaults")
	copy.free()
	g.option("reset_audio")
	check(mix.levels==[100,100,100] and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Battle")),"reset")
	key(KEY_ESCAPE)
	check(g.mode==g.TITLE,"return to title")

	g.begin()
	mix.stop()
	mouse(800,450)
	check(g.firing and not mix.players.ui_click.playing,"no UI click on fire")
	mouse(800,450,false)
	for i in [1,2,3,0]:
		g.switch_to(i)
		var player=mix.players[mix.MOUNTS[i]]
		check(player.playing,"mount "+str(i))
		player.stop()
		g.switch_to(i)
		check(not player.playing,"same tower silent")
	g.tick(.02)
	check(mix.gap==0.,"no initial ready chime")
	g.cds=[.01,.01,.01]
	g.points.wave_points=g.perks.threshold(1)
	g.tick(.02)
	check(mix.players.ready_charm.playing and mix.pending==["ready_sky","ready_cluster","perk_ready"],"simultaneous cues")
	for id in ["ready_sky","ready_cluster","perk_ready"]:
		mix._process(.25)
		check(mix.players[id].playing,"staggered "+id)
	mix.stop()
	g.tick(.02)
	check(mix.gap==0. and mix.pending.is_empty(),"no repeated unlock or ready alerts")
	g.pause()
	g.option("audio")
	var before=g.elapsed
	g._process(.03)
	check(g.mode==g.AUDIO and g.elapsed==before,"battle frozen")
	key(KEY_ENTER)
	check(g.mode==g.PAUSE,"return to pause")
	g.resume()
	g.bounty.pending.append(g.Pest.SCORPION)
	g.open_bounty()
	check(mix.players.elite_reward.playing,"elite reward")
	await create_timer(1.).timeout
	for player in mix.players.values():check(not player.playing,"cue finished")
	if not failed:print("AUDIO PASS | 15 cues, routing, controls, persistence, combat triggers")
	g.shutdown(1 if failed else 0)
