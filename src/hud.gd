extends Control

const Tower=preload("res://src/tower.gd")
const Pest=preload("res://src/pest.gd")
const Scoring=preload("res://src/scoring.gd")
const PerkMenu=preload("res://src/perk_menu.gd")
const BountyMenu=preload("res://src/bounty_menu.gd")
const REWARD_COLORS=[Color("ffc14f"),Color("ff9048"),Color("dc8aff"),Color("85ceff"),Color("59f2dc")]
const INK=Color("091620")
const PALE=Color("f6f7ee")
const DIM=Color("a2bcc4")
const GOLD=Color("ffc14f")
const MINT=Color("59f2dc")
const SLIME=Color("c5fa65")
const RED=Color("ff6550")
const VIOLET=Color("dc8aff")
const GLASS=Color(.023,.061,.089,.86)
var game
var normal
var heavy
var digits
var emblem
var buttons=[]
var shade
var vertical
var lower
var perk_glow=ColorRect.new()
var ratio=1.
var offset=Vector2.ZERO
var pointer=Vector2.ZERO
var bounds=Vector2(1600,900)
var manual=preload("res://src/manual.gd").new()

func _ready():
	add_child(manual)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	normal=SystemFont.new()
	normal.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei","sans-serif"])
	heavy=SystemFont.new()
	heavy.font_names=normal.font_names
	heavy.font_weight=900
	digits=SystemFont.new()
	digits.font_names=PackedStringArray(["Bahnschrift","DIN Alternate","Arial","sans-serif"])
	digits.font_weight=700
	emblem=load("res://art/mark.svg")
	shade=fade(false)
	vertical=fade(true)
	lower=fade(true)
	lower.fill_from=Vector2(0,1)
	lower.fill_to=Vector2.ZERO
	add_child(perk_glow)
	perk_glow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	perk_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	perk_glow.visible=false
	perk_glow.material=ShaderMaterial.new()
	perk_glow.material.shader=preload("res://src/perk_glow.gdshader")

func fade(vert):
	var tex=GradientTexture2D.new()
	tex.width=8 if vert else 256
	tex.height=256 if vert else 8
	tex.fill_to=Vector2(0,1) if vert else Vector2(1,0)
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0.,.43,1.])
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.51),Color(1,1,1,0)])
	tex.gradient=grad
	return tex

func local(pt):
	return (pt-offset)/ratio

func click_at(pt):
	for a in buttons:
		if a[0].has_point(local(pt)):
			game.option(a[1])
			return

func txt(s,x,y,fs=20,col=PALE,font=null,align=0,shadow=false):
	if font==null: font=normal
	var at=Vector2(x,y)
	if align!=0: at.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*align*.5
	at=at.round()
	if shadow:draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,Color(.01,.03,.05,.71))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func bar(x,y,w,h,f,col):
	box(x,y,w,h,Color(.51,.68,.74,.24))
	if f>0:box(x,y,w*clampf(f,0.,1.),h,col)

func slab(x,y,w,h,col,cut=12.):
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h-cut),Vector2(x+w-cut,y+h),Vector2(x,y+h)]),col)

func line(a,b,c,w=2.):
	draw_line(a,b,c,w,true)

func hotkey(x,y,s,col=PALE):
	draw_rect(Rect2(x,y,30,26),Color(col,.48),false,1.5)
	txt(s,x+15,y+20,17,col,digits,1)

func button(x,y,w,h,label,action,key="",main=false):
	var r=Rect2(x,y,w,h)
	var hover=r.has_point(pointer)
	buttons.append([r,action])
	var fg=INK if main or hover else PALE
	slab(x,y,w,h,Color("ffdb80") if hover else (GOLD if main else GLASS))
	if not main and not hover: box(x,y,3,h,Color(DIM,.53))
	txt(label,x+24,y+h*.5+8,23,fg,heavy)
	if key!="":
		txt(key,x+w-26,y+h*.5+6,16,Color(fg,.78),digits,2)
	elif main or hover:
		line(Vector2(x+w-38,y+h*.5-6),Vector2(x+w-31,y+h*.5),fg,2.5)
		line(Vector2(x+w-38,y+h*.5+6),Vector2(x+w-31,y+h*.5),fg,2.5)

