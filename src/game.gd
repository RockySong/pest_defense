extends Node3D

const Swarm=preload("res://src/swarm.gd")
const Valley=preload("res://src/valley.gd")
const Pest=preload("res://src/pest.gd")
const Dragonfly=preload("res://src/dragonfly.gd")
const Visitor=preload("res://src/visitor.gd")
const SupportBug=preload("res://src/support_bug.gd")
const Shield=preload("res://src/shield.gd")
var shield=Shield.new()
const Tower=preload("res://src/tower.gd")
const Arc=preload("res://src/flight.gd")
const FX=preload("res://src/effects.gd")
const Hud=preload("res://src/hud.gd")
const Scoring=preload("res://src/scoring.gd")
const PerkRun=preload("res://src/perk_run.gd")
const Bounty=preload("res://src/bounty.gd")
enum { TITLE, PLAY, PAUSE, BOOK, WIN, LOST, STAGES, PERKS, BOUNTY, AUDIO }
var bounty=Bounty.new()
var bounty_ready_at=0.
var perks=PerkRun.new()
var before_perks=PLAY
const PERK_FLARE_TIME=.4
var perk_flare=0.
const CORE_HP=[1800.,2000.,900.]
const WAVES=[135,171,216,252,288,324]
var aphid_schedule=[]
var preview_map=-1
var preview_schedule=[]
var base_spawned=0
var aphids_spawned=0
const DENSITY=1.5*1.05
# Scale 5, 6, 7, 8 by 1.5, splitting half units equally up and down.
const MIDGE_FLOCK_SIZES=[7,8,9,9,10,11,12,12]
# Waves 4-6 ramped up too fast, so their spawn density is eased by 10% / 16% / 25%.
# Only the interval between groups grows; each group still spawns the same number of pests.
const WAVE_DENSITY=[1.,1.,1.,.9,.84,.75]
const LEVELS=["简单","普通","困难"]
var difficulty=1
const PROGRESS_PATH="user://progress.cfg"
var progress=ConfigFile.new()
var save_failed=false
var opening_wave=1
var opening_checkpoint={}
var max_hp=CORE_HP[1]
var summoned=0
var detonated=0
var midges_detonated=0
var aphids_eaten=0
var visitors=[]
var visitor_meters=[0,0,0]
var visitor_rng=RandomNumberGenerator.new()
var special_groups=[]
var reserved=0
const WAVE_NAMES=["初袭","地下奔流","毒雾来袭","甲壳洪流","天幕失守","虫后降临"]
const DRAWS=[
	[0,0,4,4,2,2,7,9,9,9],
	[4,4,4,2,2,0,0,1,6,7,9,10,9],
	[0,0,2,3,3,4,1,6,7,8,10,9,9],
	[1,1,6,2,4,0,3,6,8,9,9,10,9],
	[0,0,7,7,3,3,1,4,2,8,10,9,10,9],
	[1,2,6,3,7,4,4,0,8,10,9,9,9]]
const COOLDOWNS=[8.8,17.92,14.56]
const EASY_COOLDOWN=.750
const CHARM_RADIUS=5.75
const CHARM_DURATION=6.
const SKY_DAMAGE=520.
const CLUSTER_DAMAGE=88.
const SPINE_VOLLEY=3
const SKILLS=["信息素魅惑","天坠导弹","集束轰炸"]
var valley
var camera
var fx
var hud
var mode=TITLE
var previous=TITLE
var timer=0.
var report_fps=true
var elapsed=0.
var towers=[]
var bugs=[]
var flights=[]
var spines=[]
var intercepted=0
var display=[]
var selected=0
var heading=0.
var pitch=-.17
var zoom=false
var firing=false
var fire_tap=false
var show_fps=false
var sensitivity=1.
var recoil=0.
var shake=0.
var hit_time=0.
var damage_time=0.
var points=Scoring.new()
var score:
	get:return points.combat+points.finish_bonus
var best=0
var kills=0
var manual_kills=0
var wave=0
var remaining=0
var spawn_t=0.
var intermission=0.
var banner=""
var banner_t=0.
var tip=""
var tip_t=0.
var hp=CORE_HP[1]
var burst_count=0
var burst_timer=0.
var cds=[0.,0.,0.]
var music=preload("res://src/music.gd").new()
var mix=preload("res://src/audio_mix.gd").new()
var audio_menu=preload("res://src/audio_menu.gd").new()
var motor
var channels=[]
var snd={}
var muted=false
var quality=1
var channel=0
var chime_t=0.
var queen
var probe=false
var bot
var map_id=0
var mouse_sway=Vector2.ZERO
var last_source=-1

func _ready():
	randomize()
	get_tree().auto_accept_quit=false
	get_viewport().size_changed.connect(fit_resolution)
	probe="--verify" in OS.get_cmdline_user_args()
	load_settings()
	if not probe and FileAccess.file_exists(PROGRESS_PATH):
		progress.load(PROGRESS_PATH)
	camera=Camera3D.new()
	camera.fov=58
	camera.near=.065
	camera.far=460.
	add_child(camera)
	fx=FX.new()
	add_child(fx)
	set_map(52341 if probe else randi_range(10000,99999))
	for i in 4:
		var tower=Tower.new()
		add_child(tower)
		tower.install(i,self)
		towers.append(tower)
	create_audio()
	hud=Hud.new()
	hud.game=self
	add_child(hud)
	to_menu()
	if probe:
		difficulty=1
		seed(13855)
		bot=load("res://tests/check.gd").new()
		add_child(bot)
		bot.start(self)

func load_settings():
	var prefs=ConfigFile.new()
	if prefs.load("user://settings.cfg")==OK:
		best=prefs.get_value("game","best",0)
		difficulty=clampi(prefs.get_value("game","difficulty",1),0,2)
		muted=prefs.get_value("game","muted",false)
		mix.read(prefs)
		quality=prefs.get_value("game","quality",1)
		sensitivity=prefs.get_value("game","sense",1.)

func save_settings():
	if probe:return
	var c=ConfigFile.new()
	c.set_value("game","best",best)
	c.set_value("game","difficulty",difficulty)
	c.set_value("game","muted",muted)
	mix.write(c)
	c.set_value("game","quality",quality)
	c.set_value("game","sense",sensitivity)
	c.save("user://settings.cfg")

func create_audio():
	add_child(mix)
	for sound in ["ahead","nova","viper","swish","acid","air","boom","charm","ping","pop","warn","wave"]:
		snd[sound]=load("res://sound/"+sound+".wav")
	for i in 24:
		var ch=AudioStreamPlayer.new()
		ch.bus=mix.BUSES[mix.BATTLE]
		add_child(ch)
		channels.append(ch)
	add_child(music)
	for deck in music.decks:deck.bus=mix.BUSES[mix.MUSIC]
	if DisplayServer.get_name()!="headless":
		motor=AudioStreamPlayer.new()
		motor.bus=mix.BUSES[mix.BATTLE]
		motor.stream=rotor_loop()
		add_child(motor)
	AudioServer.set_bus_mute(0,muted)

func rotor_loop():
	# Integer cycles keep the synthesized motor seamless at every playback speed.
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=24000
	clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	clip.loop_end=4800
	var data=PackedByteArray()
	data.resize(clip.loop_end*2)
	for j in clip.loop_end:
		var phase=TAU*j/clip.loop_end
		var body=sin(phase*23.)+.35*sin(phase*46.)+.12*sin(phase*138.)
		data.encode_s16(j*2,roundi(18000.*body*(.85+.15*cos(phase*6.))))
	clip.data=data
	return clip

func motor_sound(t,manual):
	if not motor:return
	if not manual or t.spin<=0.:
		if motor.playing:motor.stop()
		return
	motor.pitch_scale=.55+t.spin*t.rate/2100.
	motor.volume_db=linear_to_db(.085*t.spin)
	if not motor.playing:motor.play()

func sound(id,level=-8.,speed=1.):
	if muted or (probe and DisplayServer.get_name()=="headless"): return
	var ch=channels[channel]
	ch.stream=snd[id]
	ch.volume_db=level
	ch.pitch_scale=speed
	ch.play()
	channel=(channel+1)%channels.size()

func set_map(id):
	if valley: valley.free()
	valley=Valley.new()
	add_child(valley)
	map_id=id
	aphid_schedule=plan_aphids(id)
	valley.build(id)
	apply_quality()

func plan_aphids(id):
	# Plan extra aphids independently of combat RNG so stage previews, retries
	# and saved maps agree on totals. Never spend a regular or boss slot.
	var rng=RandomNumberGenerator.new()
	rng.seed=id
	var schedule=[]
	for count in WAVES:
		var slots=[]
		var next=rng.randi_range(7,10)
		while next<=count:
			slots.append(next)
			next+=rng.randi_range(7,10)
		schedule.append(slots)
	return schedule

func wave_total(index,seed_id=map_id):
	if seed_id!=map_id:
		# A continuation uses the saved terrain even after rolling a new map.
		if preview_map!=seed_id:
			preview_map=seed_id
			preview_schedule=plan_aphids(seed_id)
		return WAVES[index]+preview_schedule[index].size()
	return WAVES[index]+aphid_schedule[index].size()

