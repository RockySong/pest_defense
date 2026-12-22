extends SceneTree
# Exercise both decks with the Godot dummy audio driver, including end-of-file.
var g
var music
var failed=false
const SETS=[
	["ignition","overrun","last_stand","breach","updraft","daybreak","abyss"],
	["flare","slipstream","standard","arcflash","aurora","horizon","eclipse"]
]

func _initialize():call_deferred("run")

func check(ok,label):
	if not ok:
		failed=true
		push_error(label)

func active():
	return music.decks[music.current]

func check_cue(id,loop):
	var stream=active().stream
	check(music.cue==id and stream.resource_path.ends_with("/"+id+".ogg"),id+" track")
	check(stream.loop==loop,id+" loop flag")
	check(active().playing,id+" started")

func check_level(db):
	check(is_equal_approx(active().volume_db,db),"volume "+music.cue)
	check(not music.decks[1-music.current].playing,"no lingering previous track")

func check_battle(id):
	check_cue(id,true)
	var state=music.rng.state
	var length=active().stream.get_length()
	check(length>=85. and length<=110.,"battle duration "+id)
	active().seek(length-.2)
	await create_timer(.51).timeout
	check(active().playing and active().get_playback_position()<2.,"seam "+id)
	check(music.cue==id and music.rng.state==state,"loop keeps the chosen cue")
	check_level(music.BATTLE_DB)

# Replay a known random draw so the test exercises both variants on every run.
func prepare_pick(index):
	var rolls=RandomNumberGenerator.new()
	rolls.seed=727
	for attempt in 64:
		var state=rolls.state
		if rolls.randi_range(0,1)==index:
			music.rng.state=state
			return
	check(false,"could not prepare a draw")

func run_campaign(index):
	for i in 5:
		prepare_pick(index)
		if i==0:g.begin()
		else:g.start_wave()
		await check_battle(SETS[index][i])
	prepare_pick(index)
	g.start_wave()
	g.direct_wave(.2)
	check(is_instance_valid(g.queen),"boss appeared")
	await check_battle(SETS[index][6])
	# Defeating the queen gets a separate draw even within the same wave.
	prepare_pick(1-index)
	g.hurt(g.queen,100000.,0)
	g.tick(.02)
	await check_battle(SETS[1-index][5])

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.probe=true
	g.set_process(false)
	music=g.music
	music.enabled=true
	g.to_menu()
	check_cue("valley",true)
	check(music.BATTLE_FADE==.375,"half-length battle crossfade")
	for index in 2:await run_campaign(index)
	var state=music.rng.state
	g.pause()
	await create_timer(.38).timeout
	check_level(music.DUCK_DB)
	var deck=active()
	g.resume()
	g.open_perks()
	g.perk_action("close")
	await create_timer(.4).timeout
	check_level(music.BATTLE_DB)
	check(active()==deck and active().playing,"resume without restart")
	check(music.rng.state==state,"pause and perks do not reroll")
	for won in [true,false]:
		g.begin(6)
		g.direct_wave(.2)
		var boss=music.cue
		check(boss in ["abyss","eclipse"],"retry picks a queen theme")
		check_cue(boss,true)
		# No transient level track when the last kill ends the game.
		g.remaining=0
		for e in g.bugs:e.dead=true
		if not won:g.hp=0.
		g.tick(.02)
		if won:
			check(music.cue==boss,"skip the level cue after the last kill")
			g.tick(.02)
		check_cue("victory" if won else "defeat",false)
		await create_timer(.4).timeout
		check_level(music.RESULT_DB)
		var length=active().stream.get_length()
		check(length>10. and length<15.,"ending duration")
		active().seek(length-.2)
		await create_timer(.65).timeout
		check(not active().playing,"ending must not loop")
		g.begin(5)
		check(music.cue in ["updraft","aurora"],"retry picks a fifth-wave theme")
		check_cue(music.cue,true)
	g.to_menu()
	await create_timer(.82).timeout
	check_cue("valley",true)
	check_level(music.MENU_DB)
	print("Music test ","FAILED" if failed else "OK")
	g.shutdown(1 if failed else 0)
