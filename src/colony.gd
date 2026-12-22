extends RefCounted
const F=preload("res://src/forge.gd")
# Procedural pest meshes. Forward is local +Z.
const DARK=Color("231935")
const PLUM=Color("542759")
const CREAM=Color("ffd99d")
const FIRE=Color("ff5722")
const ANT_ABDOMEN=Vector3(0,.42,-1.22)
const JADE=Color("5a8536")
const VENOM=Color("baff38")
const CHITIN=Color("40306b")
const TAIL_PATH=[Vector3.ZERO,Vector3(0,.3,-.71),Vector3(0,.86,-1.13),Vector3(0,1.63,-1.22),Vector3(0,2.29,-.85),Vector3(0,2.75,-.18),Vector3(0,2.82,.6),Vector3(0,2.53,1.34)]
const STING=Vector3(0,1.75,1.95)

const UMBER=Color("391722")
const COPPER=Color("af4821")
const HONEY=Color("ffac45")

static func roach(g):
	# A flattened abdomen with exposed ventral plates when it rolls over.
	g.egg(Vector3(0,0,-.23),Vector3(.79,.4,1.39),UMBER,4,Basis.IDENTITY,18)
	for j in 8:
		var z=.58-.265*j
		var w=.76*sqrt(1.-pow((z+.23)/1.46,2.))
		g.egg(Vector3(0,-.13,z),Vector3(w,.41*w,.19),COPPER if j%2 else Color("e78336"),4,Basis.IDENTITY,12)
		g.egg(Vector3(0,-.16-.38*w,z),Vector3(.14,.036,.07),UMBER)
	g.egg(Vector3(0,.01,1.11),Vector3(.51,.38,.47),UMBER,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,.21,.79),Vector3(.74,.31,.65),HONEY,4,Basis.IDENTITY,18)
	g.egg(Vector3(0,.26,.78),Vector3(.68,.32,.57),Color("572330"),4,Basis.IDENTITY,18)
	for s in [-1,1]:
		# Paired lacquered forewings with raised veins and a bright collar.
		var rot=Basis(Vector3.RIGHT,-.115)*Basis(Vector3.BACK,-s*.29)
		g.egg(Vector3(.36*s,.25,-.48),Vector3(.405,.19,1.19),Color("812923"),4,rot,18)
		for i in 4:
			var rib=Vector3.ZERO
			for j in 9:
				var z=.75-j*.2
				var x=(i-1.5)*.52*sqrt(1.-z*z)
				var y=sqrt(maxf(0.,1.-z*z-x*x))
				var point=Vector3(.36*s,.25,-.48)+rot*Vector3(.405*x*s,.19*y,1.19*z)
				if j>0:g.rod(rib,point,.014,COPPER,4,5)
				rib=point
		g.egg(Vector3(s*.24,.545,.8),Vector3(.077,.04,.325),HONEY,4,Basis(Vector3.UP,s*.16))
		g.tube(Vector3(.32*s,0,-1.34),Vector3(.57*s,.17,-1.91),.115,.004,UMBER,4)
		g.egg(Vector3(.36*s,.11,1.39),Vector3(.19,.16,.155),DARK)
		g.egg(Vector3(.37*s,.135,1.48),Vector3(.145,.119,.108),Color("ff3514"),2)
		var fang=Vector3(.37*s,-.29,1.72)
		g.tube(Vector3(.29*s,-.09,1.32),fang,.17,.085,COPPER,4)
		g.tube(fang,Vector3(.08*s,-.19,1.87),.091,.003,CREAM,4)

static func roach_feeler(g,s):
	var a=Vector3.ZERO
	for j in 12:
		var u=(j+1)/12.
		var b=Vector3(s*(1.32*u+.14*sin(u*PI)),1.03*sin(2.48*u),1.42*u)
		g.tube(a,b,.049-.028*u,.044-.029*u,HONEY if j%3==0 else UMBER,4,6)
		a=b

static func roach_leg(g,i):
	var s=1 if i%2 else -1
	var row=floori(i/2.)
	var a=Vector3(.41*s,-.18,.6-.56*row)
	var knee=Vector3(s*(1.05+.1*row),.08,.82-.86*row)
	var foot=Vector3(s*(1.2+.19*row),-.56,1.35-1.48*row)
	g.tube(a,knee,.16,.105,COPPER,4)
	g.egg(knee,Vector3.ONE*.12,HONEY)
	g.tube(knee,foot,.094,.042,UMBER,4)
	for j in 4:
		var p=knee.lerp(foot,.18+j*.18)
		g.tube(p,p+Vector3(.17*s,.04,-.13),.043,.002,COPPER,4,5)
	g.tube(foot,foot+Vector3(.17*s,-.035,.14-.19*row),.049,.004,CREAM,4)