func _draw():
	buttons.clear()
	perk_glow.visible=game.mode==game.PLAY and game.perk_flare>0.
	if perk_glow.visible:
		perk_glow.material.set_shader_parameter("phase",1.-game.perk_flare/game.PERK_FLARE_TIME)
	bounds=get_viewport_rect().size
	ratio=minf(bounds.x/1600.,bounds.y/900.)
	offset=(bounds-Vector2(1600,900)*ratio)*.5
	pointer=local(get_viewport().get_mouse_position())
	draw_set_transform(offset,0.,Vector2.ONE*ratio)
	match game.mode:
		game.TITLE: title()
		game.STAGES: stages()
		game.PLAY: battle()
		game.PAUSE: panel()
		game.BOOK: manual.render(self)
		game.PERKS: PerkMenu.render(self)
		game.BOUNTY: BountyMenu.render(self)
		game.AUDIO: game.audio_menu.render(self)
		game.WIN,game.LOST: result()
	if game.show_fps:txt("%d FPS"%roundi(Engine.get_frames_per_second()),36,22,16,MINT,digits,0,true)

func overlay(c):
	draw_rect(Rect2(-offset/ratio,bounds/ratio),c)

func title():
	var side=offset/ratio
	draw_texture_rect(shade,Rect2(-side.x,-side.y,1050+side.x,900+side.y*2),false,Color(.006,.04,.074,.99))
	draw_texture_rect(lower,Rect2(-side.x,623,1600+side.x*2,277+side.y),false,Color(.002,.026,.045,.95))
	draw_texture_rect(emblem,Rect2(91,101,56,56),false)
	txt("第  07  隔离区",164,126,20,PALE,heavy)
	txt("QUARANTINE    /    07",164,149,15,GOLD,digits)
	txt("害虫防御",84,291,120,PALE,heavy)
	box(96,340,51,5,GOLD)
	txt("S  W  A  R  M  F  A  L  L",167,353,29,GOLD,digits)
	for i in 3:
		var x=96+i*124
		var r=Rect2(x,388,117,44)
		var on=game.difficulty==i
		var c=[MINT,GOLD,RED][i]
		buttons.append([r,"difficulty"+str(i)])
		slab(x,388,117,44,c if on else (Color("314755") if r.has_point(pointer) else GLASS),7.)
		txt(str(i+1),x+20,416,16,INK if on else DIM,digits,1)
		txt(game.LEVELS[i],x+66,417,19,INK if on else PALE,heavy,1)
	var perk=["热量与过热时长减半","标准散热与技能冷却","低耐久核心"][game.difficulty]
	txt("%s    /    核心耐久 %d"%[perk,game.CORE_HP[game.difficulty]],96,462,17,PALE,normal,0,true)
	button(96,481,365,62,"从头开始" if game.completed()>0 else "开始防御","begin","ENTER   ›",true)
	button(96,554,365,55,"关卡选择    %d / 6"%game.completed(),"stages","L")
	button(96,620,186,55,"作战手册","book","F1")
	button(292,620,169,55,"3D 图鉴","atlas","F2")
	button(96,686,365,55,"更换地形","map","R")
	button(96,752,365,55,"退出游戏","quit")
	txt("%s    /    地图种子  %05d"%[game.valley.REGIONS[game.map_id%3],game.map_id],97,838,18,DIM)
	if game.best>0:txt("最高分    %06d"%game.best,97,868,16,GOLD)
	settings(839)
	
func stages():
	overlay(Color(.014,.04,.065,.92))
	var cleared=game.completed()
	var saved=game.checkpoint()
	var resume=not saved.is_empty() and saved.wave<game.WAVES.size()
	txt("关卡选择",173,155,54,PALE,heavy)
	txt("%s难度     /     已完成   %02d  ·  06"%[game.LEVELS[game.difficulty],cleared],1423,150,23,GOLD,heavy,2)
	box(176,185,1248,2,Color(DIM,.34))
	txt("点击已完成的关卡或按对应数字键，使用当前地形和满耐久核心重新挑战。",177,235,21,PALE)
	for i in game.WAVES.size():
		var x=176+i%3*422
		var y=270+floori(i/3.)*147
		var done=i<cleared
		var next=resume and i==saved.wave and not done
		var open=done or i==0 or next
		var rect=Rect2(x,y,404,129)
		var hover=open and rect.has_point(pointer)
		if open:buttons.append([rect,"continue" if next else "stage"+str(i+1)])
		var col=MINT if done else (GOLD if open else DIM)
		slab(x,y,404,129,Color("275567") if hover else Color("153345" if open else "11212e"))
		box(x,y,4,129,col)
		txt("%02d"%(i+1),x+26,y+74,43,col,digits)
		txt(game.WAVE_NAMES[i],x+113,y+57,28,PALE if open else DIM,heavy)
		var total=game.wave_total(i,saved.map if next else game.map_id)
		txt("%d 个目标"%total,x+114,y+96,19,DIM)
		var state="已完成" if done else ("起点" if open else "未解锁")
		if next:state="继续"
		txt(state,x+378,y+96,18,col,heavy,2)
	if resume:
		txt("上次过关    /    %s  %05d      核心 %d / %d      得分 %06d"%[game.valley.REGIONS[saved.map%3],saved.map,saved.hp,game.CORE_HP[game.difficulty],saved.score],177,617,22,PALE)
		button(176,665,404,68,"继续第 %02d 关"%(saved.wave+1),"continue","ENTER",true)
	else:
		txt("全部关卡已完成，可自由重玩。" if cleared==6 else "每关结束自动保存，战斗中途退出不会保存本关。",177,617,22,PALE)
	button(598,665,404,68,"从头开始","begin","1",not resume)
	button(1020,665,404,68,"返回主界面","menu","ESC")
	txt("各难度独立记录进度。重新挑战不会清除已解锁的关卡。",177,793,18,DIM)

