extends RefCounted
const Catalog=preload("res://src/perk_catalog.gd")
const Run=preload("res://src/perk_run.gd")

# Line art for the twelve systems and two mutually exclusive specializations.
static func glyph(h,id,o,c):
	var hex=PackedVector2Array()
	for i in 7:hex.append(o+Vector2.UP.rotated(i*TAU/6.)*54.)
	h.draw_colored_polygon(hex.slice(0,6),Color(c,.07))
	h.draw_polyline(hex,Color(c,.45),1.7,true)
	h.draw_arc(o,43.,0.,TAU,48,Color(c,.13),1.4,true)
	match id:
		"cool","nitro":
			for i in 6:
				var d=Vector2.UP.rotated(i*TAU/6.)
				h.line(o,o+d*32.,c,3.)
				for side in [-1,1]:h.line(o+d*14.,o+d.rotated(.44*side)*24.,c,3.)
			if id=="nitro":h.draw_arc(o,35.,0.,TAU,36,c,2.,true)
		"burst","spin":
			for i in 8:
				var d=Vector2.UP.rotated(i*TAU/8.)
				h.line(o+d*13.,o+d.rotated(.54 if id=="spin" else 0.)*32.,c,5.)
			h.draw_circle(o,7.,c)
		"watch","auto","guide":
			for r in [9,24]:h.draw_arc(o,r,0.,TAU,36,c,3.,true)
			for i in 4:
				var d=Vector2.UP.rotated(i*PI*.5)
				h.line(o+d*17.,o+d*34.,c,3.)
			if id!="guide":h.draw_circle(o,5.,c)
			if id=="auto":h.draw_arc(o,37.,0.,TAU,36,c,1.5,true)
		"pierce","solo","swap":
			for i in 3:
				var tip=o+Vector2(0,-29+i*18)
				for side in [-1,1]:h.line(tip,tip+Vector2(side*21,16),c,5.)
			if id=="solo":h.draw_arc(o,35.,0.,TAU,36,c,2.,true)
			if id=="pierce":h.line(o+Vector2.UP*30,o+Vector2.DOWN*31,c,3.)
		"cross","scent","friend":
			for i in 3:
				var a=Vector2.UP.rotated(i*TAU/3.)
				h.draw_arc(o+a*16.,14.,0.,TAU,32,c,3.,true)
				if id=="cross":h.line(o+a*33.,o-a*8.,c,3.)
				if id=="friend":h.draw_circle(o+a*16.,5.,c)
			if id=="scent":h.draw_circle(o,6.,c)
		"coat":
			var shield=PackedVector2Array()
			for v in [Vector2(0,-31),Vector2(25,-20),Vector2(21,12),Vector2(0,33),Vector2(-21,12),Vector2(-25,-20),Vector2(0,-31)]:shield.append(o+v)
			h.draw_polyline(shield,c,4.,true)
			h.line(o+Vector2(0,-21),o+Vector2(0,22),c,3.)

static func ribbon(h):
	var g=h.game
	var p=g.perks
	var ready=p.pending()>0
	var c=h.GOLD if ready else h.MINT
	var need=Run.threshold(g.wave)
	h.slab(36,158,289,66,Color(h.INK,.85),10)
	h.hotkey(53,171,"P",c)
	var label="选择改装  ×%d"%p.pending() if ready else "战地改装"
	h.txt(label,94,192,18,c,h.heavy)
	h.txt("%d / 6"%p.owned.size(),304,192,18,h.PALE,h.digits,2)
	if ready or p.unlocked>=g.wave:
		h.bar(54,207,250,4,1.,c)
	else:
		h.bar(54,207,148,4,float(g.points.wave_points)/need,c)
		h.txt("%d / %d"%[g.points.wave_points,need],306,214,14,h.PALE,h.digits,2)

