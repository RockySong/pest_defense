extends RefCounted
# One score ledger per run. Only actual combat awards advance the wave score.
const Pest=preload("res://src/pest.gd")
const Arc=preload("res://src/flight.gd")
enum { STREAK, MULTI, CHARM, FLAK, RANGE }
const LABELS=["连杀","一击多杀","魅惑伤害","重炮猎空","远射"]
const KEYS=["streak","multi","charm","flak","range"]
const WINDOW=2.5
const MIN_RANGE=30.
const INTERCEPT=25
const STACK_FACTOR=1.05
const FEED_TIME=1.9
var combat=0
var stacks=0
var fraction=0.
var wave_points=0
var finish_bonus=0
var bonuses=[0,0,0,0,0]
var best_streak=0
var best_multi=0
var streak=0
var last_tower=-1
var streak_award=0
var relay=false
var time_left=0.
var charm_remainder=0.
var feed=[]

func restore(saved):
	combat=saved.get("score",0)
	var stats=saved.get("rewards",{})
	stacks=stats.get("stacks",0)
	fraction=stats.get("fraction",0.)
	for i in KEYS.size():bonuses[i]=stats.get(KEYS[i],0)
	best_streak=stats.get("best_streak",0)
	best_multi=stats.get("best_multi",0)

func snapshot():
	var data={"best_streak":best_streak,"best_multi":best_multi,"stacks":stacks,"fraction":fraction}
	for i in KEYS.size():data[KEYS[i]]=bonuses[i]
	return data

func begin_wave():
	wave_points=0
	streak=0
	streak_award=0
	last_tower=-1
	relay=false
	time_left=0.
	charm_remainder=0.
	feed.clear()

func tick(dt):
	time_left=maxf(0.,time_left-dt)
	if time_left<=0.:streak=0
	for i in range(feed.size()-1,-1,-1):
		feed[i].ttl-=dt
		if feed[i].ttl<=0.:feed.remove_at(i)

func factor():
	return pow(STACK_FACTOR,stacks)

# Carry fractions across awards so small charm ticks get the same multiplier.
func earn(points):
	var exact=points*factor()+fraction
	var gained=roundi(exact)
	fraction=exact-gained
	combat+=gained
	wave_points+=gained
	return gained

func reward(kind,points,shot_id=0,count=0,distance=0):
	if points<=0:return 0
	points=earn(points)
	bonuses[kind]+=points
	# Keep one multi-kill line per projectile. Show the farthest range on a splash.
	if kind==STREAK:return points
	for i in feed.size():
		var prior=feed[i]
		if prior.kind==kind and prior.id==shot_id:
			points+=prior.points
			distance=maxi(distance,prior.distance)
			feed.remove_at(i)
			break
	feed.push_front({"kind":kind,"points":points,"count":count,"distance":distance,"id":shot_id,"ttl":FEED_TIME})
	if feed.size()>3:feed.pop_back()

func charm_damage(actual):
	charm_remainder+=actual
	var points=floori(charm_remainder*.5)
	charm_remainder-=points*2.
	reward(CHARM,points)

func cannon_hit(e):
	if e.kind in [Pest.HORNET,Pest.MOSQUITO,Pest.MIDGE,Pest.KILLER_BEE] or (e.kind==Pest.LOCUST and e.airborne):
		reward(FLAK,80)

func kill(e,manual,shot):
	earn(Pest.SCORE[e.kind])
	if not manual:return
	var tower=shot.owner if shot else -1
	relay=streak>0 and tower>=0 and last_tower>=0 and tower!=last_tower
	last_tower=tower
	streak+=1
	time_left=WINDOW
	best_streak=maxi(best_streak,streak)
	streak_award=reward(STREAK,mini(60,(streak-1)*10)+(40 if relay else 0))
	if not shot:return
	shot.scored_kills+=1
	var n=shot.scored_kills
	best_multi=maxi(best_multi,n)
	if n>=2:
		reward(MULTI,mini(n-1,4)*100,shot.get_instance_id(),n)
	if shot.kind in [Arc.BURST,Arc.HEAVY,Arc.STREAM]:
		var distance=shot.a.distance_to(e.position)
		if distance>=MIN_RANGE:
			reward(RANGE,10+floori((distance-MIN_RANGE)*2.),shot.get_instance_id(),0,floori(distance))
