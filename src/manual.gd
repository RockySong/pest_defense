extends Node

const Viewer=preload("res://src/showcase.gd")
const Notes=preload("res://src/field_notes.gd")
const Pest=preload("res://src/pest.gd")
const Tower=preload("res://src/tower.gd")
const STAGE=Rect2(64,124,812,458)
const TABS=["作战手册","害虫","NPC","炮塔","技能"]
const CODES=["FIELD MANUAL","HOSTILE","VISITOR","TURRET","SUPPORT"]
const COLORS=["ffc14f","58efdb","a4ef83","ffb757","d5a8ff"]
const RECORDS=[Notes.GUIDE,Notes.PESTS,Notes.NPC,Notes.TOWERS,Notes.SKILLS]
# Atlas slots only. Each row is a threat tier, ground before air.
const PEST_ORDER=[
	Pest.APHID,Pest.MIDGE,
	Pest.MITE,Pest.ANT,Pest.HORNET,
	Pest.ROACH,Pest.MOSQUITO,Pest.LOCUST,Pest.SPITTER,
	Pest.RAT,Pest.CATERPILLAR,Pest.BEETLE,Pest.MOTH,
	Pest.SCORPION,Pest.KILLER_BEE,
	Pest.QUEEN,
]
var pest_titles=PEST_ORDER.map(func(kind):return Pest.NAMES[kind])
var tab=0
var page=0
var entry=0
var viewer
var glow
var wrapped=[]

func _ready():
	glow=GradientTexture2D.new()
	glow.width=512
	glow.height=256
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1.1,.5)
	glow.gradient=Gradient.new()
	glow.gradient.colors=PackedColorArray([Color("29576a"),Color("0c1e2a")])

func open(group):
	if not viewer:
		viewer=Viewer.new()
		add_child(viewer)
	select(group,0)

func close():
	viewer.free()
	viewer=null
	get_parent().buttons.clear()

func select(group,index):
	tab=group
	page=posmod(index,RECORDS[tab].size())
	entry=PEST_ORDER[page] if tab==1 else page
	var demo=Notes.DEMOS[page] if tab==0 else [tab,entry]
	viewer.exhibit(demo[0],demo[1])
	var h=get_parent()
	wrapped.clear()
	for s in RECORDS[tab][entry].slice(-3):
		wrapped.append(wrap_text(h.normal,s))
	h.buttons.clear()