static func render(h):
	var g=h.game
	var p=g.perks
	var choosing=not p.offers.is_empty()
	h.overlay(Color("091522"))
	for j in range(0,1600,50):h.box(j,0,1,900,Color(h.DIM,.035))
	for j in range(0,900,50):h.box(0,j,1600,1,Color(h.DIM,.035))
	h.draw_texture_rect(h.emblem,Rect2(74,57,68,68),false)
	h.txt("战地改装",167,103,48,h.PALE,h.heavy)
	h.txt("FIELD UPGRADES     /     %02d"%g.wave,171,133,16,h.GOLD,h.digits)
	h.txt("选择一项，立即生效" if choosing else "本局已装备",800,91,29,h.PALE,h.heavy,1)
	h.txt("待选  %d     /     已装备  %d · 6     /     战斗暂停"%[p.pending(),p.owned.size()],800,131,20,h.MINT,h.normal,1)
	h.button(1270,64,255,62,"暂存并返回" if choosing else "返回","close","ESC")
	h.box(74,160,1452,1,Color(h.DIM,.36))
	if choosing:
		for i in p.offers.size():
			var id=p.offers[i]
			var card=Catalog.CARDS[id]
			var c=Color(card.color)
			var x=74+i*294
			var r=Rect2(x,196,276,370)
			var hover=r.has_point(h.pointer)
			h.buttons.append([r,"pick"+str(i)])
			var y=186 if hover else 196
			h.slab(x,y,276,370,Color("203c4d") if hover else Color("132939"),17)
			h.box(x,y,276,4,c)
			h.hotkey(x+18,y+18,str(i+1),c)
			h.txt(card.group,x+256,y+39,17,c,h.heavy,2)
			glyph(h,id,Vector2(x+138,y+113),c)
			h.txt(card.name,x+138,y+211,29,h.PALE,h.heavy,1)
			h.txt(card.stat,x+138,y+252,26,c,h.heavy,1)
			var lines=card.text.split("\n")
			for j in lines.size():h.txt(lines[j],x+138,y+299+30*j,18,h.PALE,h.normal,1)
		if p.rerolls>0:h.button(75,601,255,58,"重新抽取  ×%d"%p.rerolls,"reroll","R")
		else:h.txt("本局重抽已用完",75,640,21,h.DIM)
		h.txt("点击卡片或按 1 – 5 选择。按 P 返回战场，保留当前候选。",1524,639,20,h.DIM,h.normal,2)
		h.txt("已装备",75,726,23,h.PALE,h.heavy)
		if p.owned.is_empty():h.txt("还没有改装。第一张会陪你打到本局结束。",75,791,21,h.DIM)
		for i in p.owned.size():
			var card=Catalog.CARDS[p.owned[i]]
			var x=75+i*244
			var r=Rect2(x,752,230,62)
			h.slab(x,752,230,62,Color("183044"))
			h.txt(card.name,x+114,792,22,Color(card.color),h.heavy,1)
			if r.has_point(h.pointer):h.txt(card.stat+"    "+card.text.replace("\n","  "),1524,727,18,h.DIM,h.normal,2)
	else:
		if p.owned.is_empty():h.txt("第一张改装即将解锁",800,405,38,h.PALE,h.heavy,1)
		for i in p.owned.size():
			var id=p.owned[i]
			var card=Catalog.CARDS[id]
			var c=Color(card.color)
			var x=75+(i%3)*488
			var y=208+floori(i/3.)*203
			h.slab(x,y,472,181,Color("142b3b"))
			glyph(h,id,Vector2(x+75,y+90),c)
			h.txt(card.name,x+154,y+56,26,c,h.heavy)
			h.txt(card.stat,x+450,y+55,21,c,h.heavy,2)
			var lines=card.text.split("\n")
			for j in lines.size():h.txt(lines[j],x+154,y+100+j*30,19,h.PALE)
		var status="本局已集齐 6 项改装" if p.owned.size()==6 else ("下一关开放新改装" if p.unlocked>=g.wave else "本关得分   %d / %d"%[g.points.wave_points,Run.threshold(g.wave)])
		h.txt(status,800,705,31,h.GOLD,h.heavy,1)
		h.txt("每关最多解锁一项。连杀、远射和魅惑奖励都能让你更早选卡。",800,768,21,h.DIM,h.normal,1)