func fit_resolution():
	var window_height=maxf(1.,get_window().size.y)
	get_viewport().scaling_3d_scale=clampf([690.,945.,1440.][quality]/window_height,.33,[.76,.94,1.][quality])

func apply_quality():
	fit_resolution()
	get_viewport().msaa_3d=[0,1,2][quality]
	valley.world_env.environment.glow_enabled=quality>0
	for n in valley.get_children():
		if n is DirectionalLight3D and n.light_energy>1: n.shadow_enabled=quality>0

func clear_visitors(finish_pairs=false):
	shield.clear()
	for i in range(visitors.size()-1,-1,-1):
		var npc=visitors[i]
		if finish_pairs and npc is Dragonfly and npc.paired:
			if npc.state==Visitor.HUNT:npc.depart()
			continue
		if is_instance_valid(npc):npc.free()
		visitors.remove_at(i)

func advance_visitors(dt):
	# Move the returning hunter last. It launches both partners together, so
	# neither can spend an extra frame in EXIT because of array order.
	var returning=[]
	for i in range(visitors.size()-1,-1,-1):
		var npc=visitors[i]
		if npc.state==Visitor.REGROUP:
			returning.append(npc)
			continue
		if npc.advance(self,dt):
			visitors.remove_at(i)
			npc.queue_free()
	for npc in returning:npc.advance(self,dt)

func clear_battle():
	perk_flare=0.
	clear_visitors()
	for e in bugs+display:
		if is_instance_valid(e):e.free()
	bugs.clear()
	display.clear()
	queen=null
	for f in flights:f.deactivate()
	flights.clear()
	spines.clear()
	intercepted=0
	fx.reset()
	for tower in towers:
		tower.tracking=null
		for light in tower.flashes:
			light.light_energy=0.
			light.visible=false
		tower.visible=false
		tower.mount.visible=true
		tower.hull.position=Vector3.ZERO
		tower.hull.rotation=Vector3.ZERO

func make_pest(k,p,factor=1.):
	var e=Pest.new()
	add_child(e)
	e.setup(k,factor)
	e.position=p
	return e

func to_menu():
	mix.clear_alerts()
	clear_battle()
	mode=TITLE
	set_control(false)
	camera.position=Vector3(0,6.35,-3.5)
	camera.rotation=Vector3(-.122,0,0)
	camera.fov=57
	var actors=[
		[Pest.MOTH,Vector3(3.02,6.56,-13.55),-.44,1.02],
		[1,Vector3(4.31,1.61,-16.52),-.78,1.44],
		[Pest.ANT,Vector3(7.32,1.27,-14.76),-.85,1.55],
		[Pest.LOCUST,Vector3(-1.17,1.73,-14.8),.46,1.61],
		[3,Vector3(.35,7.36,-17.3),-.6,.93],
		[0,Vector3(11.21,8.84,-22.11),-.59,1.04],
		[0,Vector3(-3.67,5.8,-21.12),-.47,1.1],
		[0,Vector3(8.81,5.21,-21.12),-1.,.9]]
	for data in actors:
		var e=make_pest(data[0],data[1])
		e.rotation.y=data[2]
		e.scale*=data[3]
		e.target=e.position
		display.append(e)
	music.menu()
	tip_t=0

func completed():
	return clampi(int(progress.get_value(str(difficulty),"cleared",0)),0,WAVES.size())

func checkpoint():
	return progress.get_value(str(difficulty),"checkpoint",{})

# Store only a cleared wave. Replaying an earlier wave never locks later stages.
func wave_snapshot():
	return {
		"perks":perks.snapshot(),
		"bounty":bounty.snapshot(),
		"wave":wave,"map":map_id,"hp":hp,"score":points.combat,"kills":kills,
		"rewards":points.snapshot(),
		"manual":manual_kills,"elapsed":elapsed,"summoned":summoned,
		"detonated":detonated,"midges":midges_detonated,"intercepted":intercepted,
		"visitors":visitor_meters.duplicate(),"visitor_state":visitor_rng.state,
		"aphids_eaten":aphids_eaten
	}

func save_wave():
	if probe:return
	var section=str(difficulty)
	progress.set_value(section,"cleared",maxi(completed(),wave))
	progress.set_value(section,"checkpoint",wave_snapshot())
	save_failed=progress.save(PROGRESS_PATH)!=OK

func continue_wave():
	var saved=checkpoint()
	if saved.is_empty() or saved.wave<1 or saved.wave>=WAVES.size():
		begin()
		return
	if saved.map!=map_id:set_map(saved.map)
	begin(saved.wave+1,saved)

func begin(first=1,saved={}):
	mix.clear_alerts()
	clear_battle()
	opening_wave=first
	opening_checkpoint=saved.duplicate(true)
	perks.restore(saved.get("perks",{}),first-1,map_id)
	selected=0
	wave=first-1
	elapsed=saved.get("elapsed",0.)
	kills=saved.get("kills",0)
	manual_kills=saved.get("manual",0)
	points=Scoring.new()
	points.restore(saved)
	summoned=saved.get("summoned",0)
	detonated=saved.get("detonated",0)
	midges_detonated=saved.get("midges",0)
	aphids_eaten=saved.get("aphids_eaten",0)
	visitor_meters=saved.get("visitors",[saved.get("dragonfly_meter",0),0,0]).duplicate()
	visitor_rng.seed=map_id*41+first
	if saved.has("visitor_state"):visitor_rng.state=saved.visitor_state
	intercepted=saved.get("intercepted",0)
	max_hp=CORE_HP[difficulty]
	hp=saved.get("hp",max_hp)
	burst_count=0
	burst_timer=0.
	recoil=0
	shake=0
	hit_time=0
	damage_time=0
	tip_t=0
	cds=[0.,0.,0.]
	heading=0
	pitch=-.168
	camera.fov=58.
	for t in towers:
		t.visible=true
		t.mount.visible=t.idx!=selected
		t.shots=0
		t.kills=0
		t.sequence=0
		t.overdrive=false
		t.rate=Tower.RATES[t.idx]
		t.heat=0.
		t.delay=0.
		t.locked=0.
		t.disabled=0.
		t.webbed=0.
		t.slimed=0.
		t.heat_factor=.5 if difficulty==0 else 1.
		t.cool_factor=Tower.EASY_COOLING if difficulty==0 else 1.
		t.auto_rest=0.
		t.kick=0.
		t.spin=0.
		t.free_shot=false
		t.swap_cd=0.
		t.spread=0.
		t.rotation=Vector3(-.16,0,0)
	bounty=Bounty.new()
	bounty.restore(self,saved.get("bounty",{}))
	mode=PLAY
	set_control(true)
	update_camera(.01)
	start_wave()
	if perks.pending()>0 and not probe:open_perks()

func cooldown_for(i):
	return COOLDOWNS[i]*(EASY_COOLDOWN if difficulty==0 else 1.)

func start_wave():
	if wave>=opening_wave:
		opening_checkpoint=wave_snapshot()
		opening_wave=wave+1
	wave+=1
	perks.nitro_used=false
	points.begin_wave()
	remaining=WAVES[wave-1]
	base_spawned=0
	aphids_spawned=0
	special_groups.clear()
	reserved=0
	plan_groups(Pest.MIDGE,2*ceili(wave*.5),.35)
	plan_groups(Pest.ANT,1 if wave<=3 else 2,.87)
	plan_groups(Pest.KILLER_BEE,wave-1,.55)
	plan_groups(Pest.SCORPION,[0,1,1,1,2,2][wave-1],.74)
	plan_groups(Pest.ROACH,[0,4,6,8,10,12][wave-1],.42)
	special_groups.sort_custom(func(a,b):return a.at<b.at)
	spawn_t=.15
	intermission=0.
	banner="第 %02d 波    /    %s"%[wave,WAVE_NAMES[wave-1]]
	banner_t=2.55
	# The queen leads the first group in wave six. Let her cue open the wave.
	if wave<WAVES.size():music.battle(wave)

func finish(win):
	mix.clear_alerts()
	mode=WIN if win else LOST
	set_control(false)
	music.result(win)
	if win:points.finish_bonus=roundi(hp*2.*points.factor())
	best=maxi(score,best)
	save_settings()

func set_control(capture):
	if motor and not capture:motor.stop()
	fire_tap=false
	firing=false
	zoom=false
	mouse_sway=Vector2.ZERO
	if not probe: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE

func pause():
	mode=PAUSE
	set_control(false)
	music.duck(true)

func resume():
	mode=PLAY
	set_control(true)
	music.duck(false)

func open_bounty():
	mode=BOUNTY
	hud.buttons.clear()
	# Avoid treating a last-second tower switch or burst click as a selection.
	bounty_ready_at=timer+.24
	set_control(false)
	music.duck(true)
	mix.alert("elite_reward")

func bounty_action(action):
	if mode!=BOUNTY or (not probe and timer<bounty_ready_at):return
	var choice=-1
	if bounty.buying>0:
		match action:
			"cancel":bounty.buying=0
			"max":bounty.buying=bounty.affordable(self)
			"confirm":choice=Bounty.EXCHANGE
			_:
				if action.begins_with("delta"):
					bounty.buying=clampi(bounty.buying+int(action.substr(5)),1,bounty.affordable(self))
	elif action in ["award0","award1","award2","award3"]:
		choice=int(action.right(1))
		if choice==Bounty.EXCHANGE:
			bounty.buying=bounty.affordable(self)
			choice=-1
	hud.buttons.clear()
	if choice<0:return
	var result=bounty.claim(self,choice)
	if result=="":return
	mix.cue("ui_apply")
	notice(result,2.6)
	if bounty.pending.is_empty():resume()
	else:open_bounty()