func settings(y):
	for a in [[908,"灵敏度  %.1f"%game.sensitivity,"sense"],[1080,"画质  "+["流畅","均衡","精细"][game.quality],"quality"],[1246,"音量设置 · 静音" if game.muted else "音量设置","audio"]]:
		var x=a[0]
		var r=Rect2(x,y-28,145,42)
		buttons.append([r,a[2]])
		var hover=r.has_point(pointer)
		box(x,y-27,145,40,Color(1,1,1,.17 if hover else .062))
		txt(a[1],x+72,y,18,GOLD if hover else PALE,heavy,1)
	txt("F11  全屏",1497,y,18,DIM,normal,2)

func panel():
	overlay(Color(.018,.046,.073,.81))
	txt("防御暂停",800,228,64,PALE,heavy,1)
	txt("S Y S T E M    /    P A U S E",800,274,19,GOLD,digits,1)
	button(590,331,420,68,"继续防御","resume","ESC",true)
	button(590,414,205,62,"作战手册","book","F1")
	button(805,414,205,62,"3D 图鉴","atlas","F2")
	button(590,491,420,62,"重新开始","begin")
	button(590,568,420,62,"返回主界面","menu")
	button(590,645,420,62,"战地改装    %d / 6"%game.perks.owned.size(),"perks","P")
	settings(837)

func result():
	overlay(Color(.017,.047,.072,.84))
	var win=game.mode==game.WIN
	var p=game.points
	draw_texture_rect(emblem,Rect2(758,34,84,84),false)
	txt("防线守住了" if win else "基地已失守",800,193,64,PALE,heavy,1)
	txt("SECTOR  SECURED" if win else "SIGNAL  LOST",800,235,21,GOLD if win else RED,digits,1)
	for i in 4:
		var x=320+i*320
		txt(["防御波次","消灭害虫","玩家击杀","最终得分"][i],x,294,21,DIM,normal,1)
		txt([str(game.wave)+" / 6",str(game.kills),str(game.manual_kills),str(game.score)][i],x,354,54,GOLD if i==3 else PALE,digits,1)
	txt("战斗奖励",207,410,23,PALE,heavy)
	txt("最高连杀  %d      单发最高  %d      战斗分  %d      通关耐久  +%d"%[p.best_streak,p.best_multi,p.combat,p.finish_bonus],1393,410,19,DIM,normal,2)
	for i in Scoring.LABELS.size():
		var x=207+i*240
		slab(x,432,226,106,Color("142935"))
		box(x,432,226,3,REWARD_COLORS[i])
		txt(Scoring.LABELS[i],x+113,471,21,REWARD_COLORS[i],heavy,1)
		txt("+%d"%p.bonuses[i],x+113,517,34,PALE,digits,1)
	txt("%s        本地最高分    %06d           核心耐久    %d%%"%[game.LEVELS[game.difficulty],game.best,roundi(game.hp/game.max_hp*100.)],800,611,22,GOLD,heavy,1)
	txt("用时  %02d:%02d      虫后召唤  %d      自爆蚁引爆  %d      耿直小咬引爆  %d 群      弹蚜甜点被吃  %d 份"%[int(game.elapsed/60),int(game.elapsed)%60,game.summoned,game.detonated,game.midges_detonated,game.aphids_eaten],800,652,18,DIM,normal,1)
	button(468,693,321,68,"再战一次","begin","ENTER",true)
	button(810,693,321,68,"返回主界面","menu","ESC")
	if win:txt("进度保存失败" if game.save_failed else "第 06 关已完成    /    进度已保存",800,815,19,RED if game.save_failed else MINT,heavy,1)


