extends MeshInstance3D
## A fluted, embroidered mantle. The clasp follows the neck, the hem trails
## the body's acceleration. No collision bodies or movement commands.
const TEXTILE:=preload("res://shaders/moon_mantle.gdshader")
const WIDTH:=32
const LENGTH:=24
var _game:Node3D
var _revision:=-1
var _valid:=false
var _pose_valid:=false
var _fabric:ShaderMaterial
var _where:=Vector3.ZERO
var _pull:=Vector3.ZERO
var _velocity:=Vector3.ZERO
var _speed:=0.
var _last_angle:=0.
var _air:float=0.
func install(world:Node3D)->void:
	name="TrailMantle"
	_game=world
	_game._hero_root.add_child(self)
	_fabric=ShaderMaterial.new()
	_fabric.shader=TEXTILE
	material_override=_fabric
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(Vector3(-1.52,-1.41,-1.94),Vector3(3.,2.,2.5))
	hide()

func _dress()->void:
	var fit=_game._wardrobe
	_revision=fit.revision
	_valid=false
	_pose_valid=false
	if not fit.cape_on or fit._back==null:return
	var back:Mesh=fit._back
	var who:String=fit.variant
	var k:=float(back.get_meta("sc"))
	var half:=float(back.get_meta("half"))
	var shoulder:=float(back.get_meta("raise_y"))
	var depth:=float(back.get_meta("back"))
	var seam:=float(back.get_meta("seam_z"))
	var waist:=float(back.get_meta("drop"))
	var fan:=float(back.get_meta("chest"))
	var height:=float(back.get_meta("hip_y"))+waist
	var length:=height-.164*k
	if who=="drac":length=waist-.022*k
	var q:Array=back.get_meta("quiver_origin")
	var buckle:=maxf(waist+.052*k,shoulder-float(q[1])+.393*float(back.get_meta("quiver_scale")))
	var silk:=Color(fit.HUES.get(who,"216287"))
	if fit.rare(4):silk=silk.lightened(.14)
	_fabric.set_shader_parameter("silk",silk)
	_fabric.set_shader_parameter("lining",silk.darkened(.49))
	_fabric.set_shader_parameter("arcane",1. if who in ["elf","tengu","deep_dweller"] else 0.)
	_fabric.set_shader_parameter("tailored",Vector4(shoulder,buckle,depth,k))
	_fabric.set_shader_parameter("clamped",bool(fit.bow))
	_fabric.set_shader_parameter("crest",float(["dwarf","minotaur","elf","human","drac","tengu","kobold_hero"].find(who)))
	var vtx:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var normals:=PackedVector3Array()
	var ids:=PackedInt32Array()
	for j in LENGTH+1:
		var v:=float(j)/LENGTH
		for i in WIDTH+1:
			var qx:=float(i)/WIDTH
			var u:=qx*2.-1.
			var side:=absf(u)
			var fold:=sin(u*PI*3.+.76*v)
			var ripple:=cos(u*PI*2.0)
			var width:=half+(.153*k+.128*fan)*sqrt(v)
			var y:=shoulder-.023*k*side*side-length*v+v*v*(.069*side+.039*ripple)*k
			var free:=smoothstep(buckle-.122*k,buckle+.47*k,shoulder-y) if fit.bow else smoothstep(.0,.64*k,shoulder-y)
			var z:=seam+.047*k*u*u*(1.-free*.58)-k*(.015+.014*fold)*smoothstep(0.,.21,v)
			z-=free*k*(.032+.032*v+.051*fold)
			z+=k*.012*sin(u*8.)*smoothstep(.0,.13,v)*side
			if who=="drac":
				# Twin swallow tails sit above the live tail root.
				y+=.096*k*(1.-smoothstep(0.,.47,side))*v*v
			vtx.append(Vector3(u*width,y,z))
			uv.append(Vector2(qx,v))
			normals.append(Vector3.FORWARD)
			if j>0 and i>0:
				var idx:=j*(WIDTH+1)+i
				ids.append_array(PackedInt32Array([idx-WIDTH-2,idx-WIDTH-1,idx,idx-WIDTH-2,idx,idx-1]))
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vtx
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=ids
	var cloth:=ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh=cloth
	transform=Transform3D.IDENTITY
	_valid=true

func update_pose(dt:float)->void:
	if _revision!=_game._wardrobe.revision:_dress()
	if not _valid or _game.is_first_person() or _game.hero_dead or not _game._hero_initialized or (_game.hero_has_torch and is_instance_valid(_game._hero_back_shield)):
		if visible:hide()
		_pose_valid=false
		return
	if not visible:show()
	var dest:Vector3=_game._hero_world_pos
	var rotation_y:float=_game._hero_root.rotation.y
	if not _pose_valid or dest.distance_squared_to(_where)>5.7:
		_pull=Vector3.ZERO
		_velocity=Vector3.ZERO
		_speed=0.
		_where=dest
		_last_angle=rotation_y
		_pose_valid=true
	var delta:=clampf(dt,.001,.046)
	var spin:=wrapf(rotation_y-_last_angle,-PI,PI)
	var speed:=minf(1.,dest.distance_to(_where)/delta*.124)
	_speed=lerpf(_speed,speed,1.-exp(-17.*delta))
	_last_angle=rotation_y
	_where=dest
	var load0:float=_game._pose._mass if is_instance_valid(_game._pose) else .5
	var flutter:=lerpf(1.17,.83,load0)
	var contact:=.0
	var cast:float=.0
	var arc:=.0
	if is_instance_valid(_game._pose):
		contact=float(_game._pose._plant)
		arc=sin(_game._pose._slip*PI)*_game._pose._dodge_side*.161
	if _game._hero_action_kind=="cast":
		cast=sin(PI*clampf(float(_game._hero_action_elapsed)/maxf(.1,_game._hero_action_dur),0.,1.))
	if _game._hero_atk_active:
		arc+=.207*sin(TAU*(float(_game._hero_atk_elapsed)/maxf(.1,_game._hero_atk_dur)))
	var drive:=Vector3(clampf(spin*2.+arc,-.49,.49),.232*_speed+cast*.133-.076*contact,.382*_speed+.1*cast)*flutter
	if _game.reduced_motion:drive*=.48
	_air=fmod(_air+delta,6283.1853)
	_fabric.set_shader_parameter("air",_air)
	_fabric.set_shader_parameter("spell",cast)
	_fabric.set_shader_parameter("flight",.37 if _game.reduced_motion else flutter)
	_velocity.x+=clampf(spin*1.47,-2.1,2.1)*(.43 if _game.reduced_motion else 1.)
	_velocity+=((drive-_pull)*lerpf(178.,126.,load0)-_velocity*lerpf(13.4,18.5,load0))*delta
	_pull=(_pull+_velocity*delta).limit_length(.53)
	_fabric.set_shader_parameter("motion",_pull)
	_fabric.set_shader_parameter("run",_speed)

