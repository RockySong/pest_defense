extends RefCounted

# One choice per slain elite, independent of the six field upgrades.
enum { REPAIR, OVERDRIVE, MULTIPLIER, EXCHANGE }
const TITLES=["火线损管","爽快射击","分是命根","花钱消灾"]
const REPAIR_SPEED=30.
const DURATION=10.
const PRICE=250
const LIMIT=200
const REPAIR_FACTOR=.5
var pending=[]
var last_claim=""
var buying=0
var repair_target=0.
var seconds=0.
var rng=RandomNumberGenerator.new()

func snapshot():
	return {"target":repair_target,"seconds":seconds}

func restore(g,data):
	repair_target=minf(data.get("target",0.),g.max_hp)
	check_repair(g)
	seconds=maxf(0.,data.get("seconds",0.))
	for tower in g.towers:tower.set_overdrive(seconds>0.)

static func percent(z):
	return clampf(6.+z*(3. if z>0. else 1.),4.,100.)*REPAIR_FACTOR

func capacity(g):
	return g.max_hp-maxf(g.hp,repair_target)

func check_repair(g):
	if g.hp>=repair_target:repair_target=0.

func affordable(g):
	return mini(LIMIT,mini(floori(g.points.combat/float(PRICE)),floori(g.max_hp-g.hp)))

func tick(g,dt):
	if repair_target>g.hp and g.hp>0.:
		g.hp=minf(repair_target,g.hp+REPAIR_SPEED*dt)
		check_repair(g)
	if seconds>0.:
		seconds=maxf(0.,seconds-dt)
		if seconds<=0.:
			for tower in g.towers:tower.set_overdrive(false)

func claim(g,choice):
	if pending.is_empty():return ""
	var result=""
	match choice:
		REPAIR:
			if capacity(g)<=0.:return ""
			var roll=percent(rng.randfn(0.,1.))
			var gain=minf(capacity(g),roundf(g.max_hp*roll*.01))
			repair_target=maxf(g.hp,repair_target)+gain
			result="火线损管   /   抽中 %.2f%%   ·   修复至 %d"%[roll,ceili(repair_target)]
		OVERDRIVE:
			seconds+=DURATION
			for tower in g.towers:tower.set_overdrive(true)
			result="爽快射击   /   全塔免热 +%d 秒"%DURATION
		MULTIPLIER:
			g.points.stacks+=1
			result="分是命根   /   后续得分 ×%.3f"%g.points.factor()
		EXCHANGE:
			if buying<1 or buying>affordable(g):return ""
			var cost=buying*PRICE
			g.points.combat-=cost
			g.hp+=buying
			check_repair(g)
			result="花钱消灾   /   耐久 +%d   ·   消耗 %d 分"%[buying,cost]
		_:return ""
	pending.pop_front()
	last_claim=result if not pending.is_empty() else ""
	buying=0
	return result
