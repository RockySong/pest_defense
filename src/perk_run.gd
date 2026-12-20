extends RefCounted

const Catalog=preload("res://src/perk_catalog.gd")
const BASE=6500
const GROWTH=1.1892
const LIMIT=6
var owned=[]
var offers=[]
var unlocked=0
var rerolls=2
var rng=RandomNumberGenerator.new()
var nitro_used=false

static func threshold(wave):
	return roundi(BASE*pow(GROWTH,maxi(0,wave-1)))

func has(id):
	return id in owned

func pending():
	return unlocked-owned.size()

func unlock(wave,score,cleared=false):
	if wave<=unlocked or wave>LIMIT or (not cleared and score<threshold(wave)):return false
	unlocked=wave
	return true

func snapshot():
	return {"version":1,"owned":owned.duplicate(),"offers":offers.duplicate(),
		"unlocked":unlocked,"rerolls":rerolls,"state":rng.state}

func restore(data,completed,map_id):
	rng.seed=map_id*971+81
	if data.has("state"):rng.state=data.state
	unlocked=clampi(data.get("unlocked",completed),completed,LIMIT)
	rerolls=clampi(data.get("rerolls",2),0,2)
	owned.clear()
	offers.clear()
	nitro_used=false
	for id in data.get("owned",[]):
		if owned.size()>=unlocked:break
		if Catalog.eligible(id,owned):owned.append(id)
		else:push_warning("Unavailable perk, returning choice: "+str(id))
	if pending()>0:
		for id in data.get("offers",[]):
			if offers.size()<5 and Catalog.eligible(id,owned) and not id in offers:offers.append(id)

func draw(redraw=false):
	if pending()<=0 or (not redraw and not offers.is_empty()):return false
	if redraw and (rerolls<=0 or offers.is_empty()):return false
	var fresh=[]
	var repeat=[]
	for id in Catalog.CARDS:
		if not Catalog.eligible(id,owned):continue
		if id in offers:repeat.append(id)
		else:fresh.append(id)
	if fresh.is_empty():return false
	var pool=fresh.duplicate()
	pool.append_array(repeat)
	var general=fresh.filter(func(id):return id in Catalog.GENERAL)
	if general.is_empty():general=repeat.filter(func(id):return id in Catalog.GENERAL)
	var choices=[]
	if not general.is_empty():
		var first=general[rng.randi_range(0,general.size()-1)]
		choices.append(first)
		pool.erase(first)
		fresh.erase(first)
	while choices.size()<5 and not pool.is_empty():
		var list=fresh if not fresh.is_empty() else pool
		var pick=list[rng.randi_range(0,list.size()-1)]
		choices.insert(rng.randi_range(0,choices.size()),pick)
		fresh.erase(pick)
		pool.erase(pick)
	if redraw:rerolls-=1
	offers=choices
	return true

func choose(slot):
	if pending()<=0 or slot<0 or slot>=offers.size():return ""
	var id=offers[slot]
	if not Catalog.eligible(id,owned):return ""
	owned.append(id)
	offers.clear()
	return id

func damage_factor(manual):
	if has("solo"):return 1.25 if manual else .8
	if has("auto"):return .85 if manual else 1.15
	return 1.