func battle():
	var side=offset/ratio
	draw_texture_rect(vertical,Rect2(-side.x,-side.y,1600+side.x*2,160+side.y),false,Color(.008,.024,.044,.73))
	draw_texture_rect(lower,Rect2(-side.x,709,1600+side.x*2,191+side.y),false,Color(.003,.024,.04,.89))
	if game.damage_time>0:
		var alpha=game.damage_time*.81
		draw_texture_rect(shade,Rect2(-side.x,-side.y,391,900+2*side.y),false,Color(1,.098,.04,alpha))
		draw_texture_rect(shade,Rect2(1600+side.x,-side.y,-391,900+2*side.y),false,Color(1,.098,.04,alpha))
	# Wave progress and threat count
	slab(36,31,289,84,GLASS)
	box(36,31,4,84,GOLD)
	txt("虫潮",58,70,22,GOLD,heavy)
	txt("%02d"%game.wave,122,73,37,PALE,digits)
	txt("/ 06",175,70,21,DIM,digits)
	var count=game.remaining_units()
	txt("剩余 %d"%count,306,69,16,PALE,normal,2)
	bar(59,91,241,5,1.-float(count)/game.wave_total(game.wave-1),GOLD)
	txt("%s    /    %02d:%02d"%[game.LEVELS[game.difficulty],int(game.elapsed/60),int(game.elapsed)%60],40,143,17,PALE,heavy,0,true)
	slab(1274,31,290,84,GLASS)
	txt("击杀",1292,65,17,DIM)
	txt("%03d"%game.kills,1339,67,25,PALE,digits)
	txt("%06d"%game.score,1544,70,33,GOLD,digits,2)
	txt("本关得分",1292,98,17,DIM)
	if game.points.stacks>0:txt("×%.3f"%game.points.factor(),1370,98,16,GOLD,digits)
	txt("%d"%game.points.wave_points,1544,99,22,MINT,digits,2)
	txt("F1 手册    F2 图鉴    ESC 暂停",1544,141,16,PALE,normal,2,true)
	compass()
	var locks={}
	if game.selected==2:
		for f in game.flights:
			if f.kind==game.Arc.SEEKER and is_instance_valid(f.follow) and not f.follow.dead:
				locks[f.follow]=true
	var target=game.missile_focus() if game.selected==2 else game.aim()[0]
	tags(locks,target)
	reticle(target!=null)
	if game.intermission>0:
		center_note(("进度保存失败" if game.save_failed else "已自动保存")+"    /    下一波  %d s    [ 空格跳过 ]"%ceili(game.intermission),148,22)
	elif game.banner_t>0:
		center_note(game.banner,151,25)
	elif is_instance_valid(game.queen):
		slab(610,96,380,56,GLASS)
		txt(Pest.NAMES[5],800,123,18,RED,heavy,1)
		bar(625,134,350,5,game.queen.hp/game.queen.max_hp,RED)
	var tower=game.towers[game.selected]
	var disabled=tower.disabled
	if disabled>0.:
		var fog=Color(.48,.61,1.,minf(.3,disabled*.38))
		draw_texture_rect(shade,Rect2(-side.x,-side.y,480,900+2*side.y),false,fog)
		draw_texture_rect(shade,Rect2(1600+side.x,-side.y,-480,900+2*side.y),false,fog)
		center_note("迷雾禁用    %.1f s    /    按 1 – 4 切换炮塔"%disabled,617,21)
	elif tower.webbed>0.:
		center_note("蛛网缠绕   /   射速减半    %.1f s"%tower.webbed,636,19)
	elif game.tip_t>0:center_note(game.tip,670,18)
	if tower.slimed>0.:
		center_note("弹蚜甜点的黏液   /   精度下降    %.1f s"%tower.slimed,579,19)
	reward_feed()
	PerkMenu.ribbon(self)
	if game.bounty.seconds>0.:
		var y=298 if game.shield.hp>0. else 232
		slab(36,y,289,58,GLASS)
		txt("爽快射击",53,y+31,19,GOLD,heavy)
		txt("%.1f s"%game.bounty.seconds,304,y+31,20,PALE,digits,2)
		bar(54,y+42,250,5,game.bounty.seconds/game.Bounty.DURATION,GOLD)
	if game.shield.hp>0.:
		slab(36,232,289,58,GLASS)
		txt("镜甲护盾   %d"%ceili(game.shield.hp),53,263,19,GOLD,heavy)
		txt("%.1f s"%game.shield.time_left,304,263,20,PALE,digits,2)
		bar(54,274,250,5,game.shield.hp/game.Shield.CAPACITY,GOLD)
	status()
	equipment(locks.size(),target!=null)
	skills()