func bounty_input(event):
	if event is InputEventKey and event.pressed:
		var k=event.physical_keycode
		if bounty.buying>0:
			match k:
				KEY_LEFT,KEY_DOWN:bounty_action("delta-1")
				KEY_RIGHT,KEY_UP:bounty_action("delta1")
				KEY_END:bounty_action("max")
				KEY_ESCAPE:bounty_action("cancel")
				KEY_ENTER,KEY_KP_ENTER:
					if not event.echo:bounty_action("confirm")
		elif not event.echo and k>=KEY_1 and k<=KEY_4:
			bounty_action("award"+str(k-KEY_1))
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:hud.click_at(event.position)
			MOUSE_BUTTON_WHEEL_UP:bounty_action("delta1")
			MOUSE_BUTTON_WHEEL_DOWN:bounty_action("delta-1")

func announce_perk():
	perk_flare=PERK_FLARE_TIME
	mix.alert("perk_ready")
	notice("战地改装已就绪    /    按 P 五选一",2.4)

func open_perks():
	if mode not in [PLAY,PAUSE]:return
	perk_flare=0.
	mix.cue("ui_open")
	before_perks=mode
	perks.draw()
	if intermission>0. and perks.pending()>0:save_wave()
	mode=PERKS
	hud.buttons.clear()
	set_control(false)
	music.duck(true)

func perk_action(action):
	if mode!=PERKS:return
	hud.buttons.clear()
	if action=="reroll":
		if perks.draw(true):mix.cue("ui_roll")
	elif action=="close":
		mix.cue("ui_back")
	elif action.begins_with("pick"):
		var id=perks.choose(int(action.substr(4)))
		if id=="":return
		if id=="friend":
			for visitor in visitors:visitor.extend_stay()
		mix.cue("ui_apply")
		notice("已装备   /   "+perks.Catalog.CARDS[id].name,1.6)
		if perks.pending()>0:perks.draw()
		else:action="close"
	if intermission>0.:save_wave()
	if action=="close":
		if before_perks==PAUSE:pause()
		else:resume()

func notice(msg,secs=1.55):
	tip=msg
	tip_t=secs

var closing=false
func shutdown(code=0):
	if closing:return
	closing=true
	set_process(false)
	set_control(false)
	music.stop()
	mix.stop()
	for ch in channels:ch.stop()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(.16).timeout
	get_tree().quit(code)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode==PLAY and not probe: pause()

func _input(event):
	if probe or closing:return
	handle_input(event)

func handle_input(event):
	if mode!=PLAY and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		mix.cue("ui_click")
	if mode==AUDIO:
		if not (event is InputEventKey and event.physical_keycode in [KEY_M,KEY_F3,KEY_F11]):
			audio_menu.handle(self,event)
			return
	if mode==BOOK and hud.manual.handle(event):
		if event is InputEventKey:mix.cue("ui_step")
		return
	if mode==BOUNTY:
		var shortcut=event is InputEventKey and event.physical_keycode in [KEY_F1,KEY_F2,KEY_F3,KEY_F11,KEY_M]
		if not shortcut:
			bounty_input(event)
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var k=event.physical_keycode
		if k==KEY_F3:
			show_fps=not show_fps
			return
		if k==KEY_F11:
			var window=get_window()
			window.mode=Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if k==KEY_M:
			option("sound")
			return
		if k in [KEY_F1,KEY_F2]:
			option("book" if k==KEY_F1 else "atlas")
			return
		if mode==PERKS:
			if k in [KEY_ESCAPE,KEY_P]:perk_action("close")
			elif k==KEY_R:perk_action("reroll")
			elif k>=KEY_1 and k<=KEY_5:perk_action("pick"+str(k-KEY_1))
			return
		if k==KEY_P and mode in [PLAY,PAUSE]:
			open_perks()
			return
		if k==KEY_ESCAPE:
			if mode==PLAY:
				pause()
				mix.cue("ui_open")
			elif mode==PAUSE:
				resume()
				mix.cue("ui_back")
			elif mode==BOOK: option("back")
			elif mode==STAGES: mode=TITLE
			elif mode in [WIN,LOST]: to_menu()
			return
		if mode!=PLAY:
			if mode==STAGES:
				if k>=KEY_1 and k<=KEY_6:option("stage"+str(k-KEY_1+1))
				elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:option("continue")
				return
			if mode==TITLE and k>=KEY_1 and k<=KEY_3:option("difficulty"+str(k-KEY_1))
			if mode==TITLE and k==KEY_L:option("stages")
			if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
				if mode==BOOK: option("back")
				elif mode==PAUSE: resume()
				else: option("begin")
			if k==KEY_R and mode==TITLE: option("map")
			return
		if k>=KEY_1 and k<=KEY_4: switch_to(k-KEY_1)
		if k==KEY_TAB: switch_to((selected+1)%4)
		if k==KEY_Q: cast(0)
		if k==KEY_E: cast(1)
		if k==KEY_F: cast(2)
		if k==KEY_C: center_threat()
		if k==KEY_SPACE and intermission>0:start_wave()
		if k==KEY_BRACKETLEFT: adjust_rate(-1)
		if k==KEY_BRACKETRIGHT: adjust_rate(1)
	if event is InputEventMouseMotion and mode==PLAY:
		var speed=(.00082 if zoom else .00187)*sensitivity
		heading=clampf(heading-event.relative.x*speed,-1.5,1.5)
		pitch=clampf(pitch-event.relative.y*speed,-1.16,.97)
		mouse_sway=(mouse_sway+event.relative*.00033).limit_length(.042)
	if event is InputEventMouseButton:
		if mode!=PLAY:
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:hud.click_at(event.position)
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				firing=event.pressed
				if firing:fire_tap=true
			MOUSE_BUTTON_RIGHT: zoom=event.pressed
			MOUSE_BUTTON_MIDDLE: if event.pressed:center_threat()
			MOUSE_BUTTON_WHEEL_UP: if event.pressed:adjust_rate(1)
			MOUSE_BUTTON_WHEEL_DOWN: if event.pressed:adjust_rate(-1)

func option(action):
	if mode==AUDIO and action!="sound":
		audio_menu.choose(self,action)
		return
	if mode==BOUNTY and action not in ["book","atlas","sound"]:
		bounty_action(action)
		return
	if mode==PERKS and action not in ["book","atlas","sound"]:
		perk_action(action)
		return
	if mode==BOOK and action.begins_with("manual_"):
		hud.manual.choose(action.trim_prefix("manual_"))
		return
	match action:
		"audio":
			if mode in [TITLE,PAUSE]:audio_menu.open(self)
		"difficulty0","difficulty1","difficulty2":
			if mode==TITLE:
				difficulty=int(action.right(1))
				mix.cue("ui_step")
				save_settings()
		"begin":
			if mode in [PAUSE,WIN,LOST]:begin(opening_wave,opening_checkpoint)
			else:begin()
		"stages":
			mix.cue("ui_open")
			mode=STAGES
		"continue":
			if mode==STAGES:continue_wave()
		"stage1","stage2","stage3","stage4","stage5","stage6":
			var first=int(action.right(1))
			if mode!=STAGES:return
			if first<=maxi(1,completed()):begin(first)
			elif first==completed()+1:continue_wave()
		"map":
			mix.cue("ui_roll")
			set_map(randi_range(3334,33332)*3+(map_id+1)%3)
		"quit": shutdown()
		"menu": to_menu()
		"resume": resume()
		"perks": open_perks()
		"book","atlas":
			if mode==BOOK and (hud.manual.tab==0)==(action=="book"):
				option("back")
			else:
				if mode!=BOOK:
					if mode==PLAY: pause()
					previous=mode
					mode=BOOK
				mix.cue("ui_open")
				hud.manual.open(0 if action=="book" else 1)
		"back":
			mix.cue("ui_back")
			hud.manual.close()
			mode=previous
		"sound":
			muted=not muted
			AudioServer.set_bus_mute(0,muted)
			if not muted:mix.cue("ui_step")
			save_settings()
		"quality":
			quality=(quality+1)%3
			apply_quality()
			save_settings()
		"sense":
			sensitivity=.6 if sensitivity>1.5 else snappedf(sensitivity+.2,.1)
			save_settings()

func adjust_rate(step):
	var t=towers[selected]
	if t.overdrive and Tower.STEP[selected]>0:
		notice("爽快射击   /   已锁定最高射速",.8)
		return
	if Tower.STEP[selected]>0:
		t.change(step)
		mix.cue("ui_step")
		notice("%d RPM"%t.rate,.68)
	else:notice("当前塔为固定射速",.78)

