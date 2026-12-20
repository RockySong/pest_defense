extends RefCounted

const B=preload("res://src/bounty.gd")
const COLORS=[Color("57efbe"),Color("ff9857"),Color("ffd35b"),Color("67d8ff")]

static func render(h):
	var g=h.game
	var b=g.bounty
	h.overlay(Color(.015,.047,.082,.9))
	for i in range(0,1600,50):h.box(i,0,1,900,Color(h.DIM,.032))
	for i in range(0,900,50):h.box(0,i,1600,1,Color(h.DIM,.032))
	h.draw_texture_rect(h.emblem,Rect2(84,67,71,71),false)
	h.txt("击败"+g.Pest.NAMES[b.pending.front()],178,106,42,h.PALE,h.heavy)
	h.txt("ELITE DOWN    /    WAVE  %02d"%g.wave,181,142,17,h.GOLD,h.digits)
	h.txt("核心耐久   %d / %d"%[ceili(g.hp),g.max_hp],1516,101,23,h.MINT,h.heavy,2)
	h.txt("可用得分   %d"%g.points.combat,1516,140,23,h.GOLD,h.heavy,2)
	h.box(84,170,1432,1,Color(h.DIM,.4))
	if b.buying>0:
		exchange(h)
		return
	h.txt("选择一项特别奖励",800,239,36,h.PALE,h.heavy,1)
	h.txt("战斗暂停    /    待领取 %d 份    /    不占改装名额"%b.pending.size(),800,278,20,h.DIM,h.normal,1)
	var amount=b.affordable(g)
	var mult=g.Scoring.STACK_FACTOR
	var stats=["%d%% – %d%%"%[4*B.REPAIR_FACTOR,100*B.REPAIR_FACTOR],"+%d 秒"%B.DURATION,"× %.2f"%mult,"%d 分 / 点"%B.PRICE]
	var lines=[
		["随机修复核心，通常约 %d%%"%B.percent(0.),"每秒恢复 %d 点耐久"%B.REPAIR_SPEED,"恢复总量以满血为限"],
		["全塔解除过热，期间不发热","88 mm 加农炮射速 ×1.5","机炮与加特林调至最高档"],
		["后续得分提高 %d%%"%roundi((mult-1.)*100.),"每次相乘，本局持续生效","本关改装进度也会加快"],
		["用累计得分立即修复核心","每次最多兑换 %d 点耐久"%B.LIMIT,"兑换不扣本关改装进度"]]
	var captions=["抽取修复量","开启火力强化","得分倍率  ×%.3f → ×%.3f"%[g.points.factor(),g.points.factor()*mult],"选择数量   /   可换 %d 点"%amount]
	if b.capacity(g)<=0.:captions[0]="耐久已满或正在修满"
	if amount==0:captions[3]="耐久已满" if g.hp>=g.max_hp else "可用得分不足"
	for i in 4:
		var enabled=(i!=B.REPAIR or b.capacity(g)>0.) and (i!=B.EXCHANGE or amount>0)
		var x=84+i*363
		var r=Rect2(x,322,343,414)
		var hover=enabled and r.has_point(h.pointer)
		if enabled:h.buttons.append([r,"award"+str(i)])
		var y=314 if hover else 322
		var c=COLORS[i] if enabled else Color("758a96")
		var ink=h.PALE if enabled else h.DIM
		h.slab(x,y,343,414,Color("203e50") if hover else (Color("122938") if enabled else Color("101e2b")),20)
		h.box(x,y,343,4,c)
		h.hotkey(x+21,y+22,str(i+1),c)
		glyph(h,i,Vector2(x+171,y+75),c)
		h.txt(B.TITLES[i],x+171,y+163,33,ink,h.heavy,1)
		h.txt(stats[i],x+171,y+207,26,c,h.heavy,1)
		for j in 3:h.txt(lines[i][j],x+171,y+254+31*j,19,ink,h.normal,1)
		h.slab(x+12,y+346,319,56,c if hover else Color(c,.1),12)
		h.txt(captions[i],x+171,y+381,19,h.INK if hover else c,h.heavy,1)
	if b.last_claim!="":h.txt("已领取    /    "+b.last_claim,800,781,20,h.MINT,h.heavy,1)
	var next="选择后继续战斗" if b.pending.size()==1 else "选择后领取下一份"
	h.txt("按 1 – 4 或点击奖励    /    "+next,800,824,21,h.PALE,h.heavy,1)

static func glyph(h,id,o,c):
	h.draw_circle(o,52,Color(c,.07))
	h.draw_arc(o,49.,.18,TAU-.18,52,Color(c,.52),2.,true)
	match id:
		B.REPAIR:
			h.box(o.x-8,o.y-28,16,56,c)
			h.box(o.x-28,o.y-8,56,16,c)
		B.OVERDRIVE:
			for dx in [-19,0,19]:
				var p=o+Vector2(dx,abs(dx)*.45-7)
				h.draw_colored_polygon(PackedVector2Array([p+Vector2(-6,16),p+Vector2(-6,-12),p+Vector2(0,-23),p+Vector2(6,-12),p+Vector2(6,16)]),c)
				h.box(p.x-6,p.y+19,12,5,c)
		B.MULTIPLIER:
			for j in 3:
				var p=o+Vector2(0,j*18-24)
				h.draw_polyline(PackedVector2Array([p+Vector2(-24,13),p,p+Vector2(24,13)]),c,6.,true)
		B.EXCHANGE:
			for s in [-1,1]:
				var tip=o+Vector2(26,-11)*s
				h.line(o+Vector2(-26,-11)*s,tip,c,5.)
				h.line(tip,tip-Vector2(12,12)*s,c,5.)

static func exchange(h):
	var g=h.game
	var b=g.bounty
	var n=b.buying
	var limit=b.affordable(g)
	var c=COLORS[B.EXCHANGE]
	h.slab(380,217,840,515,Color("122938"),24)
	h.box(380,217,840,4,c)
	h.txt("花钱消灾",800,284,36,h.PALE,h.heavy,1)
	h.txt("每点耐久 %d 分    /    本次最多 %d 点"%[B.PRICE,limit],800,328,21,h.DIM,h.normal,1)
	h.txt("+%d"%n,800,423,68,c,h.digits,1)
	for j in 4:
		var d=[-10,-1,1,10][j]
		var x=[429,528,988,1087][j]
		h.button(x,362,86,65,("+" if d>0 else "")+str(d),"delta"+str(d))
	h.bar(430,460,740,7,float(n)/limit,c)
	h.txt("耐久  %d → %d"%[ceili(g.hp),ceili(g.hp+n)],430,516,23,h.MINT,h.heavy)
	h.txt("得分  %d → %d"%[g.points.combat,g.points.combat-n*B.PRICE],1170,516,23,h.GOLD,h.heavy,2)
	var note="滚轮或方向键微调    /    兑换立即生效"
	var repairing=b.repair_target>g.hp
	if repairing:note="火线损管正在修复至 %d 点，兑换达到此值将结束修复"%ceili(b.repair_target)
	h.txt(note,800,576,19,h.GOLD if repairing else h.DIM,h.normal,1)
	h.button(430,620,191,66,"返回","cancel","ESC")
	h.button(633,620,190,66,"最大","max","END")
	h.button(835,620,335,66,"支付 %d 分"%(n*B.PRICE),"confirm","ENTER",true)