func reward_feed():
	var p=game.points
	var y=158
	if p.streak>0:
		slab(1274,y,290,65,GLASS)
		txt("× %d"%p.streak,1292,y+41,34,GOLD,digits)
		var label="换塔连杀" if p.relay else "连杀"
		txt("%s  +%d"%[label,p.streak_award] if p.streak>1 else "连杀就绪",1544,y+39,21,PALE,heavy,2)
		bar(1292,y+51,252,4,p.time_left/Scoring.WINDOW,GOLD)
		y+=72
	for entry in p.feed:
		var color=REWARD_COLORS[entry.kind]
		var fade=minf(entry.ttl*3.,1.)
		var detail="×%d"%entry.count if entry.count else ""
		if entry.distance:detail="%d m"%entry.distance
		slab(1274,y,290,40,Color(GLASS,fade*.78),7)
		box(1274,y,3,40,Color(color,fade))
		txt(Scoring.LABELS[entry.kind]+"  "+detail,1292,y+27,18,Color(color,fade),heavy)
		txt("+%d"%entry.points,1544,y+28,23,Color(PALE,fade),digits,2)
		y+=45

func center_note(s,y,fs):
	var w=heavy.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+54
	slab(800-w/2.,y-fs-10,w,fs+24,GLASS,9.)
	box(800-w/2.,y-fs-10,3,fs+24,GOLD)
	txt(s,800,y,fs,PALE,heavy,1)

func compass():
	var yaw=rad_to_deg(-game.heading)
	for a in range(-140,141,5):
		var x=800+(a-yaw)*6.5
		if abs(x-800)>270: continue
		var major=a%15==0
		var col=Color(PALE,(1.-abs(x-800)/333.)*.84)
		box(x,33,2,14 if major else 6,col)
		if major:txt(str(posmod(a,360)) if a!=0 else "N",x,68,16,col,digits,1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(793,22),Vector2(807,22),Vector2(800,32)]),GOLD)
	for e in game.bugs:
		if e.charmed>0:continue
		var diff=e.position-game.camera.position
		var x=800+(rad_to_deg(atan2(diff.x,-diff.z))-yaw)*6.5
		if abs(x-800)<270:draw_circle(Vector2(x,80),3.5 if diff.length()<18 else 2.4,RED if diff.length()<18 else GOLD)
	for npc in game.visitors:
		if npc.state==game.Visitor.EXIT:continue
		var diff=npc.position-game.camera.position
		var x=800+(rad_to_deg(atan2(diff.x,-diff.z))-yaw)*6.5
		if abs(x-800)<270:draw_circle(Vector2(x,80),5.,game.Visitor.AQUA)

func visitor_tags(target):
	for npc in game.visitors:
		if npc.state==game.Visitor.EXIT and not npc.cargo:continue
		if not game.camera.is_position_in_frustum(npc.position):continue
		var pt=local(game.camera.unproject_position(npc.position))
		var dy=maxf(111.,pt.y-clampf(1180./npc.position.distance_to(game.camera.position),31.,96.))
		if npc.state==game.Visitor.ORBIT:
			var label=("Q  结盟  " if npc==target else "")+game.Visitor.NAMES[npc.species]
			txt(label,pt.x,dy-6,17,game.Visitor.AQUA,heavy,1,true)
			bar(pt.x-25,dy,50,3,npc.time_left/npc.stay,game.Visitor.AQUA)
			if npc.hits>0:
				txt("受惊  %d/%d"%[npc.hits,game.Visitor.FLEE_HITS],pt.x,dy+31,16,GOLD,heavy,1,true)
		else:
			var center=Vector2(pt.x,dy-6)
			draw_circle(center,17,Color(INK,.94))
			draw_arc(center,16.,0.,TAU,36,game.Visitor.FRIEND,2.,true)
			txt("友",center.x,center.y+7,20,game.Visitor.FRIEND,heavy,1)