func switch_to(i):
	if i==selected:return
	var focus=aim()[1]
	towers[selected].mount.visible=true
	towers[selected].hull.position=Vector3.ZERO
	towers[selected].auto_rest=0.
	towers[selected].sequence=0
	selected=i
	if perks.has("swap") and towers[i].swap_cd<=0.:towers[i].free_shot=true
	towers[selected].mount.visible=false
	point_at(focus)
	recoil=0.
	mouse_sway=Vector2.ZERO
	update_camera(.01)
	mix.cue(mix.MOUNTS[i])
	if i==2:notice("按住左键发射   /   圈内优先，移开自动分配",2.2)
	else:notice("接管  %02d    /    %s"%[i+1,Tower.MODEL[i]],1.05)

func point_at(p):
	var d=p-towers[selected].origin
	heading=clampf(atan2(-d.x,-d.z),-1.5,1.5)
	pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),-1.16,.97)

func center_threat():
	var e=closest(towers[selected].origin)
	if e:point_at(e.position)
	else:point_at(Vector3(0,1,-32))

func update_camera(dt):
	var t=towers[selected]
	camera.position=t.origin
	var r=Vector3(pitch+recoil,heading,0.)
	if shake>.0001:
		r+=Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*shake
	camera.rotation=r
	camera.fov=lerpf(camera.fov,35. if zoom else 58.,1.-exp(-dt*16.))
	t.rotation=camera.rotation
	mouse_sway=mouse_sway.lerp(Vector2.ZERO,1.-exp(-dt*9.))
	t.hull.position.x=-mouse_sway.x
	t.hull.position.y=mouse_sway.y-.125-(58.-camera.fov)*.011
	t.hull.position.y+=sin(elapsed*2.2)*.008

func _process(delta):
	var dt=minf(.09,delta)
	timer+=dt
	if report_fps and timer>4.0:
		report_fps=false
		print("Swarmfall | ",get_window().size," | ",Engine.get_frames_per_second()," FPS | focused=",get_window().has_focus())
	if mode==BOOK:
		hud.manual.tick(dt)
	elif mode==TITLE:
		for e in display:
			e.animate(dt,true)
			if e.flying:
				e.position=e.target+Vector3(.144*sin(timer*1.41+e.phase),.138*sin(timer*1.67+e.phase),.093*cos(timer))
				e.rotation.z=.09*sin(timer*1.61+e.phase)
		camera.rotation.y=.018*sin(timer*.28)
	elif mode==PLAY:
		tick(dt)
	elif mode==WIN and not visitors.is_empty():
		fx.tick(dt)
		advance_visitors(dt)
	hud.queue_redraw()

func tick(dt):
	if mode!=PLAY:return
	elapsed+=dt
	points.tick(dt)
	recoil=move_toward(recoil,0.,dt*.12)
	shake=move_toward(shake,0.,dt*.088)
	hit_time-=dt
	burst_timer-=dt
	damage_time-=dt
	perk_flare=maxf(0.,perk_flare-dt)
	chime_t-=dt
	banner_t-=dt
	tip_t-=dt
	for i in 3:
		if cds[i]<=0.:continue
		cds[i]=maxf(0.,cds[i]-dt)
		if cds[i]==0.:mix.alert(mix.READY[i])
	if not probe:
		heading=clampf(heading+(float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))*dt*1.32,-1.5,1.5)
		pitch=clampf(pitch+(float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN)))*dt,-1.16,.97)
	fx.tick(dt)
	update_camera(dt)
	direct_wave(dt)
	if mode!=PLAY:return
	if intermission>0.:
		advance_visitors(dt)
		for t in towers:cycle_tower(t,dt)
		towers[3].drive(dt,false,false,1.8 if perks.has("spin") else 1.)
		motor_sound(towers[3],false)
		fire_tap=false
		return
	bounty.tick(self,dt)
	shield.tick(dt)
	for e in bugs:
		if not e.dead: invasion(e,dt)
	advance_visitors(dt)
	for tower in towers:
		operate(tower,dt)
	move_flights(dt)
	if hp>0 and perks.unlock(wave,points.wave_points):
		announce_perk()
	fire_tap=false
	var queen_defeated=false
	for i in range(bugs.size()-1,-1,-1):
		var e=bugs[i]
		if e.dead:
			if e==queen:
				queen=null
				queen_defeated=true
			bugs.remove_at(i)
			e.queue_free()
	if hp<=0:
		finish(false)
		return
	if queen_defeated and (remaining>0 or not bugs.is_empty()):music.battle(wave)
	if not bounty.pending.is_empty():open_bounty()

func group_interval():
	var density=DENSITY*WAVE_DENSITY[clampi(wave-1,0,WAVE_DENSITY.size()-1)]
	return (randf_range(2.01,2.66)-wave*.025+maxi(0,wave-3)*.084)/density

# Reserve the slots up front so queen summons and regular groups can't use them.
func plan_groups(kind,count,offset):
	for i in count:
		var size=1
		if kind==Pest.MIDGE:size=MIDGE_FLOCK_SIZES.pick_random()
		if kind==Pest.ANT:size=4 if wave<=3 else 6
		var at=roundi(remaining*(.04+.86*(i+offset)/count))
		var slots=1 if kind==Pest.MIDGE else size
		special_groups.append({"at":at,"kind":kind,"size":size,"slots":slots})
		reserved+=slots

func spawn_special():
	for i in special_groups.size():
		var group=special_groups[i]
		if WAVES[wave-1]-remaining<group.at and remaining>reserved:break
		var k=group.kind
		if k in [Pest.KILLER_BEE,Pest.SCORPION] and bugs.any(func(e):return not e.dead and e.kind==k):continue
		var lane=randi_range(2,4)
		if k==Pest.MIDGE:
			var flock=Pest.MidgeGroup.new(group.size)
			var center=valley.nests[lane]*.89
			var side=center.cross(Vector3.UP).normalized()
			for j in group.size:
				var p=center+side*(j-(group.size-1)*.5)*3.9
				var midge=spawn(k,lane,p+center.normalized()*randf_range(-3.,3.),j==0)
				midge.midge_group=flock
		elif k==Pest.ANT:
			# A simultaneous rush across several lanes gives the faster ants
			# a chance to get past concentrated fire without inflating their HP.
			for j in group.size:spawn(k,(lane+j*3)%valley.nests.size())
		else:
			spawn(k,lane)
		remaining-=group.slots
		reserved-=group.slots
		special_groups.remove_at(i)
		return k
	return -1

func remaining_units():
	var n=remaining+aphid_schedule[wave-1].size()-aphids_spawned
	var flocks={}
	for e in bugs:
		if e.dead:continue
		if e.midge_group:
			if flocks.has(e.midge_group):continue
			flocks[e.midge_group]=true
		n+=1
	return n

func direct_wave(dt):
	if intermission>0:
		intermission-=dt
		if intermission<=0:start_wave()
		return
	Swarm.queen_tick(self,dt)
	if remaining>0:
		spawn_t-=dt
		if spawn_t<=0:
			# A roach takes one spot in an ordinary group instead of delaying it.
			var special=spawn_special()
			if special>=0 and (special!=Pest.ROACH or remaining==reserved):
				spawn_t+=group_interval()
				return
			if remaining==reserved:
				spawn_t=.2
				return
			var group_size=randi_range(2,4)+(1 if wave>3 else 0)
			var n=mini(remaining-reserved,group_size-int(special==Pest.ROACH))
			var lane=randi_range(1,5)
			if remaining==WAVES[wave-1]: lane=3
			for j in n:
				var k=DRAWS[wave-1].pick_random()
				if remaining==WAVES[wave-1]:
					if wave==1:k=Pest.MOSQUITO
					if wave==2:k=Pest.CATERPILLAR
					if wave==3:k=Pest.MOTH
					if wave==6:k=Pest.QUEEN
				if remaining==WAVES[wave-1]-1:
					if wave==1:k=Pest.ANT
					if wave==2:k=Pest.LOCUST
				var li=lane if j>0 else clampi(lane+randi_range(-2,2),0,6)
				if remaining==WAVES[wave-1]: li=3
				spawn(k,li)
				remaining-=1
			spawn_t+=group_interval()
	elif hp>0. and bugs.is_empty() and not flights.any(func(f):return f.owner==-2):
		clear_visitors(true)
		for f in flights:f.deactivate()
		flights.clear()
		if wave<WAVES.size():
			var unlocked=perks.unlock(wave,points.wave_points,true)
			intermission=6.
			hp=minf(max_hp,hp+200.)
			bounty.check_repair(self)
			if unlocked:announce_perk()
			else:sound("wave",-12.,1.31)
		save_wave()
		if wave==WAVES.size():finish(true)

