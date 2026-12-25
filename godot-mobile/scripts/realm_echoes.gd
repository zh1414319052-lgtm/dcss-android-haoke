extends RefCounted
# Brief local responses to crossing a patch of visible open paving. They are
# neither monsters nor items and are never part of a hit test or a save.
const Sculptures=preload("res://assets/moonvault/marginalia.glb")
const SculpturesBeyond=preload("res://assets/moonvault/marginalia_beyond.glb")
const Bodies=preload("res://shaders/kinetic_relief.gdshader")
const Light=preload("res://shaders/paving_wake.gdshader")
const Names:=["Remex","Bellflower","Clinker","Selene","Kohaku","Escapement",
	"AnvilSpark","FrostBloom","AcidPearl","VoidPrism"]
const Count:=[5,6,13,4,2,3,9,5,7,5]
const Spans:=[1.961,2.384,1.325,2.412,2.846,1.927,1.45,2.35,1.85,2.20]
const Hue:=[Color("ffca86"),Color("37ffb1"),Color("ff5b18"),Color("84a2ff"),Color("48cef0"),Color("f4b956"),
	Color("ff8630"),Color("74e2ff"),Color("82ff48"),Color("c484ff")]
var w:Node
var _mesh:Array[MultiMeshInstance3D]=[]
var _wake:MultiMeshInstance3D
var _visit:Dictionary={}
var _last_at:=-99.
var _previous:=-1
var _index:=0
var _play:=-1
var _progress:=.0
var _center:=Vector3.ZERO
var _ahead:=Vector3.ZERO
var _across:=Vector3.ZERO
var _salt:=0
var _dim:=1.
var _rest:=0
var _count:=0

func _add(parent:Node,model:Mesh,title:String,capacity:int,i:int)->MultiMeshInstance3D:
	var layer:=MultiMeshInstance3D.new()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=model
	batch.instance_count=capacity
	for j in capacity:batch.set_instance_color(j,Color.WHITE)
	batch.visible_instance_count=0
	layer.multimesh=batch
	var paint:=ShaderMaterial.new()
	paint.shader=Light if i<0 else Bodies
	if i>=0:paint.set_shader_parameter("region",i)
	layer.material_override=paint
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.name=title
	layer.hide()
	parent.add_child(layer)
	return layer

func setup(v:Node)->void:
	w=v.world
	var root:Node=Sculptures.instantiate()
	var beyond:Node=SculpturesBeyond.instantiate()
	for i in 10:
		var source:MeshInstance3D=(root if i<6 else beyond).find_child(Names[i],true,false)
		_mesh.append(_add(v,source.mesh,Names[i],Count[i],i))
	root.free()
	beyond.free()
	_wake=_add(v,_footprint(),"FloorReflections",13,-1)

# Local x/z coordinates supply the mask. Limit even the underlying geometry
# to the swept circle on GLES, including an oblique view of a distant ripple.
func _footprint()->ArrayMesh:
	var points:=PackedVector3Array([Vector3.ZERO])
	var indices:=PackedInt32Array()
	const rays:=32
	for i in rays:
		var direction:=Vector2.from_angle(TAU*float(i)/float(rays))*.5
		points.append(Vector3(direction.x,0.,direction.y))
		indices.append(0)
		indices.append(i+1)
		indices.append((i+1)%rays+1)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_INDEX]=indices
	var disk:=ArrayMesh.new()
	disk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return disk

func _stop()->void:
	if _play<0:return
	_mesh[_play].hide()
	_wake.hide()
	_play=-1

func reset()->void:
	_stop()
	_visit.clear()
	_last_at=-99.
	_previous=-1
	_index=0
	_count=0
	_rest=0

func _alerted()->bool:
	if w.hero_dead or w.hero_can_fly or w.is_first_person() or w.is_top_down():return true
	if w._hero_atk_active or not w._active_bolts.is_empty():return true
	for id in w._monsters:
		var md:Dictionary=w._monsters[id]
		if md.get("is_plant",false) or int(md.att)!=0 or w._dying_monsters.has(id) or w._missing_monsters.has(id):continue
		if int(w.cells.get(md.grid,{}).get("hv",0))==2:return true
	return false

func _paving(tile:Vector2i,leaving:=false)->bool:
	var cell:Dictionary=w.cells.get(tile,{})
	if int(cell.get("hv",0))!=2:return false
	var feature:=str(cell.get("hf",""))
	if feature!="floor" and not (leaving and feature in ["stairs_up","escape_up","portal_up"]):return false
	return not cell.get("hi") is Dictionary and not cell.get("hm") is Dictionary and not cell.get("hc") is Dictionary

