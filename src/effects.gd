extends Node3D
const F=preload("res://src/forge.gd")
const FIRE=Color("ff8925")
const LIME=Color("9aff37")
const ICE=Color("52efff")
const MAGIC=Color("e16bff")
var shapes={}
var live=[]
var lights=[]
var pool=[]
var sparks
var shards=[]
var shell_piece

func _ready():
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 1.0;
void fragment(){
	ALBEDO=tint.rgb * 4.3;
	ALPHA=fade;
}"""
	var orb=SphereMesh.new()
	orb.radius=1
	orb.height=2
	orb.rings=5
	orb.radial_segments=9
	var beam=CylinderMesh.new()
	beam.height=1
	beam.top_radius=1
	beam.bottom_radius=.57
	beam.radial_segments=5
	var ring=TorusMesh.new()
	ring.inner_radius=.971
	ring.outer_radius=1.
	ring.rings=42
	ring.ring_segments=5
	shapes={"orb":orb,"beam":beam,"ring":ring}
	for m in shapes.values(): m.material=mat
	# All fragments in a burst expand from a single mesh in the vertex shader.
	var g=F.new()
	for i in 43:
		var ray=Vector3(randf_range(-1,1),randf_range(-.64,1.24),randf_range(-1,1)).normalized()
		var center=ray*randf_range(.35,1.32)
		var e=ray.cross(Vector3.UP)*randf_range(.006,.023)
		g.tri(center+e,center-e,center+ray*randf_range(.06,.29),Color.WHITE)
	sparks=g.mesh()
	sparks.surface_set_material(0,mat)
	shapes["sparks"]=sparks
	# One mesh per expanding cloud, with crossed streaks visible from all angles.
	for j in 94:
		var y=1.-(2.*j+1.)/94.
		var radial=sqrt(1.-y*y)
		var a=j*2.39996323
		var dir=Vector3(cos(a)*radial,y,sin(a)*radial)
		var basis=F.along(dir)
		var tip=dir*(.82+.18*cos(j*3.7))
		var tail=tip*(.68+.18*sin(j*1.9))
		for edge in [basis.x,basis.z]:
			g.tri(tip+edge*.004,tip-edge*.004,tail,Color.WHITE)
	shapes["fragments"]=g.mesh()
	shapes["fragments"].surface_set_material(0,mat)
	var vapor=QuadMesh.new()
	var haze=ShaderMaterial.new()
	haze.shader=Shader.new()
	haze.shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
instance uniform float fade = 1.0;
instance uniform vec4 tint : source_color = vec4(1.);
void vertex(){
	MODELVIEW_MATRIX=mat4(vec4(length(MODEL_MATRIX[0].xyz),0.,0.,0.),vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
}
void fragment(){
	vec2 p=UV-.5;
	float r=length(p)*(1.+.09*sin(23.*p.x+TIME*2.)*cos(18.*p.y+TIME));
	ALBEDO=tint.rgb;
	ALPHA=(1.-smoothstep(.03,.49,r))*fade;
}"""
	vapor.material=haze
	shapes["mist"]=vapor
	g.egg(Vector3.ZERO,Vector3(.25,.12,.43),Color("301c29"),4,Basis.IDENTITY,5)
	g.tube(Vector3(0,.04,.22),Vector3(0,.085,.54),.095,0.,Color("ef823b"),4,5)
	shell_piece=g.mesh()
	for j in 10:
		var light=OmniLight3D.new()
		light.visible=false
		light.omni_attenuation=1.3
		add_child(light)
		lights.append(light)

func emit(which,p,col,dim,life,grow=0.,power=1.,drift=Vector3.ZERO,basis=Basis.IDENTITY):
	var n
	if pool.is_empty():
		n=MeshInstance3D.new()
		add_child(n)
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		n=pool.pop_back()
	n.mesh=shapes[which]
	n.visible=true
	n.transform=Transform3D(basis*Basis.from_scale(dim),p)
	n.set_instance_shader_parameter("tint",col)
	n.set_instance_shader_parameter("fade",power)
	live.append([n,0.,life,grow,power,drift,n.basis])

func scatter_shell(p,radius):
	for j in 7:
		if shards.size()>=84:break
		var node=F.place(self,shell_piece,p,false)
		var dir=Vector3.FORWARD.rotated(Vector3.UP,j*TAU/7.+randf()*.24)
		node.scale=Vector3.ONE*clampf(radius*randf_range(.52,.92),.45,1.66)
		var speed=dir*randf_range(2.4,6.6)+Vector3.UP*randf_range(1.6,7.6)
		shards.append([node,speed,dir,randf_range(.64,1.1)])