func spawn(k,lane,near_queen=null,counted=true):
	var p=valley.nests[lane]
	if near_queen!=null:p=near_queen
	else:p+=(Vector3(randf_range(-1.85,1.85),0,randf_range(.0,1.7))-p.normalized()*3.6)*Valley.EXTENT
	var e=make_pest(k,p,1.+(wave-1)*.052)
	if k==Pest.QUEEN:
		queen=e
		music.boss()
	e.position.y=e.altitude if e.flying else valley.height(p.x,p.z)+e.footing()
	var goal=Vector3(randf_range(-5.7,5.7),0,-randf_range(8.4,10.6))
	if k==Pest.RAT:
		goal=Vector3(0,0,-7.72).rotated(Vector3.UP,roundf(goal.x*.7)*.215)
	if k==Pest.ANT:goal=Vector3(randf_range(-1.,1.),0,-4.8)
	if k==Pest.APHID:
		e.slime_target=Swarm.slime_tower(self,e)
		goal=Vector3(Tower.STATIONS[e.slime_target],0,-12.)
		e.meal_timer=randf_range(.35,.9)
	if k==Pest.SCORPION:goal=Vector3(0,0,-8.14).rotated(Vector3.UP,roundf(goal.x*.58)*.215)
	if k==Pest.KILLER_BEE:
		goal=Vector3(randf_range(-15.,15.),0,randf_range(-34.,-26.))
		e.stinger_timer=3.2
	if k==Pest.MOTH:goal=Vector3(Tower.STATIONS.pick_random(),0,-Pest.MOTH_STANDOFF)
	if k==Pest.LOCUST:e.air_time=randf_range(2.9,4.26)
	if k==Pest.SPITTER: goal=p.lerp(goal,.71)
	if k==Pest.CATERPILLAR:
		goal=p.lerp(goal,.765)
		e.cooldown=2.1
	e.last_position=e.position
	e.flight_center=e.position
	if e.flying:goal.y=randf_range(4.1,7.8)
	if k==Pest.MIDGE:goal=Pest.CORE_EDGE.rotated(Vector3.UP,randf_range(-.78,.78))
	e.target=goal
	e.rotation.y=atan2(goal.x-p.x,goal.z-p.z)
	bugs.append(e)
	fx.impact(e.position,FX.FIRE,1.24)
	if counted:count_visitors(e.position)
	if counted and k!=Pest.APHID:
		base_spawned+=1
		var slots=aphid_schedule[wave-1]
		if aphids_spawned<slots.size() and base_spawned==slots[aphids_spawned]:
			aphids_spawned+=1
			var offset=Vector3.RIGHT.rotated(Vector3.UP,randf()*TAU)*2.
			spawn(Pest.APHID,lane,e.position+offset)
	return e

func count_visitors(where):
	for i in Visitor.NAMES.size():
		if wave<Visitor.FIRST[i]:continue
		visitor_meters[i]+=1
		if visitor_meters[i]<Visitor.INTERVAL[i]:continue
		visitor_meters[i]=0
		var npc=Dragonfly.new() if i==Visitor.DRAGONFLY else SupportBug.new(i)
		add_child(npc)
		var center=where.move_toward(Pest.CORE_EDGE,4.+i*1.4)
		center.y=clampf(where.y+1.55,4.,10.)
		npc.phase=visitor_rng.randf()*TAU
		if i==Visitor.SCARAB:npc.floor_height=valley.height(center.x,center.z)
		npc.setup(center)
		if perks.has("friend"):npc.extend_stay()
		visitors.append(npc)

# Advance just the nearest arrival. The existing wave snapshot saves this credit.
func hasten_visitor():
	var next=-1
	var remaining=0
	for i in Visitor.INTERVAL.size():
		if wave<Visitor.FIRST[i]:continue
		var wait=Visitor.INTERVAL[i]-visitor_meters[i]
		if next<0 or wait<remaining:
			next=i
			remaining=wait
	if next<0:return ""
	var reduced=maxi(1,roundi(remaining*Visitor.NEXT_WAIT_FACTOR))
	visitor_meters[next]+=remaining-reduced
	return "再来 %d 个目标，%s到场"%[reduced,Visitor.NAMES[next]]

func closest(pos,heavy=false):
	var best_rank=3
	var best_d=INF
	var result=null
	for e in bugs:
		if not can_hit(e,false):continue
		var rank=2
		if heavy:
			match e.kind:
				Pest.BEETLE,Pest.MOTH:rank=0
				Pest.CATERPILLAR:rank=1
		var d=pos.distance_squared_to(e.position)
		if rank<best_rank or (rank==best_rank and d<best_d):
			best_rank=rank
			best_d=d
			result=e
	return result

func closest_charmed(pos):
	var best_d=INF
	var result=null
	for e in bugs:
		if e.dead or e.charmed<=0:continue
		var d=pos.distance_squared_to(e.position)
		if d<best_d:
			best_d=d
			result=e
	return result

func invasion(e,dt):
	e.last_position=e.position
	if e.feign_left>0.:
		e.animate(dt)
		if e.feign_left<=dt+.000001:
			e.revive(false)
			fx.circle(e.position,FX.FIRE,1.35,.38)
			sound("swish",-14.,1.32)
		else:e.feign_left-=dt
		return
	if e.stunned>0.:
		e.stunned=maxf(0.,e.stunned-dt)
		e.charmed=maxf(0.,e.charmed-dt)
		e.pulse=maxf(0.,e.pulse-dt)
		e.thorax.material_overlay=null
		return
	e.animate(dt)
	e.cooldown-=dt
	if e.kind==Pest.MIDGE:
		Swarm.midge(self,e,dt)
		return
	if e.kind==Pest.RAT:
		e.gnawing=false
		e.thorax.position.z=0.
		e.thorax.rotation.x=0.
	if e.kind==Pest.MITE:e.web_timer=maxf(0.,e.web_timer-dt)
	if e.kind==Pest.APHID and e.charmed<=0. and Swarm.try_feed(self,e,dt):return
	if e.charmed>0:
		e.charmed=maxf(0.,e.charmed-dt)
		e.charge=0.
		var foe=closest(e.position)
		if foe and foe!=e:Swarm.hex_fight(self,e,foe,dt,false)
		if e.kind==Pest.MOSQUITO:e.resume_weave()
		if not e.flying:e.position.y=valley.height(e.position.x,e.position.z)+e.footing()
		return
	# Midges bypass this diversion. Other pests switch to the nearest charmed foe.
	var tempted=closest_charmed(e.position)
	if tempted:
		if e.kind in [Pest.KILLER_BEE,Pest.SCORPION]:e.charge=0.
		Swarm.hex_fight(self,e,tempted,dt,true)
		return
	if e.kind==Pest.KILLER_BEE:
		Swarm.killer_bee(self,e,dt)
		return
	if e.kind==Pest.LOCUST:
		Swarm.locust(self,e,dt)
		return
	if e.kind==Pest.MOSQUITO:
		var prior=e.mosquito_move
		if e.fly_mosquito(dt):
			base_hit(Pest.DAMAGE[Pest.MOSQUITO])
			fx.impact(Pest.CORE_EDGE,Color("ff376c"),1.7)
		if e.mosquito_move==Pest.MosquitoMove.DASH and prior!=e.mosquito_move:
			sound("swish",-12.,1.5)
		if prior==Pest.MosquitoMove.DASH or prior==Pest.MosquitoMove.ESCAPE:
			fx.beam(e.last_position,e.position,Color("ff326d"),.038,.13,.52)
		return
	if e.kind==Pest.ANT:
		var ant_d=Swarm.ant_roll(self,e,dt)
		e.position.y=valley.height(e.position.x,e.position.z)+e.footing()
		Swarm.ant(self,e,ant_d)
		return
	var v=e.target-e.position
	v.y=0
	var d=v.length()
	if d>.34:
		var dir=v/d
		e.position+=dir*minf(d,e.move_speed*dt)
		e.position+=dir.cross(Vector3.UP)*cos(e.clock*2.45+e.phase)*dt*minf(d,e.move_speed*.25)
		e.rotation.y=lerp_angle(e.rotation.y,atan2(dir.x,dir.z),minf(1,dt*6.))
	if e.flying:
		e.position.y=lerpf(e.target.y,e.altitude,minf(d/24.,1.))+.62*sin(e.clock*2.26+e.phase)
	elif not e.flying:
		e.position.y=valley.height(e.position.x,e.position.z)+e.footing()
	if e.kind==Pest.MOTH:
		Swarm.moth(self,e,d)
		return
	if e.kind==Pest.MITE and e.web_timer<=0.:Swarm.throw_web(self,e)
	if e.kind==Pest.APHID:
		Swarm.aphid(self,e)
		return
	if e.kind==Pest.SCORPION:
		Swarm.scorpion(self,e,d,dt)
		return
	if e.kind==Pest.RAT and d<.65:
		Swarm.gnaw(self,e,dt)
		return
	if e.kind==Pest.CATERPILLAR:
		if d>14.:e.cooldown=maxf(e.cooldown,1.)
		e.charge=clampf(1.-e.cooldown/.85,0.,1.)
		if e.cooldown<=0:
			fire_spine(e)
			e.cooldown=3.68
		return
	if d<.65:
		e.rotation.y=lerp_angle(e.rotation.y,atan2(-e.position.x,-e.position.z),minf(1,dt*6.))
		if e.cooldown<=0:
			if e.kind==Pest.SPITTER or e.kind==Pest.QUEEN:
				send_flight(Arc.ACID,e.position,towers[selected].origin-Vector3(0,1.8,1.2),2.14,Pest.DAMAGE[e.kind],0.,-2)
				sound("acid",-15.)
				e.cooldown=2.54
			else:
				e.thorax.rotation.x=-.5
				base_hit(Pest.DAMAGE[e.kind])
				fx.beam(e.position,Vector3(e.position.x*.53,3.41,-4.8),Color("ff5035"),.086,.19)
				e.cooldown=1.51
	e.thorax.rotation.x=lerpf(e.thorax.rotation.x,0.,minf(dt*6.,1.))


