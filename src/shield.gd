extends RefCounted
const Arc=preload("res://src/flight.gd")
const F=preload("res://src/forge.gd")
const COLOR=Color("ffd272")
const CAPACITY=180.
const LIFETIME=12.
var hp=0.
var time_left=0.
var ripple=0.
var panel
static var lattice

func clear():
	hp=0.
	time_left=0.
	ripple=0.
	if is_instance_valid(panel):panel.free()
	panel=null

func deploy(g):
	hp=CAPACITY
	time_left=LIFETIME
	ripple=.31
	if not is_instance_valid(panel):
		if not lattice:lattice=build_lattice()
		panel=F.place(g,lattice,Vector3(0,4.,-5.4),false)
	g.fx.circle(Vector3(0,1.,-5.),COLOR,9.,.65)
	g.sound("charm",-10.,.82)
	g.notice("镜甲护盾展开    /    180 点    ·    12 秒",1.45)

func build_lattice():
	var mesh=F.new()
	for i in range(-9,10):
		for j in range(-3,4):
			var center=Vector3(1.41*i,1.63*(j+.5*(i&1)),.028*i*i)
			for side in 6:
				var a=Vector3.RIGHT.rotated(Vector3.BACK,side*TAU/6.)*.926
				var b=Vector3.RIGHT.rotated(Vector3.BACK,(side+1)*TAU/6.)*.926
				mesh.tri(center+a*.978,center+a,center+b,Color(COLOR,.22),F.MEMBRANE)
				mesh.tri(center+a*.978,center+b,center+b*.978,Color(COLOR,.22),F.MEMBRANE)
	return mesh.mesh()

func tick(dt):
	if time_left<=0.:return
	time_left=maxf(0.,time_left-dt)
	ripple=maxf(0.,ripple-dt)
	if panel:panel.transparency=.89-ripple*2.
	if time_left<=0.:clear()

# Called exactly once, after manual interceptions, before applying an enemy hit.
func block(g,f):
	if hp<=0. or time_left<=0.:return false
	match f.kind:
		Arc.MIST,Arc.SLIME,Arc.WEB:
			if f.kind==Arc.SLIME and f.tower_id==2:return false
			if hp<30.:return false
			hp-=30.
		Arc.ACID,Arc.VENOM,Arc.SPINE,Arc.GUIDED:
			var absorbed=minf(hp,f.power)
			hp-=absorbed
			f.power-=absorbed
		_:return false
	ripple=.29
	var p=f.position
	p.z=-5.
	g.fx.impact(p,COLOR,1.1)
	for j in 6:
		var d=Vector3.RIGHT.rotated(Vector3.BACK,j*TAU/6.)
		g.fx.beam(p+d,p+d.rotated(Vector3.BACK,TAU/6.),COLOR,.035,.27,.6)
	if hp<=0.:
		g.fx.burst(p,COLOR,2.7)
		clear()
	return f.power<=0.