func tags(locks,target):
	var left=0
	var right=0
	for e in game.bugs:
		var pt=local(game.camera.unproject_position(e.position))
		if game.camera.is_position_behind(e.position):
			pt.x=-1 if (e.position-game.camera.position).dot(game.camera.basis.x)<0. else 1601.
		if pt.x<15 or pt.x>1585:
			if e.charmed<=0:
				if pt.x<15:left+=1
				else:right+=1
			continue
		var dist=e.position.distance_to(game.camera.position)
		var close=dist<16.
		var ally=e.charmed>0
		var elite=e.kind in [Pest.KILLER_BEE,Pest.SCORPION]
		var col=VIOLET if ally else (RED if close else GOLD)
		var y=local(game.camera.unproject_position(e.position+Vector3.UP*e.radius*1.15)).y-10
		var x=pt.x
		if locks.has(e) and pt.y>110 and pt.y<708:
			var r=clampf(pt.y-y-6.,16.,52.)
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var q=pt+corner*r
				var bracket=PackedVector2Array([q-Vector2(corner.x*9.,0),q,q-Vector2(0,corner.y*9.)])
				draw_polyline(bracket,Color(INK,.7),4.,true)
				draw_polyline(bracket,MINT,2.,true)
		if e==target or elite or ally or e.recent>0 or close or e.kind in [Pest.SPITTER,Pest.QUEEN,Pest.CATERPILLAR,Pest.MOSQUITO,Pest.MOTH,Pest.ANT,Pest.LOCUST,Pest.ROACH]:
			var w=113 if elite else (83 if e==target else 49)
			if e.kind==Pest.SCORPION:
				for part in e.segments:
					var top=part.global_position+Vector3.UP*.45
					if not game.camera.is_position_behind(top):
						y=minf(y,local(game.camera.unproject_position(top)).y-10.)
			var dy=clampf(y,103,706)
			box(x-w*.5-2,dy-2,w+4,8,Color(INK,.85))
			var down=e.feign_left>0.
			bar(x-w*.5,dy,w,4,e.hp/(Pest.FINISH_HP if down else e.max_hp),GOLD if down else col)
			if e.heal_time>0.:
				txt("+%d"%roundi(e.healed),x+w*.5+10,dy-20.*(1.-e.heal_time),18,SLIME,heavy,0,true)
			if pt.y>746 and close:
				line(Vector2(x-6,dy+12),Vector2(x,dy+18),col,3.)
				line(Vector2(x,dy+18),Vector2(x+6,dy+12),col,3.)
			if down:
				var label="诈死  %.1fs"%e.feign_left
				if e==target:label+="   /   补刀 %d  ·  Q 策反"%ceili(e.hp)
				txt(label,x,dy-10,17,GOLD if e.feign_left>1. else RED,heavy,1,true)
				bar(x-w*.5,dy+6,w,2,e.feign_left/Pest.FEIGN_TIME,VIOLET)
			elif ally:
				draw_circle(Vector2(x,dy-24),17,Color(INK,.93))
				draw_arc(Vector2(x,dy-24),16.,-PI*.5,-PI*.5+TAU*minf(1.,e.charmed/game.charm_duration(e.kind)),36,VIOLET,2.4,true)
				txt("乱",x,dy-17,20,VIOLET,heavy,1)
			elif e.stunned>0.:
				txt("麻痹",x,dy-9,17,MINT,heavy,1,true)
			elif e.revived:
				txt("小强 · 狂暴",x,dy-9,16,RED,heavy,1,true)
			elif elite:
				var title=Pest.NAMES[e.kind]
				if e.kind==Pest.KILLER_BEE and e.charge>.01:title+=" · 制导"
				if e.kind==Pest.SCORPION and e.charge>.01:title+=" · 尾刺" if e.position.distance_to(e.target)<2.5 else " · 蓄毒"
				txt(title,x,dy-9,18,RED if e.charge>.01 else GOLD,heavy,1,true)
			elif e.kind==Pest.MIDGE and close:
				txt(Pest.NAMES[e.kind],x,dy-9,15,RED,heavy,1,true)
			elif e.kind==Pest.APHID and e.cooldown>4.2:
				txt("黏液  →  %02d"%(e.slime_target+1),x,dy-9,16,SLIME,heavy,1,true)
			elif e.gnawing:
				txt("巨鼠啃咬核心",x,dy-10,17,RED,heavy,1,true)
			elif e.kind==Pest.MITE and e.web_timer>4.4:
				txt("疾行蛛 · 吐网",x,dy-10,16,MINT,heavy,1,true)
			elif e.kind==Pest.CATERPILLAR and e.charge>.01:
				txt("蓄刺",x,dy-9,17,RED,heavy,1,true)
			elif e.kind==Pest.MOTH and e.mist_target>=0:
				txt("迷雾  →  %02d"%int(e.mist_target+1),x,dy-10,17,VIOLET,heavy,1,true)
			elif e.kind==Pest.MOSQUITO and e.mosquito_move==Pest.MosquitoMove.DASH:
				txt("突刺",x,dy-10,17,RED,heavy,1,true)
			elif e.kind==Pest.ANT and dist<18.:
				txt("自爆蚁",x,dy-10,16,RED,heavy,1,true)
			elif e==target:
				txt(Pest.NAMES[e.kind],x,dy-9,16,PALE,heavy,1,true)
		elif e.kind==Pest.MIDGE:
			draw_arc(pt,clampf(220./dist,6.,15.),.3,TAU-.3,16,Color("ff6788"),1.7,true)
		else:
			line(Vector2(x-5,y-4),Vector2(x,y),col)
			line(Vector2(x,y),Vector2(x+5,y-4),col)
	if game.selected==2 and target is Pest and not game.camera.is_position_behind(target.position):
		var pt=local(game.camera.unproject_position(target.position))
		for side in [-1,1]:
			var tip=pt+Vector2(13*side,0)
			var mark=PackedVector2Array([tip+Vector2(7*side,-6),tip,tip+Vector2(7*side,6)])
			draw_polyline(mark,INK,6.,true)
			draw_polyline(mark,GOLD,3.,true)
	visitor_tags(target)
	for spike in game.spines:
		if spike.dead or game.camera.is_position_behind(spike.position):continue
		var p=local(game.camera.unproject_position(spike.position))
		if p.x<12. or p.x>1588. or p.y<48. or p.y>772.:continue
		var guided=spike.kind==game.Arc.GUIDED
		var c=GOLD if spike==target else (VIOLET if guided else Color("ff5263"))
		var r=clampf(404./spike.position.distance_to(game.camera.position),16.,44.)
		for i in 4:
			var d=Vector2.UP.rotated(PI*.5*i)
			var point=p+d*r
			var edge=d.rotated(PI*.5)
			for sign_x in [-1,1]:
				var corner=point-d*7+edge*sign_x*7
				line(point,corner,INK,4.)
				line(point,corner,c,2.2)
		txt("制导毒刺" if guided else "飞刺",p.x,p.y-r-7,15,c,heavy,1,true)
	for n in [0,1]:
		var count=left if n==0 else right
		if count<=0:continue
		var p=Vector2(20 if n==0 else 1580,444)
		var s=1 if n==0 else -1
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(17*s,-17),p+Vector2(17*s,17)]),RED)
		txt(str(count),p.x+35*s,p.y+7,20,PALE,digits,1,true)