# One volley fans out SPINE_VOLLEY thorns toward different stations on the defense line.
# Each thorn can be shot down on its own; every one that lands deducts core durability.
func fire_spine(e):
	var p=e.position+Vector3.UP*1.34*Pest.BODY_SCALE
	var first=null
	for j in SPINE_VOLLEY:
		var aim=towers[(selected+j)%towers.size()]
		var end=aim.origin-Vector3(0,1.65,1.1)
		var f=send_flight(Arc.SPINE,p,end,clampf(p.distance_to(end)/13.6,1.52,2.72),Pest.DAMAGE[Pest.CATERPILLAR],0.,-2)
		f.make_spine(fx)
		spines.append(f)
		if first==null:first=f
	fx.impact(p,first.color,1.32)
	sound("swish",-12.,1.32)
	return first

func attackables(player):
	return bugs+visitors if player and not visitors.is_empty() else bugs

func aim():
	var pos=camera.position
	var dir=-camera.basis.z
	var target=null
	var depth=119.
	var focus=Vector3.ZERO
	for e in attackables(true):
		if not can_hit(e,true):continue
		var v=e.position-pos
		var along=v.dot(dir)
		if along>0. and along<depth and (v-dir*along).length()<=e.radius+along*.012:
			target=e
			focus=e.position
			depth=along
		for seg in e.segments:
			v=seg.global_position-pos
			along=v.dot(dir)
			if along>0. and along<depth and (v-dir*along).length()<=seg.scale.x*Pest.BODY_SCALE+.012*along:
				target=e
				focus=seg.global_position
				depth=along
	for spike in spines:
		if spike.dead:continue
		var v=spike.position-pos
		var along=v.dot(dir)
		if along>0. and along<depth and (v-dir*along).length()<=spike.radius+.02*along:
			target=spike
			focus=spike.position
			depth=along
	if target:return [target,focus]
	if dir.y<-.01:
		depth=clampf(-pos.y/dir.y,4.,92.)
		for j in 2:
			var pt=pos+dir*depth
			depth=clampf((valley.height(pt.x,pt.z)-pos.y)/dir.y,4.,64.)
	return [null,pos+dir*depth]

func missile_override(target):
	return target is Arc or target is Visitor or (target!=null and (target.charmed>0. or target.feign_left>0.))

# Shared by the HUD and the launcher. Only exact aim can select special targets.
func missile_focus():
	var direct=aim()[0]
	if missile_override(direct):return direct
	var size=get_viewport().get_visible_rect().size
	var center=size*.5
	var radius=size.y*Tower.SEEKER_FOCUS
	var best=INF
	var target=null
	for e in bugs:
		if not can_hit(e,false) or camera.is_position_behind(e.position):continue
		var distance=center.distance_squared_to(camera.unproject_position(e.position))
		if distance>radius*radius:continue
		if distance<best or (distance==best and e==direct):
			best=distance
			target=e
	# A large body or tail can cover the crosshair with its center outside the ring.
	return target if target!=null else direct

# A launch reserves only its direct hit. Once it misses or changes targets,
# the original pest is eligible for another shot without any timer.
func missile_target(origin,prioritize,reach=INF):
	var pending={}
	for f in flights:
		if f.kind!=Arc.SEEKER or f.dead or not is_instance_valid(f.follow):continue
		pending[f.follow]=pending.get(f.follow,0.)+f.power
	var best=INF
	var target=null
	for e in bugs:
		if not can_hit(e,false) or pending.get(e,0.)>=e.hp:continue
		var distance=origin.distance_to(e.position)
		if distance>reach:continue
		var cost=distance
		if prioritize:
			match e.kind:
				Pest.ANT:cost-=14.
				Pest.MIDGE:cost-=5.
				Pest.KILLER_BEE:cost-=7.
				Pest.MOSQUITO:cost-=18. if e.mosquito_move==Pest.MosquitoMove.DASH else 9.
				Pest.LOCUST:cost-=12. if e.jump_phase>0. else 6.
				Pest.MITE:cost-=8.
				Pest.RAT,Pest.HORNET:cost-=4.
		if cost<best:
			best=cost
			target=e
	return target

func operate_missiles(t,dt):
	var active=selected==t.idx
	if t.disabled>0. or t.locked>0. or (active and not (firing or fire_tap)):
		t.tracking=null
		return
	if t.delay>0. or (not active and t.auto_rest>0.):return
	# Holding aim concentrates fire even when earlier missiles already cover the HP.
	var target=missile_focus() if active else null
	var override=missile_override(target)
	if target==null:target=missile_target(t.origin,active)
	t.tracking=target
	if not target:return
	if not active:
		var dir=target.position-t.origin
		t.rotation=Vector3(atan2(dir.y,Vector2(dir.x,dir.z).length()),atan2(-dir.x,-dir.z),0)
	shoot(t,t.discharge(not active),target.position,target,not active,dt,override)

func cycle_tower(t,dt):
	var cooling=1.2 if perks.has("cool") else 1.
	if t.idx!=selected and perks.has("watch"):cooling+=.15
	t.cycle(dt,cooling)

func operate(t,dt):
	cycle_tower(t,dt)
	if t.idx==2:
		operate_missiles(t,dt)
		return
	var auto_fire=t.idx!=selected
	var target
	var p
	if auto_fire and t.disabled<=0.:
		target=closest(t.origin,t.idx==1)
	t.tracking=target
	var trigger=(target!=null and t.auto_rest<=0.) if auto_fire else (firing or fire_tap)
	if t.idx==3:
		t.drive(dt,trigger,zoom and not auto_fire,1.8 if perks.has("spin") else 1.)
		motor_sound(t,not auto_fire)
	if t.disabled>0.:return
	if auto_fire and target:
		p=target.position
		var dir=p-t.origin
		t.rotation=Vector3(atan2(dir.y,Vector2(dir.x,dir.z).length()),atan2(-dir.x,-dir.z),0)
	if not trigger or t.locked>0:return
	while t.delay<=0. and t.locked<=0. and (not auto_fire or t.auto_rest<=0):
		if auto_fire:
			if target.dead:
				target=closest(t.origin,t.idx==1)
				if not target:return
				p=target.position
		else:
			var focus=aim()
			target=focus[0]
			p=focus[1]
		var muzzle=t.discharge(auto_fire)
		shoot(t,muzzle,p,target,auto_fire,dt)
		if not auto_fire and not firing:break
		if not auto_fire and t.locked>0:
			notice("过热  /  正在冷却",1.45)
			sound("warn",-11.)

func shoot(t,muzzle,p,target,auto_fire,dt,override=false):
	var i=t.idx
	if t.locked>0. and perks.has("nitro") and not perks.nitro_used:
		perks.nitro_used=true
		t.heat=0.
		t.locked=0.
		notice("液氮循环   /   %02d 号塔解除过热"%(i+1))
	var col=Color(Arc.COLOR[Arc.BURST]) if i==0 else Color(Tower.HUES[i])
	var factor=perks.damage_factor(not auto_fire)
	var power=Tower.FORCE[i]*(.44 if auto_fire else 1.23)*factor
	var width=[.034,.11,.075,.021][i]*(.65 if auto_fire else 1.)
	if not auto_fire and i!=2:
		shake=maxf(shake,[.0038,.013,.0024,.0012][i])
		recoil=minf(.025,recoil+[.007,.023,.002,.0007][i])
	if i!=3 or t.shots%3==1:
		var pitch_scale=randf_range(.89,1.1)
		if i==3:pitch_scale*=.82+.42*t.spin
		elif i==0:pitch_scale*=.86
		sound(["ahead","nova","swish","viper"][i],[-11.,-5.,-12.,-13.][i]-(12. if auto_fire else 0.),pitch_scale)
	if i==1:
		fx.emit("orb",muzzle-t.hull.global_basis.z*.44,col,Vector3.ONE*.49,.09,.43,.92)
	else:
		fx.emit("orb",muzzle,col,Vector3.ONE*(width*2.1+.048),.053,.51,.9)
	var travel=muzzle.distance_to(p)/Tower.SPEED[i]
	if target is Arc:
		var u=(target.t+travel)/target.duration
		p=target.sample(minf(u,1.))
	elif i==3 and not auto_fire and target and dt>0.:
		# Partially compensate for center snap at launch. No guidance in flight.
		p+=((target.position-target.last_position)*(.6*travel/dt)).limit_length(1.4)
	if i==3 or (t.slimed>0. and i!=2):p=t.spread_point(muzzle,p)
	travel=muzzle.distance_to(p)/Tower.SPEED[i]
	match i:
		0:send_flight(Arc.BURST,muzzle,p,clampf(travel,.09,1.5),power,Tower.BURST_RADIUS*(1.25 if perks.has("burst") else 1.),i,null,not auto_fire)
		1:
			var shell=send_flight(Arc.HEAVY,muzzle,p,clampf(travel,.16,1.78),power,Tower.HEAVY_RADIUS,i,null,not auto_fire)
			if perks.has("pierce"):
				shell.r*=.8
				shell.direct_factor=1.25
		2:
			var missile=send_flight(Arc.SEEKER,muzzle,p,clampf(travel,.18,1.78),power if auto_fire else Tower.SEEKER_DAMAGE*factor,Tower.SEEKER_RADIUS,i,target,override)
			missile.player_launched=not auto_fire
			if perks.has("guide"):
				missile.redirects_left=2
				missile.guidance=1.15
		3:send_flight(Arc.STREAM,muzzle,p,clampf(travel,.05,1.26),power,0.,i,null,not auto_fire)

