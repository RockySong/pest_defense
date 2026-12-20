extends Node

const BUSES=["Music","Interface","Battle"]
const KEYS=["music","ui","battle"]
const MUSIC=0
const UI=1
const BATTLE=2
const MOUNTS=["mount_ahead","mount_cannon","mount_missile","mount_gatling"]
const READY=["ready_charm","ready_sky","ready_cluster"]
const GAINS={
	"mount_ahead":-8., "mount_cannon":-8., "mount_missile":-8., "mount_gatling":-8.,
	"ready_charm":-7., "ready_sky":-7., "ready_cluster":-7.,
	"perk_ready":-6., "elite_reward":-8.,
	"ui_click":-12., "ui_step":-15., "ui_open":-12., "ui_back":-12.,
	"ui_apply":-10., "ui_roll":-11.
}

var levels=[100,100,100]
var enabled=DisplayServer.get_name()!="headless"
var players={}
var pending=[]
var gap=0.

func read(prefs):
	for i in KEYS.size():
		levels[i]=clampi(int(prefs.get_value("audio",KEYS[i],100)),0,100)

func write(prefs):
	for i in KEYS.size():prefs.set_value("audio",KEYS[i],levels[i])

func _ready():
	for i in BUSES.size():
		if AudioServer.get_bus_index(BUSES[i])<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,BUSES[i])
		set_level(i,levels[i])
	# UI voices stay independent of the rotating pool used for gunfire.
	for id in GAINS:
		var player=AudioStreamPlayer.new()
		player.stream=load("res://sound/"+id+".wav")
		player.bus=BUSES[UI]
		player.volume_db=GAINS[id]
		add_child(player)
		players[id]=player

func set_level(i,value):
	levels[i]=clampi(value,0,100)
	var bus=AudioServer.get_bus_index(BUSES[i])
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(.0001,levels[i]*.01)))
	AudioServer.set_bus_mute(bus,levels[i]==0)

func cue(id):
	if enabled and levels[UI]>0 and not AudioServer.is_bus_mute(0):players[id].play()

# Stagger simultaneous cooldowns so each cue has a distinct onset.
func alert(id):
	if gap>0.:
		if id not in pending:pending.append(id)
	else:
		cue(id)
		gap=.24

func _process(delta):
	gap=maxf(0.,gap-delta)
	if gap==0. and not pending.is_empty():alert(pending.pop_front())

func clear_alerts():
	pending.clear()
	gap=0.

func stop():
	clear_alerts()
	for player in players.values():player.stop()