func wrap_text(font,s):
	var lines=[]
	var current=""
	for ch in s:
		if font.get_string_size(current+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x>588 and not "。，！、」）".contains(ch):
			lines.append(current)
			current=""
		current+=ch
	lines.append(current)
	return lines

func choose(action):
	if action.begins_with("tab"):select(int(action.substr(3)),0)
	elif action.begins_with("item"):select(tab,int(action.substr(4)))
	elif action=="prev":select(tab,page-1)
	elif action=="next":select(tab,page+1)
	elif action=="spin":
		viewer.spinning=not viewer.spinning
		viewer.hold=0.
	elif action=="reset":viewer.reset_view()

func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT:choose("prev")
			KEY_RIGHT:choose("next")
			KEY_R:choose("reset")
			KEY_SPACE:choose("spin")
			_:return false
		return true
	if event is InputEventMouseMotion and viewer.dragging:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			viewer.drag(event.relative/get_parent().ratio)
		else:viewer.dragging=false
		return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			viewer.dragging=false
			return true
		if not event.pressed or not STAGE.has_point(get_parent().local(event.position)):return false
		match event.button_index:
			MOUSE_BUTTON_LEFT:viewer.dragging=true
			MOUSE_BUTTON_WHEEL_UP:viewer.magnify(1.12)
			MOUSE_BUTTON_WHEEL_DOWN:viewer.magnify(1./1.12)
		return true
	return false

func tick(dt):
	viewer.tick(dt)

func titles(g):
	return [Notes.CHAPTERS,pest_titles,g.Visitor.NAMES,Tower.MODEL,g.SKILLS][tab]

func stats(g):
	match tab:
		0:
			var total=0
			for i in g.WAVES.size():total+=g.wave_total(i)
			return "%s难度    /    核心耐久 %d    /    本地图共 %d 个目标"%[g.LEVELS[g.difficulty],g.CORE_HP[g.difficulty],total]
		1:return "基础生命  %d     /     基础速度  %s     /     %s"%[Pest.HEALTH[entry],String.num(Pest.SPEED[entry],2),"魅惑免疫" if entry in Pest.CHARM_IMMUNE else ("魅惑 3 秒" if entry in [Pest.KILLER_BEE,Pest.SCORPION] else "魅惑 6 秒")]
		2:return "第 %d 关起    /    每 %d 个目标来访    /    停留 %d 秒"%[g.Visitor.FIRST[page],g.Visitor.INTERVAL[page],g.Visitor.STAY[page]]
		3:
			var rpm=str(Tower.RATES[page])
			if Tower.STEP[page]>0:rpm="%d – %d"%[Tower.LOW[page],Tower.HIGH[page]]
			return "按键  %d     /     %s     /     %s RPM"%[page+1,Tower.TITLE[page],rpm]
		4:
			var detail=["半径  %.2f"%g.CHARM_RADIUS,"爆心伤害  %d"%g.SKY_DAMAGE,"单枚伤害  %d"%g.CLUSTER_DAMAGE]
			return "按键  %s     /     %s     /     %s冷却  %s 秒"%["QEF"[page],detail[page],g.LEVELS[g.difficulty],String.num(g.cooldown_for(page),2)]

func chip(h,r,label,action,col,active=false):
	var hover=r.has_point(h.pointer)
	h.buttons.append([r,"manual_"+action])
	h.slab(r.position.x,r.position.y,r.size.x,r.size.y,col if active else (Color("305365") if hover else Color("162c3a")),8)
	h.txt(label,r.get_center().x,r.get_center().y+7,20,h.INK if active else (col if hover else h.PALE),h.heavy,1)

func render(h):
	var col=Color(COLORS[tab])
	h.overlay(Color("08131e"))
	h.draw_texture_rect(h.emblem,Rect2(62,23,58,58),false)
	h.txt("第 07 隔离区",134,50,22,h.PALE,h.heavy)
	h.txt("S W A R M F A L L",135,73,15,h.GOLD,h.digits)
	chip(h,Rect2(335,28,182,48),"作战手册   F1","tab0",h.GOLD,tab==0)
	h.txt("3D 图鉴   F2",575,60,21,h.MINT,h.heavy)
	h.buttons.append([Rect2(560,28,150,48),"manual_tab1"])
	for i in range(1,5):
		chip(h,Rect2(727+(i-1)*148,28,138,48),"%s   %02d"%[TABS[i],RECORDS[i].size()],"tab"+str(i),Color(COLORS[i]),tab==i)
	h.button(1375,26,161,52,"返回","back","ESC")
	h.box(64,98,1472,1,Color(h.DIM,.34))
	draw_stage(h,col)
	draw_notes(h,col)
	draw_index(h,col)

func draw_stage(h,col):
	h.draw_texture_rect(glow,STAGE,false)
	var center=STAGE.get_center()
	for i in range(-10,11):h.box(center.x+i*40,124,1,458,Color(col,.047))
	for i in range(-5,6):h.box(64,center.y+i*40,812,1,Color(col,.047))
	for radius in [144,198]:
		h.draw_arc(center,radius,0.,TAU,120,Color(col,.19),1.3,true)
	for i in 72:
		var d=Vector2.RIGHT.rotated(i*TAU/72.)
		h.line(center+d*201,center+d*(212 if i%6==0 else 205),Color(col,.39),1.4)
	for x in [-1,1]:
		for y in [-1,1]:
			var p=center+Vector2(405*x,228*y)
			h.line(p,p-Vector2(x*28,0),col,3.)
			h.line(p,p-Vector2(0,y*22),col,3.)
	h.draw_texture_rect(viewer.get_texture(),STAGE,false)
	h.txt("%s    /    %02d"%[CODES[tab],page+1],88,160,17,col,h.digits,0,true)
	h.txt("%d %%"%roundi(viewer.zoom*100.),850,160,18,h.PALE,h.digits,2,true)
	h.txt("左键拖动  ·  旋转视角       滚轮  ·  缩放",65,631,20,h.DIM)
	chip(h,Rect2(525,600,187,46),"暂停旋转   空格" if viewer.spinning else "恢复旋转   空格","spin",col)
	chip(h,Rect2(723,600,153,46),"重置视角   R","reset",col)

func draw_notes(h,col):
	var data=RECORDS[tab][entry]
	var names=titles(h.game)
	var role="值班指南" if tab==0 else data[0]
	h.txt("%s    /    %s"%[TABS[tab],role],926,149,20,col,h.heavy)
	h.txt("%02d   /   %02d"%[page+1,names.size()],1536,149,20,h.DIM,h.digits,2)
	h.txt(names[page],923,213,50,h.PALE,h.heavy)
	h.txt(stats(h.game),926,257,20,h.DIM)
	h.box(926,277,610,1,Color(h.DIM,.33))
	var labels=Notes.HEADINGS[page] if tab==0 else ["基本介绍","特色","实战技巧"]
	for j in 3:
		var y=314+j*122
		var ink=h.GOLD if j==2 else col
		h.box(927,y-18,5,20,ink)
		h.txt(labels[j],944,y,22,ink,h.heavy)
		var lines=wrapped[j]
		for k in lines.size():h.txt(lines[k],926,y+34+29*k,22,h.PALE)

func draw_index(h,col):
	var names=titles(h.game)
	h.box(64,671,1472,1,Color(h.DIM,.29))
	h.txt("章节目录" if tab==0 else "图鉴目录   /   "+TABS[tab],64,714,23,h.PALE,h.heavy)
	if names.size()>1:
		h.txt("方向键切换",1292,712,18,h.DIM,h.normal,2)
		chip(h,Rect2(1316,685,105,38),"‹  上一页","prev",col)
		chip(h,Rect2(1431,685,105,38),"下一页  ›","next",col)
	var cols=mini(8,names.size())
	var width=(1472.+10)/cols-10
	for i in names.size():
		var x=64+(i%cols)*(width+10)
		var y=740+floori(float(i)/cols)*62
		var r=Rect2(x,y,width,52 if tab==1 else 107)
		var on=page==i
		var hover=r.has_point(h.pointer)
		h.buttons.append([r,"manual_item"+str(i)])
		h.slab(x,y,width,r.size.y,col if on else (Color("315466") if hover else Color("132937")),9)
		h.txt("%02d"%(i+1),x+15,y+32,17,h.INK if on else col,h.digits)
		h.txt(names[i],x+48,y+34,21,h.INK if on else h.PALE,h.heavy)
		if tab!=1:
			var sub=Notes.HEADINGS[i][0] if tab==0 else RECORDS[tab][i][0]
			h.txt(sub,x+48,y+76,18,h.INK if on else h.DIM)