func send_flight(kind,a,b,duration,power,radius,owner,follow=null,manual=false):
	var f=Arc.new(kind,a,b,duration,power,radius,owner,follow,manual)
	flights.append(f)
	return f

func intercept(spike):
	if spike.dead:return
	spike.deactivate()
	intercepted+=1
	var gained=points.earn(Scoring.INTERCEPT)
	hit_time=.2
	fx.burst(spike.position,FX.ICE,1.6)
	sound("ping",-9.,1.43)
	notice(("毒刺击落" if spike.kind==Arc.GUIDED else "飞刺击落")+"   +%d"%gained,.79)

func can_hit(e,manual):
	if not is_instance_valid(e):return false
	if e is Visitor:return manual and e.state==Visitor.ORBIT
	return not e.dead and (manual or (not e is Arc and e.charmed<=0. and e.feign_left<=0.))

# A HEX bolt fired by a charmed pest only tracks normal pests, and a bolt fired
# back at it only tracks charmed pests.
func hex_target_valid(f):
	var e=f.follow
	if not is_instance_valid(e) or e.dead or e is Arc or e.feign_left>0.:return false
	return e.charmed>0. if f.hostile else e.charmed<=0.

# Test the relative motion over the whole frame so crossing objects can't skip each other.
func crosses(f,old_point,new_point,radius):
	var a=f.previous-old_point
	var b=f.position-new_point
	var path=b-a
	var u=clampf(-a.dot(path)/maxf(.000001,path.length_squared()),0.,1.)
	return (a+path*u).length_squared()<=radius*radius

func first_contact(f):
	var result=null
	var nearest=INF
	for e in attackables(f.manual):
		if not can_hit(e,f.manual or f.kind==Arc.MOLTEN):continue
		var padding=.19 if f.kind==Arc.STREAM else (.95 if f.kind==Arc.BURST else .29)
		var hit=crosses(f,e.last_position,e.position,e.radius+padding)
		if not hit:
			for seg in e.segments:
				var p=seg.global_position
				if crosses(f,p+e.last_position-e.position,p,seg.scale.x*Pest.BODY_SCALE+padding):
					hit=true
					break
		if hit:
			var d=f.previous.distance_squared_to(e.position)
			if d<nearest:
				nearest=d
				result=e
	return result

# A proximity burst becomes a short-lived, expanding shell. The central target
# takes the direct hit only. Each other pest can be struck once per shell.
func start_burst(f,target):
	f.burst_age=0.
	f.burst_hits={}
	if target:
		f.position=Geometry3D.get_closest_point_to_segment(target.position,f.previous,f.position)
		f.burst_hits[target.get_instance_id()]=true
		if target is Pest:f.burst_pests+=1
		shot_damage(target,f,f.power)
	fx.fragment_cloud(f.position,f.r,Arc.BURST_TIME,f.manual)
	expand_burst(f,0.)

func expand_burst(f,dt):
	f.burst_age+=dt
	var u=minf(1.,f.burst_age/Arc.BURST_TIME)
	var radius=f.r*(.1+.9*u*(2.-u))
	for e in attackables(f.manual):
		if not can_hit(e,f.manual) or f.burst_hits.has(e.get_instance_id()):continue
		var d=blast_distance(e,f.position)
		if d>radius:continue
		f.burst_hits[e.get_instance_id()]=true
		var scale_factor=lerpf(.76,.32,d/f.r)
		if e is Pest:
			f.burst_pests+=1
			if e.kind==Pest.MIDGE:scale_factor=maxf(scale_factor,.41)
		shot_damage(e,f,f.power*scale_factor)
	if f.manual:
		clear_spines(f.position,radius,f)
		if f.burst_pests>=2 and (burst_timer<=0. or f.burst_pests>=burst_count):
			burst_count=f.burst_pests
			burst_timer=.36
	f.dead=u>=1.

func guide_missile(f):
	if can_hit(f.follow,f.manual):
		f.b=f.follow.position
		return
	# Restart the curve at the current point so a new lock cannot teleport a missile.
	var next=null if f.redirects_left<=0 or f.manual else missile_target(f.position,false,Tower.SEEKER_REACQUIRE)
	if not next:
		fx.impact(f.position,f.color,.56)
		f.deactivate()
		return
	f.redirects_left-=1
	f.follow=next
	f.a=f.position
	f.b=next.position
	f.t=0.
	f.duration=maxf(.08,f.a.distance_to(f.b)/Tower.SPEED[f.owner])
	f.curve*=.4

func missile_impact(f,target):
	if target:shot_damage(target,f,f.power)
	for e in attackables(f.player_launched):
		if e==target or not can_hit(e,f.player_launched if e is Visitor else f.manual):continue
		var d=blast_distance(e,f.position)
		if d<f.r:shot_damage(e,f,f.power*Tower.SEEKER_SPLASH*(1.-d/f.r))
	fx.burst(f.position,f.color,f.r*.81)

func molten_contact(f):
	var p=f.position
	var core=Vector2(p.x,p.z).length()<=5.78 and p.y<=1.7
	var hit=first_contact(f)
	if not core and not hit and f.t<f.duration and p.y>valley.height(p.x,p.z):return
	f.deactivate()
	fx.impact(p,f.color,1.52)
	fx.emit("ring",p,f.color,Vector3.ONE*.55,.31,1.3,.86)
	if core or (Vector2(p.x,p.z).length()<=5.6+f.r and p.y<=1.7+f.r):base_hit(f.power)
	for e in bugs:
		if not e.dead and (e==hit or blast_distance(e,p)<=f.r):
			hurt(e,f.power,-1,false,true)

func move_flights(dt):
	# Advance incoming thorns alongside the player's effects. Resolve interceptions
	# before the base damage step, regardless of the order of the objects.
	for f in flights:
		if f.kind==Arc.GUIDED:
			var target=towers[selected].origin-Vector3(0,1.63,1.25)
			f.b=f.b.move_toward(target,dt*18.)
		if f.kind in [Arc.SPINE,Arc.GUIDED]:f.advance(dt)
	# A killed ant may create new droplets. Start those on the next tick.
	for i in flights.size():
		var f=flights[i]
		if f.kind in [Arc.SPINE,Arc.GUIDED] or f.dead:continue
		if f.burst_age>=0.:
			expand_burst(f,dt)
			continue
		if f.kind==Arc.SEEKER:
			guide_missile(f)
			if f.dead:continue
		elif f.kind==Arc.HEX:
			if not hex_target_valid(f):f.follow=null
			if is_instance_valid(f.follow):f.b=f.b.move_toward(f.follow.position,dt*22.)
		f.advance(dt)
		if f.t<0:continue
		if f.kind==Arc.MOLTEN:
			molten_contact(f)
			continue
		if f.owner==-2:continue
		if f.manual:
			for spike in spines:
				if not spike.dead and crosses(f,spike.previous,spike.position,spike.radius+.33):
					if f.kind==Arc.BURST and spike.kind==Arc.SPINE:f.spine_hit=true
					intercept(spike)
					f.dead=true
					break
		var target=null
		if not f.dead and f.kind in [Arc.BURST,Arc.STREAM,Arc.HEAVY,Arc.SEEKER]:
			target=first_contact(f)
		var at_ground=f.position.y<=valley.height(f.position.x,f.position.z)
		if f.dead or target or at_ground or f.t>=f.duration:
			f.dead=true
			match f.kind:
				Arc.SEEKER:
					missile_impact(f,target)
				Arc.BURST:
					start_burst(f,target)
				Arc.STREAM:
					fx.impact(f.position,f.color,.71 if target else .42)
					if target or at_ground:fx.flash(f.position+Vector3.UP*.31,FX.FIRE,3.2,2.25)
					if target:shot_damage(target,f,f.power)
				Arc.HEX:
					if hex_target_valid(f) and f.follow.position.distance_to(f.position)<f.follow.radius+1.:
						if f.hostile:hurt(f.follow,f.power,-1,false,true)
						else:charmed_attack(f.follow,f.power)
					fx.impact(f.position,FX.MAGIC,1.24)
				_:
					blast(f,target)
		f.draw_trail(fx)
	for i in range(flights.size()-1,-1,-1):
		var f=flights[i]
		if f.owner==-2 and not f.dead:
			f.draw_trail(fx)
			if f.t>=f.duration:
				if shield.block(self,f):
					pass # The common cleanup below also removes incoming spine markers.
				elif f.kind==Arc.SLIME:
					var tower=towers[f.tower_id]
					if tower.idx!=2:
						tower.slimed=Tower.SLIME_TIME*(.6 if perks.has("coat") else 1.)
						fx.burst(f.position,f.color,1.1)
						sound("acid",-14.,.81)
				elif f.kind==Arc.WEB:
					var tower=towers[f.tower_id]
					tower.webbed=Tower.WEB_TIME*(.6 if perks.has("coat") else 1.)
					fx.impact(f.position,f.color,1.45)
					sound("acid",-14.,1.38)
					if tower.idx==selected:notice("疾行蛛缠绕   /   射速减半  %s 秒"%String.num(tower.webbed,1),1.35)
				elif f.kind==Arc.MIST:
					var tower=towers[f.tower_id]
					tower.disabled=5.
					tower.tracking=null
					fx.mist(f.position,2.22)
					sound("warn",-10.,.78)
					notice("%02d 号塔被迷雾禁用"%int(f.tower_id+1))
				else:
					base_hit(f.power)
					fx.burst(f.position,f.color,1.73)
				f.deactivate()
		if f.dead:
			if f.kind in [Arc.SPINE,Arc.GUIDED]:spines.erase(f)
			flights.remove_at(i)