func reticle(has_target):
	var p=Vector2(800,450)
	var t=game.towers[game.selected]
	var col=RED if t.locked>0 or t.disabled>0 else PALE
	var w=13+game.recoil*590.
	if t.slimed>0.:
		col=SLIME
		w+=19. if game.zoom else 12.
		var extent=450.*Tower.SLIME_SPREAD/tan(deg_to_rad(game.camera.fov*.5))
		for j in 12:
			var a=TAU*j/12.
			draw_arc(p,extent,a,a+.22,7,Color(SLIME,.84),2.5,true)
	if t.idx==3:
		w+=t.spread*t.spread*(28. if game.zoom else 17.)
		if t.spin>0:
			draw_arc(p,49.,-2.66,-.48,32,INK,5.,true)
			draw_arc(p,49.,-2.66,-2.66+2.18*t.spin,32,MINT,3.,true)
	elif t.idx==2:
		var radius=bounds.y*Tower.SEEKER_FOCUS/ratio
		for j in 8:
			var a=TAU*j/8.
			draw_arc(p,radius,a-.21,a+.21,10,Color(INK,.65),3.5,true)
			draw_arc(p,radius,a-.21,a+.21,10,GOLD if has_target else Color(MINT,.6),1.8,true)
	elif t.idx==0:
		for j in 4:
			var a=PI*(.25+j*.5)
			draw_arc(p,33.+game.recoil*820.,a-.25,a+.25,10,Color(INK,.8),4.,true)
			draw_arc(p,33.+game.recoil*820.,a-.25,a+.25,10,GOLD,2.,true)
		if game.burst_timer>0.:
			txt("破片 ×%d"%game.burst_count,800,523,18,GOLD,heavy,1,true)
	for i in 4:
		var d=Vector2.RIGHT.rotated(i*PI*.5)
		line(p+d*(w-1),p+d*(w+15),Color(INK,.79),5)
		line(p+d*w,p+d*(w+14),col,2.3)
		if game.hit_time>0:
			var r=d.rotated(.785)
			line(p+r*8,p+r*18,GOLD,3.)
	draw_circle(p,4,Color(INK,.7))
	draw_circle(p,2.3,MINT)
	if t.heat>.02:
		draw_arc(p,43.,.48,2.66,32,Color(INK,.69),5.,true)
		draw_arc(p,43.,.48,.48+2.18*t.heat,32,RED if t.heat>.8 else GOLD,3.,true)
	if game.zoom:draw_arc(p,129.,0.,TAU,96,Color(PALE,.28),1.5,true)
	
func status():
	slab(36,762,299,109,GLASS)
	var c=MINT if game.hp>game.max_hp*.32 else RED
	draw_texture_rect(emblem,Rect2(53,779,48,48),false)
	txt("核心耐久",113,810,19,PALE,heavy)
	txt("%04d"%ceili(game.hp),313,814,34,c,digits,2)
	var target=maxf(game.hp,game.bounty.repair_target)
	if target>game.hp:
		txt("火线损管  →  %d"%ceili(target),311,752,19,MINT,heavy,2,true)
	for i in 17:
		var x=56+i*15.5
		bar(x,835,13,12,target/game.max_hp*17.-i,Color(MINT,.4))
		var fill=clampf(game.hp/game.max_hp*17.-i,0.,1.)
		if fill>0.:box(x,835,13*fill,12,c)
	