func tick(dt):
	for j in range(shards.size()-1,-1,-1):
		var piece=shards[j]
		piece[1].y-=19.2*dt
		piece[3]-=dt
		piece[0].position+=piece[1]*dt
		piece[0].rotate(piece[2],dt*9.74)
		if piece[3]<.31:piece[0].scale*=exp(-dt*8.7)
		if piece[3]<=0. or piece[0].position.y<-.25:
			piece[0].queue_free()
			shards.remove_at(j)
	for i in range(live.size()-1,-1,-1):
		var a=live[i]
		var n=a[0]
		a[1]+=dt
		var f=a[1]/a[2]
		if f>=1:
			n.visible=false
			pool.append(n)
			live[i]=live.back()
			live.pop_back()
			continue
		n.set_instance_shader_parameter("fade",a[4]*(1.-f))
		n.position+=a[5]*dt
		if a[3]!=0:
			n.basis=a[6].scaled(Vector3.ONE*(1.+a[3]*f*(2.-f)))
	for l in lights:
		if l.visible:
			l.light_energy=maxf(0,l.light_energy-dt*48.)
			l.visible=l.light_energy>0.

func flash(p,c,radius,energy):
	# Reserve the brightest blasts when a volley fills the pool.
	var light=lights[0]
	for l in lights:
		if not l.visible:
			light=l
			break
		if l.light_energy<light.light_energy:light=l
	if light.visible and light.light_energy>energy:return
	light.position=p
	light.light_color=c
	light.omni_range=radius
	light.light_energy=energy
	light.visible=true

func beam(a,b,c,w=.027,duration=.09,power=1.):
	if a.distance_squared_to(b)<.0001:return
	emit("beam",(a+b)*.5,c,Vector3(w,a.distance_to(b),w),duration,0.,power,Vector3.ZERO,F.along(b-a))

func impact(p,c,sz=1.):
	emit("sparks",p,c,Vector3.ONE*sz*.11,.255,7.2,.99,Vector3.UP*.46,Basis(Vector3.UP,randf()*TAU))
	emit("orb",p,c,Vector3.ONE*sz*.18,.12,1.45,.92)

func fragment_cloud(p,r,life,manual):
	var glow=1. if manual else .48
	flash(p+Vector3.UP*.45,Color("ffba58"),r*1.8,7.6*glow)
	var angle=fposmod(p.x*1.7+p.y*2.6+p.z,TAU)
	emit("fragments",p,Color("ffae27"),Vector3.ONE*r*.1,life,9.,glow,Vector3.ZERO,Basis(Vector3.UP,angle))
	emit("orb",p,Color("ffdc7c"),Vector3.ONE*.14,.105,1.5,glow)
	emit("sparks",p,Color("ff812b"),Vector3.ONE*.21,.31,6.,glow,Vector3.DOWN*1.6)

func burst(p,c,sz):
	impact(p,Color("ffe087") if c==FIRE else c,sz*1.31)
	emit("ring",p,c,Vector3.ONE*sz*.33,.49,2.61,.86)
	emit("orb",p,c,Vector3.ONE*sz*.22,.29,1.59,.52,Vector3.UP*sz*.28)
	for i in 6:
		var d=Vector3(sin(i*1.05),randf_range(-.21,1.2),cos(i*1.05))
		emit("orb",p+d*sz*.15,c,Vector3.ONE*randf_range(.09,.225)*sz,randf_range(.21,.47),.74,.39,d*sz*.78)
	flash(p+Vector3.UP*clampf(sz*.4,.55,2.),c,clampf(sz*3.9,5.,32.),clampf(5.+sz*2.6,6.,18.))

func circle(p,c,r,t):
	emit("ring",p,c,Vector3.ONE*r,t,0.,.79)
	emit("ring",p,c,Vector3.ONE*r*.16,t,5.2,1.)
	for i in 12:
		var b=p+Vector3.FORWARD.rotated(Vector3.UP,i*TAU/12.)*r
		beam(b,b+Vector3.UP*1.24,c,.045,t)
	
func mist(p,size):
	for i in 4:
		var a=i*TAU/4.+p.z
		var d=Vector3(cos(a),sin(a),0.)
		emit("mist",p+d*.47*size,Color("aa93da") if i%2 else Color("71f6ef"),Vector3.ONE*size*1.22,.79,1.3,.34,d*size*.85+Vector3.UP*.38)

func reset():
	for piece in shards:piece[0].queue_free()
	shards.clear()
	for a in live:
		a[0].visible=false
		pool.append(a[0])
	live.clear()
	for l in lights: l.visible=false