func _clearance(pos:Vector3,radius:float)->float:
	# Fade a moving detail before its extremities reach the seal, an item
	# or a limit of the visible floor. Never query beyond the local survey.
	var grid:Vector2i=w.world_to_grid(pos)
	if not _paving(grid):return .0
	var rel:=Vector2(pos.x,pos.z)-Vector2(grid)*1.8
	var dist:=Vector2(.9,.9)-rel.abs()
	var east:=Vector2i.RIGHT if rel.x>0. else Vector2i.LEFT
	var south:=Vector2i.DOWN if rel.y>0. else Vector2i.UP
	var safe:=radius
	if dist.x<safe and not _paving(grid+east):safe=dist.x
	if dist.y<safe and not _paving(grid+south):safe=dist.y
	if dist.length_squared()<safe*safe and not _paving(grid+east+south):safe=dist.length()
	return smoothstep(.0,radius,safe)

func cross_into(previous:Vector2i,tile:Vector2i,style:int)->void:
	_index+=1
	if _play>=0 or _alerted() or _visit.has(tile):return
	if not _paving(tile) or not _paving(previous,true):return
	var clock:float=w._time_s
	var first:=style!=_previous
	if clock-_last_at<(3.2 if first else 8.5) or (_index<_rest and not first):return
	_salt=posmod((tile.x+14)*1375+(tile.y+7)*4583+37*w.current_depth,1199)
	_last_at=clock
	_rest=_index+9+_salt%6
	_visit[tile]=true
	_visit[previous]=true
	_count+=1
	_play=style
	_previous=style
	_progress=.0
	_dim=1.
	_ahead=Vector3(tile.x-previous.x,.0,tile.y-previous.y).normalized()
	_across=Vector3(_ahead.z,.0,-_ahead.x)
	_center=w.grid_to_world(tile.x,tile.y)-_ahead*(.676 if _paving(previous) else -.368)
	_center.y=.0
	var limits:=AABB(_center-Vector3(3.6,1.,3.6),Vector3(7.2,5.,7.2))
	_mesh[_play].custom_aabb=limits
	_wake.custom_aabb=limits
	_wake.material_override.set_shader_parameter("region",style)

