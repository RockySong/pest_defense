extends RefCounted
# Procedural meshes for the three additional species. Forward is local +Z.
const DARK=Color("231935")
const PLUM=Color("542759")
const CREAM=Color("ffd99d")
const FIRE=Color("ff5722")
const JADE=Color("5a8536")

static func moth(g):
	g.egg(Vector3.ZERO,Vector3(.68,.81,.91),PLUM,4,Basis.IDENTITY,14)
	for i in 6:
		var size=.52-.051*i
		g.egg(Vector3(0,-.13-i*.16,-.51-i*.226),Vector3(size,size,.45),PLUM if i%2 else DARK)
	g.egg(Vector3(0,.18,.64),Vector3(.59,.55,.54),Color("553456"))
	for i in 15:
		var a=Vector3.UP.rotated(Vector3.BACK,i*TAU/15.)
		g.tube(a*.36+Vector3.BACK*.41,a*(.81+i%3*.067)+Vector3.FORWARD*.055,.19,.0,CREAM if i%2 else Color("db895a"),0,6)
	for s in [-1,1]:
		g.egg(Vector3(.388*s,.25,.98),Vector3(.245,.32,.193),DARK)
		g.egg(Vector3(.41*s,.26,1.056),Vector3(.166,.226,.156),Color("57f6ea"),2)
		g.egg(Vector3(.42*s,.265,1.196),Vector3(.039,.15,.026),DARK)
		var root=Vector3(.21*s,.51,.86)
		var tip=Vector3(1.15*s,1.48,1.16)
		g.tube(root,tip,.063,.016,CREAM,4)
		for i in 9:
			var p=root.lerp(tip,.14+.09*i)
			var d=Vector3(.23*s,-.12,0)*sin((i+1)*PI/10.)
			g.tube(p,p+d,.041,.003,Color("fbab57"),4,5)
			g.tube(p,p-d,.041,.003,Color("fbab57"),4,5)
		g.tube(Vector3(.19*s,-.17,1.),Vector3(.055*s,-.46,1.43),.089,.0,CREAM,4)
	g.tube(Vector3.ZERO,Vector3(0,-.6,1.42),.093,.013,PLUM,4)

static func moth_wing(g,s):
	var outline=[Vector3(.0,.02,.0),Vector3(.81,1.05,-.21),Vector3(2.58,1.92,-.54),Vector3(3.59,1.95,-.83),Vector3(3.42,1.09,-.91),Vector3(3.16,.53,-.85),Vector3(2.59,.18,-.63),Vector3(2.93,-.26,-.73),Vector3(2.67,-.86,-.78),Vector3(2.19,-1.08,-.65),Vector3(2.37,-1.79,-1.03),Vector3(1.7,-1.27,-.63),Vector3(1.29,-1.48,-.68),Vector3(.73,-1.02,-.48),Vector3(.0,-.17,.0)]
	var root=Vector3(.57*s,.05,.0)
	for i in outline.size():
		var a=outline[i]*Vector3(s,1,1)
		var b=outline[(i+1)%outline.size()]*Vector3(s,1,1)
		var inner_a=root.lerp(a,.74)
		var inner_b=root.lerp(b,.74)
		var edge_a=root.lerp(a,.83)
		var edge_b=root.lerp(b,.83)
		g.tri(root,inner_a,inner_b,Color("9f4888") if i%2 else Color("754482"),0)
		g.quad(inner_a,inner_b,edge_b,edge_a,Color("ef9673") if i<7 else Color("61d6c0"),0)
		g.quad(edge_a,edge_b,b,a,DARK,4)
		g.rod(root,a,.023,PLUM,0,5)
		if i>0 and i<13:
			g.egg(root.lerp(a.lerp(b,.5),.91)+Vector3.BACK*.052,Vector3(.075,.066,.047),CREAM,2,Basis.IDENTITY,6)
	# Moon-shaped eye spots on the forewing and hindwing.
	for j in 2:
		var center=Vector3((2.18-.57*j)*s,.91-1.46*j,-.16)
		for k in 4:
			var size=[.576,.481,.374,.249][k]*(1.-.32*j)
			g.egg(center+Vector3.BACK*(.062*k),Vector3(size,size*.95,.091),[DARK,CREAM,Color("1f8c89"),DARK][k],0,Basis.IDENTITY,14)
		g.egg(center+Vector3(-.093*s,.056,.25),Vector3(.093,.108,.055),Color("86ffff"),2)
		