func equipment(lock_count,has_target):
	var t=game.towers[game.selected]
	var tint=Color(Tower.HUES[game.selected])
	slab(627,709,346,48,GLASS)
	var rpm=t.rate
	var label=["近炸破片","重型爆破","自动锁定","右键预旋"][t.idx]
	if t.disabled>0.:label="迷雾禁用"
	elif t.locked>0.:label="过热冷却"
	elif t.idx==2 and has_target:label="准星优先"
	elif t.idx==3 and t.spin>0.:
		rpm=roundi(t.firing_rate())
		if game.firing:label="持续扫射" if t.spin>=1. else "加速中"
		elif game.zoom:label="预旋就绪" if t.spin>=1. else "预旋中"
		else:label="减速中"
	if t.webbed>0.:rpm=roundi(rpm*.5)
	txt(label,647,740,18,GOLD if t.idx==0 else PALE,heavy)
	txt("%d"%rpm,817,741,26,tint,digits,2)
	txt("RPM",825,740,15,DIM,digits)
	var hint="滚轮调速" if Tower.STEP[t.idx]>0 else "固定射速"
	if t.overdrive:hint="最高档" if Tower.STEP[t.idx]>0 else "射速 ×1.5"
	if t.idx==2:
		hint="锁定  %02d"%lock_count
		if lock_count==0 and t.locked<=0. and t.disabled<=0.:hint="搜索中" if game.firing else "左键发射"
	txt(hint,957,739,16,DIM,heavy,2)
	if t.idx==3:bar(641,750,318,3,t.spin,MINT)
	for i in 4:
		var x=364+i*208
		var on=game.selected==i
		var col=Color(Tower.HUES[i])
		var a=game.towers[i]
		slab(x,770,199,101,Color("123440") if on else GLASS)
		box(x,770,199,4,col if on else Color(DIM,.24))
		hotkey(x+14,785,str(i+1),col if on else DIM)
		if a.disabled>0.:
			txt("禁用",x+56,805,17,RED,heavy)
			txt("%.1fs"%a.disabled,x+181,805,18,RED,digits,2)
		elif a.webbed>0.:
			txt("蛛网 ×½",x+56,805,16,MINT,heavy)
			if a.locked<=0.:txt("%.1fs"%a.webbed,x+181,805,17,MINT,digits,2)
		elif a.slimed>0.:
			txt("黏液",x+56,805,16,SLIME,heavy)
			if a.locked<=0.:txt("%.1fs"%a.slimed,x+181,805,17,SLIME,digits,2)
		elif on:txt("手动",x+56,805,16,col,heavy)
		elif i==1 and is_instance_valid(a.tracking) and a.locked<=0.:
			txt("AI  "+Pest.NAMES[a.tracking.kind],x+56,805,16,col,heavy)
		else:txt("AI  自卫",x+56,805,16,DIM,heavy)
		if a.disabled>0.:box(x,770,199,4,RED)
		elif a.locked>0:
			txt("%.1fs"%a.locked,x+181,805,17,RED,digits,2)
		elif a.webbed<=0. and a.slimed<=0. and not on and is_instance_valid(a.tracking):
			draw_circle(Vector2(x+177,799),4,MINT)
		txt(Tower.TITLE[i],x+14,839,20,PALE,heavy)
		bar(x+15,852,167,5,a.heat,RED if a.locked>0 or a.heat>.8 else col)
	
func skills():
	for i in 3:
		var x=1213+i*119
		var cd=game.cds[i]
		var col=[VIOLET,GOLD,MINT][i] if cd<=0 else DIM
		slab(x,762,111,109,GLASS)
		hotkey(x+11,775,["Q","E","F"][i],col)
		var p=Vector2(x+73,790)
		if cd>0:txt("%.1f"%cd,p.x,p.y+8,23,col,digits,1)
		elif i==0:
			for j in 3:draw_arc(p,6+j*5,.33,5.94,30,col,2.1,true)
			draw_circle(p,3,col)
		elif i==1:
			for j in [-1,1]:line(p+Vector2(10,j*3-10),p+Vector2(-10,-10*j+10),col,2.6)
			line(p+Vector2(16,-16),p+Vector2(-10,10),col,2)
		else:
			for j in [-1,0,1]:
				line(p+Vector2(j*11,-13),p+Vector2(j*11,6),col,2)
				draw_circle(p+Vector2(j*11,9),3.3,col)
		txt(["魅惑","天坠导弹","集束轰炸"][i],x+55,837,18,col,heavy,1)
		bar(x+10,851,90,4,1.-cd/game.cooldown_for(i),col)