func clear_spines(p,r,burst=null):
	# Only the dense center can stop a caterpillar spine. Direct contact and
	# all frames of the expanding cloud share one interception per AHEAD shell.
	var nearest=null
	var limit=minf(r,Tower.BURST_SPINE_RADIUS)
	for spike in spines:
		if spike.dead:continue
		var d=spike.position.distance_to(p)
		if burst and spike.kind==Arc.SPINE:
			if not burst.spine_hit and d<=limit:
				nearest=spike
				limit=d
		elif d<=r:intercept(spike)
	if nearest:
		burst.spine_hit=true
		intercept(nearest)

func blast_distance(e,p):
	var d=e.position.distance_to(p)-e.radius
	for seg in e.segments:d=minf(d,p.distance_to(seg.global_position)-seg.scale.x*Pest.BODY_SCALE)
	return maxf(d,0.)

func blast(f,direct):
	var p=f.position
	var r=f.r
	if f.manual:clear_spines(p,r)
	for e in attackables(f.manual):
		if not can_hit(e,f.manual):continue
		var d=blast_distance(e,p)
		if d>r:continue
		if e==direct and e is Pest and f.manual and f.kind==Arc.HEAVY:
			points.cannon_hit(e)
		shot_damage(e,f,f.power*(1.-.58*d/r)*(f.direct_factor if e==direct else 1.))
	fx.burst(p,FX.FIRE,r*.81)
	if r>4 or f.owner<0:
		shake=maxf(shake,minf(r*.0014,.022))
		sound("boom",-6. if r>10 else -13.,randf_range(.78,1.14))

# Settle each flock once, after its last member leaves the field.
func resolve_midge(e,exploded):
	var flock=e.midge_group
	if flock:
		flock.alive-=1
		if exploded:flock.detonated=true
		if flock.alive>0:return false
		exploded=flock.detonated
	if exploded:midges_detonated+=1
	return not exploded

func capture_prey(e):
	# Remove the victim from combat, but keep the mesh for the carry animation.
	bugs.erase(e)
	hurt(e,e.hp,-1,false,false,true)

func charmed_attack(e,power):
	if e.dead or e.charmed>0. or e.feign_left>0.:return
	points.charm_damage(minf(e.hp,power))
	hurt(e,power,-1,false)

func shot_damage(e,f,power):
	if e is Pest and not e.dead and f.player_launched and f.owner>=0 and perks.has("cross"):
		e.cross_hits[f.owner]=elapsed
		for key in e.cross_hits.keys():
			if elapsed-e.cross_hits[key]>3.:e.cross_hits.erase(key)
		if e.cross_hits.size()>=3:
			e.cross_hits.clear()
			power+=60.
			fx.circle(e.position,FX.ICE,e.radius+.4,.35)
			notice("交叉火力   /   追加 60 伤害",.85)
	hurt(e,power,f.owner,f.player_launched,false,false,f)

func hurt(e,power,owner,manual=true,allow_charmed=false,captured=false,shot=null):
	if e is Visitor:
		if manual and power>0.:e.take_hit()
		return
	if e.dead or (e.feign_left>0. and not manual) or (e.charmed>0 and not manual and not allow_charmed):return
	e.hp-=power
	e.recent=1.67
	e.pulse=.066
	if manual: hit_time=.12
	if e.hp<=0:
		if e.kind==Pest.ROACH and not e.revived and e.feign_left<=0.:
			e.feign()
			fx.impact(e.position,FX.FIRE,.76)
			sound("pop",-16.,.67)
			return
		e.dead=true
		if e.kind==Pest.MIDGE and not resolve_midge(e,false):
			if captured:return
			fx.burst(e.position,Color("ff2953"),e.radius*1.42)
			sound("pop",-18.,randf_range(.83,1.4))
			return
		if owner>=0:towers[owner].kills+=1
		last_source=owner
		kills+=1
		points.kill(e,manual,shot)
		if e.kind in [Pest.KILLER_BEE,Pest.SCORPION]:bounty.pending.append(e.kind)
		if manual:
			manual_kills+=1
			hit_time=.235
			if chime_t<=0:
				chime_t=.09
				sound("ping",-16.,1.+minf(.7,points.streak*.048))
		if captured:return
		if e.kind==Pest.ANT:
			Swarm.ant_burst(self,e,true)
			return
		sound("pop",-13. if manual else -20.,randf_range(.83,1.4))
		fx.scatter_shell(e.position,e.radius)
		fx.burst(e.position,FX.LIME if e.kind==Pest.SPITTER else Color("ff5932"),e.radius*1.42)
		for j in 4:
			var p=e.position
			fx.emit("orb",p,FX.FIRE,Vector3.ONE*.054,.48,-.67,.72,Vector3(randf_range(-3,3),randf_range(0,4),randf_range(-3,3)))

func base_hit(amount):
	hp=maxf(0.,hp-amount)
	if damage_time<=.04:sound("warn",-10.,.76)
	shake=maxf(shake,.009)
	damage_time=.43

func charm_duration(kind):
	if kind in Pest.CHARM_IMMUNE:return 0.
	var duration=CHARM_DURATION+(2. if perks.has("scent") else 0.)
	return duration*.5 if kind in [Pest.KILLER_BEE,Pest.SCORPION] else duration

func cast(i):
	if cds[i]>0:
		notice("%s   %.1f s"%[SKILLS[i],cds[i]],.86)
		return
	var focus=aim()
	var p=focus[1]
	if not focus[0]:
		var d=-camera.basis.z
		p=camera.position+d*minf(68.,camera.position.distance_to(p))
		p.y=clampf(p.y,1.2,9.2)
	p.z=minf(p.z,-7.5)
	var ground=Vector3(p.x,valley.height(p.x,p.z)+.39,p.z)
	match i:
		0:
			var n=0
			var elites=0
			var friends=[]
			var hunters=[]
			var arrival=""
			for npc in visitors:
				if npc.state==Visitor.ORBIT and npc.position.distance_to(p)<CHARM_RADIUS:
					npc.befriend(CHARM_DURATION)
					friends.append(Visitor.NAMES[npc.species])
					if npc.species==Visitor.DRAGONFLY:
						hunters.append(npc)
						arrival=hasten_visitor()
			for e in bugs:
				if e.dead:continue
				var duration=charm_duration(e.kind)
				if duration<=0.:continue
				if e.position.distance_to(p)<CHARM_RADIUS:
					e.charmed=duration
					if e.feign_left>0.:e.revive(true)
					e.cooldown=.1
					e.recent=duration
					if e.kind in [Pest.KILLER_BEE,Pest.SCORPION]:elites+=1
					n+=1
			# Claim prey only after this same cast has converted nearby pests.
			for hunter in hunters:hunter.plan_hunt(self)
			if n==0 and friends.is_empty():
				notice("范围内没有可魅惑的害虫或访客",1.25)
				return
			var charm_color=Visitor.FRIEND if not friends.is_empty() else FX.MAGIC
			fx.burst(p,charm_color,2.7)
			fx.circle(ground,charm_color,CHARM_RADIUS,1.52)
			var duration_normal=charm_duration(Pest.HORNET)
			var detail="持续 %d 秒"%duration_normal
			if elites==n:detail="小首领 %d 秒"%(duration_normal*.5)
			elif elites>0:detail="普通 %d 秒  ·  小首领 %d 秒"%[duration_normal,duration_normal*.5]
			var message="魅惑成功  × %d    /    "%n+detail
			if not friends.is_empty():
				message="、".join(friends)+"已结盟"+("   ·   "+message if n>0 else "")
			if arrival!="":message+="   ·   "+arrival
			notice(message)
			sound("charm",-7.)
		1:
			fx.circle(ground,FX.FIRE,14.,1.75)
			send_flight(Arc.SKY,p+Vector3(12,56,-11),p,1.64,SKY_DAMAGE,14.,-1,null,true)
			notice("天坠导弹  /  已锁定区域")
			sound("air",-4.)
		2:
			fx.circle(ground,Color("ffdc51"),15.,2.64)
			for j in 19:
				var offset=Vector3.RIGHT.rotated(Vector3.UP,j*2.39996)*sqrt(float(j))*3.0
				var q=ground+offset
				q.y=valley.height(q.x,q.z)+2.52
				send_flight(Arc.CLUSTER,q+Vector3(-18,25,-7),q,1.18,CLUSTER_DAMAGE,6.88,-1,null,true)
				flights.back().t=-j*.075
			sound("air",-6.,1.23)
			notice("集束轰炸  /  已锁定区域")
	cds[i]=cooldown_for(i)
	mix.pending.erase(mix.READY[i])
