extends Node
# Headless balance run: -- --verify [--easy|--hard] [--map=SEED] [--cruise|--support] [--bounty=repair|fire|score|buy]
# 记录得分采样、改装、来访结盟和通关状态，供调数值参考。
# 旧的机制/数值断言测试保留在 git 历史提交 883d630 中。
var game
var allies=[0,0,0]
const POLICIES=["repair","fire","score","buy"]
var choices=[0,0,0,0]
var bought=0
var largest_purchase=0
var repair_granted=0.

func start(g):
	game=g
	call_deferred("run")

func run():
	var g=game
	if "--easy" in OS.get_cmdline_user_args():g.difficulty=0
	elif "--hard" in OS.get_cmdline_user_args():g.difficulty=2
	var custom_seed=13855
	var policy=-1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			custom_seed=arg.trim_prefix("--map=").to_int()
			g.set_map(custom_seed)
		if arg.begins_with("--bounty="):
			policy=POLICIES.find(arg.trim_prefix("--bounty="))
			if policy<0:
				push_error("Unknown bounty policy")
				g.shutdown(1)
				return
	g.set_process(false)
	seed(custom_seed)
	g.begin()
	g.bounty.rng.seed=custom_seed
	var support="--support" in OS.get_cmdline_user_args()
	var cruise=support or "--cruise" in OS.get_cmdline_user_args()
	var upgrades=not "--no-perks" in OS.get_cmdline_user_args()
	if policy<0:policy=g.Bounty.OVERDRIVE if cruise else g.Bounty.MULTIPLIER
	var lowest=g.hp
	if cruise:
		g.switch_to(2)
		g.firing=true
	print("map=",g.map_id,"  seed=",custom_seed,"  cruise=",cruise,"  support=",support)
	var step=.05
	var last_wave=0
	var sample=30
	for i in 32000:
		while g.mode==g.BOUNTY:
			claim_bounty(g,policy)
			if cruise:g.firing=true
		if g.mode!=g.PLAY:break
		if upgrades and g.perks.pending():
			g.perks.draw()
			var priority=["cool","watch","guide","auto","nitro","scent","coat","burst","spin","friend","pierce","swap","cross"] if cruise else ["cool","solo","watch","burst","nitro","cross","swap","scent","pierce","guide","spin","coat","friend"]
			for id in priority:
				if id in g.perks.offers:
					g.open_perks()
					g.perk_action("pick"+str(g.perks.offers.find(id)))
					if cruise:g.firing=true
					print("card ",g.wave," at ",snappedf(g.elapsed,.1),"s ",id)
					break
		if not cruise or support:recruit(g)
		if not cruise:autoplay(g)
		elif support and i%60==0:
			# Stay on tower 3 and check for a skill opportunity every three seconds.
			var target=g.closest(g.camera.position)
			if target and (g.bugs.size()>7 or target.kind==g.Pest.QUEEN):
				g.point_at(target.position)
				g.update_camera(0.)
				use_skill(g,target)
		g.tick(step)
		lowest=minf(lowest,g.hp)
		if g.wave!=last_wave:
			last_wave=g.wave
			sample=30
			print("wave ",g.wave,"  core ",snappedf(g.hp,1.),"  kills ",g.kills,"  seconds ",snappedf(g.elapsed,.01),"  combat ",g.points.combat)
		if sample<=40 and i%5==0 and g.remaining_units()<=g.wave_total(g.wave-1)*(100-sample)/100.:
			print("wave ",g.wave,"  ",sample,"% cleared, wave score ",g.points.wave_points)
			sample+=5
		if i%200==0:await get_tree().process_frame
	var result="WIN" if g.mode==g.WIN else ("LOST" if g.mode==g.LOST else "TIMEOUT")
	print("----- balance run [",g.LEVELS[g.difficulty],"] ",result," -----")
	print("cards=",g.perks.owned," allies=",allies)
	print("combat=",g.points.combat,"  final=",g.score,"  rewards=",g.points.snapshot())
	print("wave=",g.wave,"/6  core=",snappedf(g.hp,1.),"/",g.max_hp,"  kills=",g.kills,"  detonated=",g.detonated,"  midges=",g.midges_detonated,"  eaten=",g.aphids_eaten,"  summoned=",g.summoned,"  seconds=",snappedf(g.elapsed,.1))
	print("BALANCE ",JSON.stringify({"policy":POLICIES[policy],"map":g.map_id,"level":g.difficulty,"result":result,"wave":g.wave,"hp":g.hp,"min_hp":lowest,"score":g.score,"claims":choices,"purchased":bought,"max_purchase":largest_purchase,"repair_granted":repair_granted,"elapsed":snappedf(g.elapsed,.1)}))
	g.shutdown(0)

func claim_bounty(g,policy):
	# Fall back to points if the core is full or funds are insufficient.
	var choice=policy
	if choice==g.Bounty.REPAIR and g.bounty.capacity(g)<=0.:choice=g.Bounty.MULTIPLIER
	if choice==g.Bounty.EXCHANGE and g.bounty.affordable(g)==0:choice=g.Bounty.MULTIPLIER
	var target=maxf(g.hp,g.bounty.repair_target)
	g.bounty_action("award"+str(choice))
	if choice==g.Bounty.EXCHANGE:
		bought+=g.bounty.buying
		largest_purchase=maxi(largest_purchase,g.bounty.buying)
		g.bounty_action("confirm")
	elif choice==g.Bounty.REPAIR:
		repair_granted+=g.bounty.repair_target-target
	choices[choice]+=1

func recruit(g):
	if g.cds[0]>0. or g.intermission>0.:return
	for npc in g.visitors:
		if npc.state!=g.Visitor.ORBIT:continue
		g.point_at(npc.position)
		g.update_camera(0.)
		g.cast(0)
		if npc.state==g.Visitor.HUNT:allies[npc.species]+=1
		return

# Simple tower-switching and skill rotation used only to keep the auto-player alive.
func autoplay(g):
	var player=g.towers[g.selected]
	if player.locked>0 or player.disabled>0 or (player.idx==1 and player.delay>.6):
		for j in range(1,4):
			var spare=g.towers[(g.selected+j)%4]
			if spare.locked<=0 and spare.disabled<=0 and spare.heat<.84:
				g.switch_to(spare.idx)
				break
	var target=g.closest(g.camera.position)
	g.firing=target!=null
	if target:
		g.point_at(target.position)
		g.update_camera(0.)
		if g.bugs.size()>7 or target.kind==g.Pest.QUEEN:
			use_skill(g,target)

func use_skill(g,target):
	if g.cds[1]<=0.:g.cast(1)
	elif g.cds[2]<=0.:g.cast(2)
	elif g.cds[0]<=0. and target.kind!=g.Pest.QUEEN:g.cast(0)