static func aphid(g):
	var pear=Color("91ca42")
	var leaf=Color("34714e")
	g.egg(Vector3(0,.19,-.5),Vector3(.95,.89,1.21),pear)
	g.egg(Vector3(0,.06,.46),Vector3(.67,.59,.65),leaf)
	g.egg(Vector3(0,.11,1.),Vector3(.57,.49,.44),pear)
	for s in [-1,1]:
		g.egg(Vector3(s*.41,.21,1.23),Vector3(.21,.24,.16),DARK)
		g.egg(Vector3(s*.45,.26,1.34),Vector3.ONE*.082,VENOM,2)
		g.tube(Vector3(s*.21,.37,1.17),Vector3(s*.68,.96,1.52),.064,.021,leaf,4)
		var tip=Vector3(s*.68,1.16,-1.12)
		g.tube(Vector3(s*.42,.59,-.71),tip,.172,.102,leaf,4)
		g.egg(tip,Vector3.ONE*.15,VENOM,2)
		for j in 3:
			g.egg(Vector3(s*.76,.56,-.14-.39*j),Vector3(.118,.15,.13),leaf)
	g.egg(Vector3(0,-.17,1.37),Vector3(.17,.23,.16),VENOM,2)

static func midge(g):
	g.egg(Vector3.ZERO,Vector3(.58,.61,.78),DARK)
	g.egg(Vector3(0,.08,.76),Vector3(.52,.45,.54),Color("26192a"))
	g.egg(Vector3(0,-.22,-1.03),Vector3(.55,.54,.92),Color("ff2857"),2)
	for i in 3:
		g.rod(Vector3(0,-.22,-.64-i*.4),Vector3(0,-.22,-.77-i*.4),.55-i*.031,DARK,4)
	for s in [-1,1]:
		g.egg(Vector3(.34*s,.14,1.04),Vector3(.24,.32,.21),Color("ff2055"),2)
		g.tube(Vector3(.14*s,.26,1.),Vector3(.7*s,.91,1.5),.055,.01,CREAM,4)
	g.tube(Vector3(0,-.06,1.09),Vector3(0,-.46,2.47),.13,.008,CREAM,4)

static func killer_bee(g):
	var amber=Color("ff9e17")
	g.egg(Vector3.ZERO,Vector3(.86,.83,1.1),DARK,4,Basis.IDENTITY,14)
	g.egg(Vector3(0,.05,.96),Vector3(.83,.69,.66),amber)
	for j in 7:
		var u=j/6.
		var w=.46+.37*sin(PI*u)-.19*u
		g.egg(Vector3(0,-.15-.7*u*u,-.91-j*.31),Vector3(w,w,.47),amber if j%2 else DARK,4)
	g.tube(Vector3(0,-.85,-2.77),Vector3(0,-1.34,-3.96),.22,.004,Color("fc52ff"),2)
	for s in [-1,1]:
		for j in 4:
			var p=Vector3(.48*s,.55-.09*j,.38-.34*j)
			g.tube(p,p+Vector3(s*(.51+.09*j),.73,-.61),.25,.008,amber,4)
		g.egg(Vector3(.52*s,.11,1.32),Vector3(.34,.47,.26),DARK,4,Basis(Vector3.BACK,.34*s))
		g.egg(Vector3(.54*s,.14,1.47),Vector3(.24,.35,.17),Color("ff296e"),2,Basis(Vector3.BACK,.34*s))
		g.tube(Vector3(.17*s,.4,1.39),Vector3(.75*s,1.07,1.74),.088,.016,DARK,4)
		g.tube(Vector3(.46*s,-.27,1.19),Vector3(.57*s,-.68,1.83),.24,.15,DARK,4)
		g.tube(Vector3(.57*s,-.68,1.83),Vector3(.05*s,-.49,2.18),.16,.0,CREAM,4)

static func scorpion(g):
	g.egg(Vector3.ZERO,Vector3(1.03,.6,1.44),DARK)
	for i in 6:
		var w=.91-.058*i
		g.egg(Vector3(0,.13,.58-.38*i),Vector3(w,.5,.47),CHITIN if i%2 else Color("624694"))
		g.egg(Vector3(0,.61,.56-.38*i),Vector3(.19,.06,.11),VENOM,2)
	for s in [-1,1]:
		for i in 3:
			g.egg(Vector3((.21+.17*i)*s,.32,1.17-.1*i),Vector3.ONE*.128,VENOM,2)
		g.tube(Vector3(.42*s,0,.59),Vector3(1.45*s,.12,1.27),.25,.17,CHITIN,4)
		g.egg(Vector3(1.48*s,.13,1.67),Vector3(.53,.35,.7),CHITIN)
		for j in [-1,1]:
			var p=Vector3(s*(1.46+.39*j),.13,2.23)
			g.tube(Vector3(1.48*s,.13,1.65),p,.28,.19,CHITIN,4)
			g.tube(p,Vector3(s*(1.22+.075*j),.09,2.86),.2,.009,CREAM,4)

static func scorpion_tail(g):
	for i in range(1,TAIL_PATH.size()):
		var a=TAIL_PATH[i-1]
		var b=TAIL_PATH[i]
		var r=.41-.022*i
		g.tube(a,b,r,r*.77,CHITIN,4,9)
		g.egg(b,Vector3.ONE*r*.89,DARK)
		g.rod(a.lerp(b,.58),a.lerp(b,.66),r*.91,VENOM,2)
	g.egg(TAIL_PATH.back(),Vector3(.37,.39,.48),VENOM,2)
	g.tube(TAIL_PATH.back(),STING,.235,.006,CREAM,4)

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
		