func tick(dt:float,reduced:bool)->void:
	if _play<0:return
	if reduced or w.hero_dead or w.is_top_down() or w.is_first_person():
		_stop()
		return
	_progress+=dt/Spans[_play]
	if _dim<.999 or _alerted():_dim-=dt*9.
	if _progress>=1. or _dim<=.02:
		_stop()
		return
	var batch:MultiMesh=_mesh[_play].multimesh
	var floor0:MultiMesh=_wake.multimesh
	var num:=0
	for i in Count[_play]:
		var seed:=float(posmod(i*113+_salt,311))/311.
		var offset:float=[i*.041,i*.044,i*.012,i*.047,i*.071,i*.042,i*.018,i*.048,i*.028,i*.046][_play]
		var t:=(_progress-offset)/(1.-offset)
		if t<=0. or t>=1.:continue
		var u:=1.-(1.-t)*(1.-t)
		var phase:=TAU*(t*.754+seed)
		var side:=1. if i%2==0 else -1.
		var local:=Vector3.ZERO
		var a:=.0
		var pitch:=.0
		var bank:=.0
		var size:=1.
		var alpha:=smoothstep(.0,.173,t)*(1.-smoothstep(.644,.997,t))*_dim
		var span:=.916
		var shine:=.53
		match _play:
			0:
				local.x=side*(.251+.955*u)+.227*sin(phase)
				local.y=.091+(.512+seed*.46)*sin(t*PI)+.197*t
				local.z=(seed-.5)*1.8+.328*u
				pitch=.624*sin(phase)+.567
				bank=side*phase*.62
				a=phase+side*1.36
				size=.605+.319*seed
			1:
				local=Vector3(side*(.638+.51*seed),.042,((i>>1)-1)*.47+.26*seed)
				a=seed*TAU
				size=(.626+.445*seed)*sqrt(alpha)
				span=1.23
				shine=.84
			2:
				var p:=t*1.369
				var h:=4.*p*(1.-p) if p<1. else .127*sin((p-1.)*8.514)
				local=Vector3(side*(.36+.8*u)+.291*cos(seed*TAU),.083+h*(.297+.659*seed),.167+(seed-.5)*1.82*u)
				a=t*8.58
				bank=t*9.7*side
				size=.302+.487*seed
				span=.563
				shine=.88*(1.-t*.81)
			3:
				local=Vector3(side*(.757+.435*sin(phase)),.2+1.189*t+.238*seed+.159*cos(phase*1.59),.45*cos(phase)+t*.923-.31)
				a=side*(-.61+1.071*cos(phase))
				pitch=-.61+.24*sin(phase*1.95)
				bank=side*.393*sin(phase)
				size=.744+seed*.423
				shine=.42
			4:
				# Counter-swimming silver and gold fish trace opposite arcs.
				var theta:=t*4.57-.316+float(i)*PI
				local=Vector3(1.096*cos(theta),.156+.072*sin(t*TAU-i*.724),.883*sin(theta)+.77*t-.28)
				a=atan2(-1.096*sin(theta),.883*cos(theta)+.17)
				pitch=-.163*cos(t*TAU-i*.714)
				bank=.103+.189*sin(phase)
				size=1.198 if i==0 else .928
				seed=.087 if i==0 else .842
				span=1.608*size
				shine=.946
				alpha*=.86
			5:
				var axis:=1. if _salt%2==1 else -1.
				local=Vector3([.796,1.09,1.323][i]*axis,.043,[-.12,.558,-.633][i])
				a=[1.51,-2.13,-2.39][i]*smoothstep(.035,.84,t)+float(i)*.196
				size=[1.069,.764,.704][i]
				span=1.475*size
				shine=.815
				alpha*=.784
			6:
				# War-Forge bouncing incandescent anvil sparks
				var p6:=t*1.45
				var h6:=4.*p6*(1.-p6) if p6<1. else .16*absf(sin((p6-1.)*7.5))
				local=Vector3(side*(.32+.88*u)+.24*cos(seed*TAU),.06+h6*(.38+.58*seed),.14+(seed-.5)*1.7*u)
				a=t*9.2
				bank=t*8.4*side
				size=.46+.44*seed
				span=.58
				shine=.92*(1.-t*.72)
			7:
				# Glacial Cathedral frost blooms crystallizing along trail
				local=Vector3(side*(.58+.52*seed),.032,((i>>1)-1)*.48+.24*seed)
				a=seed*TAU+t*.65*side
				size=(.72+.40*seed)*sqrt(alpha)
				span=1.18
				shine=.88
			8:
				# Living Slime bouncing translucent acid pearls
				var hop:=absf(sin(t*PI*2.2+seed*3.14))
				local=Vector3(side*(.38+.74*u)+.20*sin(phase),.05+hop*(.32+.28*seed),(seed-.5)*1.5+.34*u)
				a=phase
				size=(.62+.42*seed)*(1.-.18*t)
				span=.78
				shine=.84
			9:
				# Zot Sanctum levitating spinning void prisms
				var th9:=t*3.8+seed*TAU
				local=Vector3(side*(.52+.56*u)+.24*cos(th9),.18+.72*sin(t*PI)+.22*seed,.48*sin(th9)+.30*u)
				a=t*5.4*side+seed*TAU
				pitch=.35*sin(phase)
				size=.76+.38*seed
				span=1.08
				shine=.94
		var pos:=_center+_across*local.x+_ahead*local.z+Vector3.UP*local.y
		var reach:float=[.362,.36,.106,.257,.584,.453,.14,.38,.22,.34][_play]
		var clear0:=_clearance(pos,maxf(reach*size,span*.382))
		if clear0<=.041:continue
		var scale0:=sqrt(clear0)
		size*=scale0
		span*=scale0
		alpha*=clear0
		var basis:=Basis(Vector3.UP,atan2(_ahead.x,_ahead.z)+a)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,bank)
		var info:=Color(t,seed,alpha,t)
		batch.set_instance_transform(num,Transform3D(basis.scaled(Vector3.ONE*size),pos))
		batch.set_instance_custom_data(num,info)
		var footprint:=pos
		footprint.y=.035
		var stamp:=Basis(Vector3.UP,atan2(_ahead.x,_ahead.z)+a)
		floor0.set_instance_transform(num,Transform3D(stamp.scaled(Vector3.ONE*span),footprint))
		floor0.set_instance_color(num,Hue[_play])
		info.b*=shine
		floor0.set_instance_custom_data(num,info)
		num+=1
	batch.visible_instance_count=num
	floor0.visible_instance_count=num
	_mesh[_play].visible=num>0
	_wake.visible=num>0
