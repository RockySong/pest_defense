extends RefCounted

const LABELS=["音乐音量","UI 提示音","战斗主音量"]
const DETAILS=["菜单、战斗与结算配乐","点击、切塔、技能就绪与改装","武器、爆炸、虫群与警报"]
const X=708.
const WIDTH=390.
const Y=342.
const ROW=104.
var origin=0
var focus=0
var dragging=false

func open(g):
	origin=g.mode
	focus=0
	dragging=false
	g.mode=g.AUDIO
	g.hud.buttons.clear()
	if origin==g.PAUSE:g.music.duck(false)
	g.mix.cue("ui_open")

func choose(g,action):
	match action:
		"reset_audio":
			for i in LABELS.size():g.mix.set_level(i,100)
			g.mix.cue("ui_apply")
		"done":
			dragging=false
			g.mode=origin
			g.hud.buttons.clear()
			if origin==g.PAUSE:g.music.duck(true)
			g.mix.cue("ui_back")
		_:return
	g.save_settings()

func row_at(pos):
	for i in LABELS.size():
		if Rect2(346,Y+i*ROW-45,908,90).has_point(pos):return i
	return -1

func preview(g):
	if focus==g.mix.UI:g.mix.cue("ui_apply")
	elif focus==g.mix.BATTLE:g.sound("ahead",-14.)
	g.save_settings()

func step(g,amount):
	g.mix.set_level(focus,g.mix.levels[focus]+amount)
	preview(g)

func slide(g,x):
	g.mix.set_level(focus,roundi((x-X)*100./WIDTH))

func handle(g,event):
	if event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			choose(g,"done")
		elif not dragging:
			match event.physical_keycode:
				KEY_UP,KEY_DOWN:
					focus=wrapi(focus+(-1 if event.physical_keycode==KEY_UP else 1),0,LABELS.size())
					g.mix.cue("ui_step")
				KEY_LEFT:step(g,-5)
				KEY_RIGHT:step(g,5)
	elif event is InputEventMouseMotion and dragging:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:slide(g,g.hud.local(event.position).x)
		else:
			dragging=false
			preview(g)
	elif event is InputEventMouseButton:
		var pos=g.hud.local(event.position)
		var row=row_at(pos)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed:
				if dragging:
					dragging=false
					slide(g,pos.x)
					preview(g)
			elif row<0:g.hud.click_at(event.position)
			else:
				focus=row
				dragging=pos.x>=X-18 and pos.x<=X+WIDTH+18
				if dragging:slide(g,pos.x)
		elif event.pressed and not dragging and row>=0 and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			focus=row
			step(g,5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -5)

func render(h):
	var g=h.game
	var colors=[h.MINT,Color("9abaff"),h.GOLD]
	h.overlay(Color(.004,.022,.042,.7))
	h.slab(308,158,984,584,Color("091822fa"),32)
	h.box(308,158,984,3,h.MINT)
	for i in 7:
		var height=[14,29,44,21,36,24,11][i]
		h.box(353+i*8,219-height*.5,4,height,h.MINT)
	h.txt("音量设置",432,233,40,h.PALE,h.heavy)
	h.txt("已静音   /   按 M 恢复声音" if g.muted else "AUDIO   /   MIXER",1246,226,20,h.GOLD if g.muted else h.DIM,h.heavy,2)
	h.txt("拖动滑块或滚轮调节    ·    ↑ ↓ 选择声道    ← → 调节音量    ·    调整后自动保存",350,274,18,h.DIM)
	for i in LABELS.size():
		var y=Y+i*ROW
		var col=colors[i]
		var amount=g.mix.levels[i]
		var knob=X+WIDTH*amount*.01
		h.slab(346,y-45,908,90,Color(col,.13 if i==focus else (.09 if row_at(h.pointer)==i else .045)))
		if i==focus:h.box(346,y-45,4,90,col)
		h.txt(LABELS[i],375,y-3,25,h.PALE,h.heavy)
		h.txt(DETAILS[i],375,y+25,17,h.DIM)
		for tick in 11:h.box(X+tick*WIDTH*.1-1,y-17,2,5,Color(col,.5))
		h.bar(X,y-3,WIDTH,6,amount*.01,col)
		h.draw_circle(Vector2(knob,y),17,Color(col,.19))
		h.draw_circle(Vector2(knob,y),10,col)
		h.draw_circle(Vector2(knob,y),4,h.INK)
		h.txt("%d%%"%amount,1223,y+10,28,col,h.digits,2)
	h.box(346,617,908,1,Color(h.DIM,.26))
	h.button(346,648,205,56,"取消静音" if g.muted else "全部静音","sound","M")
	h.button(570,648,191,56,"恢复默认","reset_audio")
	h.button(1010,648,244,56,"完成","done","ESC",true)