static func bottle_fly(g):
	var ink=Color("102234")
	var teal=Color("079d86")
	var jade=Color("16d598")
	# Broad overlapping plates, with a blue-green edge along the back.
	for i in 3:
		var r=[.73,.72,.61][i]
		g.egg(Vector3(0,.065,-.64-.36*i),Vector3(r,r*.91,.58),[jade,teal,Color("088a87")][i],4,Basis.IDENTITY,18)
	g.egg(Vector3(0,.09,.11),Vector3(.74,.73,.84),teal,4,Basis.IDENTITY,18)
	g.egg(Vector3(0,.06,.98),Vector3(.77,.62,.53),ink,4,Basis.IDENTITY,16)
	g.egg(Vector3(0,.02,1.32),Vector3(.28,.44,.21),Color("74b9a6"))
	# Short sponging mouthparts and an acid droplet.
	g.tube(Vector3(0,-.26,1.29),Vector3(0,-.67,1.53),.16,.086,ink,4)
	g.egg(Vector3(0,-.67,1.53),Vector3(.154,.093,.118),Color("245352"))
	g.egg(Vector3(0,-.76,1.55),Vector3(.076,.105,.076),VENOM,2)
	for s in [-1,1]:
		g.egg(Vector3(.32*s,.63,.07),Vector3(.19,.146,.51),jade,4,Basis(Vector3.UP,.21*s))
		for j in 5:
			var root=Vector3(.51*s,.53,.35-j*.19)
			g.tube(root,root+Vector3(.15*s,.19,-.14),.032,0.,ink,4,5)
		var eye=Vector3(.445*s,.123,1.235)
		var tilt=Basis(Vector3.UP,s*.51)*Basis(Vector3.BACK,-s*.17)
		g.egg(eye,Vector3(.445,.569,.354),Color("530d2a"),4,tilt,18)
		compound_eye(g,eye+tilt.z*.055,tilt)
		var tip=Vector3(.105*s,.17,1.54)
		g.rod(Vector3(.08*s,.18,1.4),tip,.042,ink,4,6)
		g.egg(tip,Vector3(.066,.109,.068),ink)
		g.tube(tip,tip+Vector3(.13*s,.29,.065),.023,0.,ink,4,5)

static func compound_eye(g,center,tilt):
	# Stagger the latitude rings so the highlights break across tiny facets.
	var prev=[]
	for j in 13:
		var row=[]
		var lat=lerpf(-PI*.5,PI*.5,j/12.)
		for i in 24:
			var a=TAU*(i+.5*(j%2))/24.
			row.append(center+tilt*Vector3(.44*cos(lat)*sin(a),.55*sin(lat),.35*cos(lat)*cos(a)))
		if j>0:
			for i in 24:
				var k=(i+1)%24
				var red=Color("c70824").lerp(Color("ff3928"),.04*j+.23*(1.+sin(i*9.+j*4.)))
				if j>1:g.tri(prev[i],row[i if j%2 else k],prev[k],red,4)
				if j<12:g.tri(prev[k if j%2 else i],row[i],row[k],red.darkened(.07),4)
		prev=row
	g.egg(center+tilt*Vector3(-.095,.248,.304),Vector3(.055,.072,.026),Color("ffb8a1"),2,tilt)

static func bottle_wing(g,s):
	var edge=Color("26525a")
	var rim=[Vector3.ZERO,Vector3(.93*s,.14,.02),Vector3(1.96*s,.27,-.44),
		Vector3(2.29*s,.31,-.82),Vector3(2.27*s,.29,-1.14),Vector3(1.98*s,.23,-1.4),
		Vector3(1.46*s,.16,-1.47),Vector3(.74*s,.07,-1.22),Vector3(.21*s,.02,-.63)]
	var hub=Vector3(1.12*s,.16,-.66)
	for i in rim.size():
		var a=rim[i]
		var b=rim[(i+1)%rim.size()]
		g.tri(hub,a,b,Color(.61,.95,1.,.39 if i<4 else .27),3)
		g.rod(a,b,.022 if i<3 else .012,edge,1,5)
		if i in [0,2,4,6,7]:g.rod(a,hub,.011,edge,1,5)
	g.rod(rim[0],rim[2],.013,edge,1,5)

static func ant(g):
	var red=Color("883128")
	g.egg(Vector3(0,.0,.05),Vector3(.42,.47,.65),red)
	g.egg(Vector3(0,.08,.87),Vector3(.55,.47,.51),DARK)
	g.egg(Vector3(0,.06,-.61),Vector3(.3,.28,.41),DARK)
	g.egg(ANT_ABDOMEN,Vector3(.774,.805,.965),Color("ff6310"),F.LANTERN,Basis.IDENTITY,16)
	for i in 4:
		var z=-.7-i*.334
		var r=[.76,.84,.84,.74][i]
		g.rod(Vector3(0,.42,z),Vector3(0,.42,z-.124),r,Color("522333"),4,16)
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