static func ant(g):
	var red=Color("883128")
	g.egg(Vector3(0,.0,.05),Vector3(.42,.47,.65),red)
	g.egg(Vector3(0,.08,.87),Vector3(.55,.47,.51),DARK)
	g.egg(Vector3(0,.06,-.61),Vector3(.3,.28,.41),DARK)
	g.egg(Vector3(0,.42,-1.22),Vector3(.774,.805,.965),FIRE,2,Basis.IDENTITY,12)
	for i in 4:
		var z=-.7-i*.334
		var r=[.648,.804,.815,.717][i]
		g.rod(Vector3(0,.42,z),Vector3(0,.42,z-.138),r,Color("522333"),4,12)
	for s in [-1,1]:
		g.egg(Vector3(.39*s,.19,1.155),Vector3(.174,.119,.155),FIRE,2)
		g.tube(Vector3(.314*s,-.11,1.16),Vector3(.49*s,-.22,1.63),.135,.077,red,4)
		g.tube(Vector3(.49*s,-.22,1.63),Vector3(.06*s,-.19,1.81),.091,.0,CREAM,4)
		g.rod(Vector3(.19*s,.38,.92),Vector3(.42*s,.79,1.29),.035,DARK)
		g.rod(Vector3(.42*s,.79,1.29),Vector3(.81*s,.65,1.69),.036,DARK)
		g.egg(Vector3(.81*s,.65,1.69),Vector3.ONE*.061,FIRE,2)

static func locust(g):
	g.egg(Vector3(0,.09,.08),Vector3(.521,.566,.857),JADE)
	g.tube(Vector3(0,.08,-.18),Vector3(0,.36,-2.18),.44,.095,Color("8cad31"),4,9)
	g.egg(Vector3(0,.22,.89),Vector3(.54,.632,.464),Color("a0bb37"),4,Basis.IDENTITY,12)
	for s in [-1,1]:
		g.egg(Vector3(.398*s,.478,1.066),Vector3(.233,.351,.22),Color("61331b"))
		g.egg(Vector3(.427*s,.49,1.14),Vector3(.185,.255,.176),Color("fdbb38"),2)
		g.egg(Vector3(.425*s,.49,1.302),Vector3(.048,.181,.038),DARK)
		g.tube(Vector3(.32*s,-.067,1.12),Vector3(.11*s,-.29,1.47),.151,.046,Color("6b411e"),4)
		g.tube(Vector3(.22*s,.63,.991),Vector3(.61*s,1.53,1.71),.047,.009,DARK,4)
		for j in 4:
			g.tube(Vector3(.34*s,.41,.23-j*.31),Vector3(.76*s,.54,-.14-j*.32),.108,.014,Color("d0d957"),4,6)

static func locust_wing(g,s):
	var a=Vector3.ZERO
	var b=Vector3(2.41*s,.21,-.46)
	var c=Vector3(1.95*s,.23,-1.11)
	var d=Vector3(.42*s,.11,-1.26)
	g.quad(a,b,c,d,Color(.74,.87,.49,.58),3)
	g.rod(a,b,.037,JADE,0)
	g.rod(b,c,.027,JADE,0)
	g.rod(c,d,.022,JADE,0)
	for j in 5:g.rod(a,d.lerp(c,j*.25),.014,JADE,0,5)

static func legs(g,s,is_moth,is_locust):
	for j in 3:
		var root=Vector3(.21*s,-.12,.51-j*.5)
		var knee=Vector3(s*(.94+.16*sin(j)),.24,.92-j*.95)
		var foot=Vector3(1.26*s,-.782,1.34-j*1.31)
		var size=.093
		if is_moth:
			knee.y=-.46
			foot=Vector3(.71*s,-1.11,.95-j)
		if is_locust and j==2:
			knee=Vector3(1.02*s,1.23,-1.96)
			foot=Vector3(1.26*s,-.81,-.89)
			size=.20
			for i in 6:
				var p=knee.lerp(foot,.11+i*.12)
				g.tube(p,p+Vector3(.11*s,.073,-.26),.053,.0,CREAM,0,4)
		g.tube(root,knee,size*1.4,size*.61,JADE if is_locust else DARK,4)
		g.egg(knee,Vector3.ONE*size*.88,CREAM if is_moth else Color("ac592a"))
		g.tube(knee,foot,size*.57,.031,Color("855126") if is_locust else DARK,4)
		g.tube(foot,foot+Vector3(-.14*s,-.028,.26),.055,.01,DARK,4)

