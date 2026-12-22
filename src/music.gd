extends Node

# Two decks let the next cue start immediately while the previous one fades.
const BATTLE=[
	["ignition","flare"],
	["overrun","slipstream"],
	["last_stand","standard"],
	["breach","arcflash"],
	["updraft","aurora"],
	["daybreak","horizon"]
]
const QUEEN=["abyss","eclipse"]
var rng=RandomNumberGenerator.new()
const BATTLE_FADE=.375
const MENU_DB=-12.
const BATTLE_DB=-15.
const RESULT_DB=-10.
const DUCK_DB=-24.
var decks=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var current=0
var cue=""
var enabled=DisplayServer.get_name()!="headless"
var fade:Tween

func _ready():
	rng.randomize()
	for deck in decks:add_child(deck)

func _cancel_fade():
	if fade and fade.is_valid():fade.kill()

func _level(gain,deck):
	deck.volume_db=linear_to_db(maxf(.0001,gain))

func _transition(db,duration):
	_cancel_fade()
	if not enabled:return
	var incoming=decks[current]
	var outgoing=decks[1-current]
	fade=create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	fade.tween_method(_level.bind(incoming),db_to_linear(incoming.volume_db),db_to_linear(db),duration).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		fade.tween_method(_level.bind(outgoing),db_to_linear(outgoing.volume_db),0.,duration).set_ease(Tween.EASE_IN)
		fade.chain().tween_callback(outgoing.stop)

func _play(name_id,loop,db,duration):
	_cancel_fade()
	current=1-current
	var player=decks[current]
	player.stop()
	cue=name_id
	player.stream=load("res://sound/"+name_id+".ogg")
	player.stream.loop=loop
	player.volume_db=-80.
	if enabled:player.play()
	_transition(db,duration)

func menu():
	_play("valley",true,MENU_DB,.65)

func _battle_pair(pair):
	# Draw only on entry. Looping, pauses and volume changes keep this deck.
	_play(pair[rng.randi_range(0,1)],true,BATTLE_DB,BATTLE_FADE)

func battle(wave):
	_battle_pair(BATTLE[wave-1])

func boss():
	_battle_pair(QUEEN)

func result(won):
	_play("victory" if won else "defeat",false,RESULT_DB,.26)

func duck(quiet):
	_transition(DUCK_DB if quiet else BATTLE_DB,.24)

func stop():
	_cancel_fade()
	for deck in decks:deck.stop()
