extends SkeletonModifier3D
## Additive gestures in the traveller's anatomical frame. Bind before the
## weapon solver. No root translation, bone scaling, animation seek or input.
var w:Node3D
var _sk:Skeleton3D
var _bones:Dictionary={}
var _mass:=.0
var _stride:=.0
var _swing:=.0
var _plant:=.0
var _idle:=.0
var _phase:=.0
var _scan:=.0
var _guard:=.0
var _aim:=Vector2.ZERO
var _watch:=Vector3.ZERO
var _observing:=false
var _turn:=.0
var _brace:=.0
var _slip:=.0
var _hurt:=.0
var _jerk:=1.
var _checking:=.0
var _breathing:=.0
var _stop:=.0
var _brawl:=.0
var _brawny:=false
var _light:=false
var _casts:=false
var _shield:=false
var _hand:=false
var _valid:=false
var _dodge_side:=1.
var _skeleton_basis:=Quaternion.IDENTITY

func fit(world:Node3D,sk:Skeleton3D)->void:
	w=world
	_sk=sk
	name="TravellerPose"
	_brawny=w._hero_species_key in ["minotaur","dwarf","forge_knight","barbarian","orc_hero"]
	_light=w._hero_species_key in ["elf","deep_dweller","spriggan","aurelian","kobold_hero","tengu"]
	for key in ["Spine","Spine1","Spine2","Neck","Head","LeftShoulder","LeftArm","LeftForeArm","RightArm","RightForeArm","LeftHand","RightHand"]:
		_bones[key]=_sk.find_bone(key)
	_valid=_bones.Spine>=0 and _bones.Head>=0
	_sk.add_child(self)
	_mass=load_factor()

func reset()->void:
	_stride=.0
	_plant=.0
	_swing=.0
	_idle=.0
	_scan=.0
	_turn=.0
	_brace=.0
	_slip=.0
	_hurt=.0
	_guard=.0
	_aim=Vector2.ZERO
	_brawl=.0
	_observing=false
	_stop=0.

func load_factor()->float:
	var equipment:float=w.boot_load*.57
	if w._hero_sh_key in ["tower","kite"]:equipment+=.143
	elif w._hero_sh_key=="buckler":equipment+=.064
	if w._hero_wpn_key in ["maul","warhammer","greataxe","greatsword","halberd","glaive","great_mace","heavy_flail","spiked","giant_club"]:equipment+=.17
	if w._hero_wpn_key in ["axe","crossbow","sword","handcannon","flail","mace","star"]:equipment+=.063
	return clampf(equipment+(.29 if _brawny else (.0 if _light else .103)),.0,1.)

func strike_duration(miss:bool)->float:
	var key:String=w._hero_wpn_key
	var time:=.458
	if key in ["dagger","jdagger","unarmed","rapier","shortsword","whip"]:time=.372
	if key in ["spear","halberd","qstaff","trident","barbed","glaive"]:time=.409
	if key in ["greataxe","warhammer","maul","greatsword","great_mace","heavy_flail","spiked","giant_club"]:time=.525
	if key=="axe":time=.473
	return time+load_factor()*.046-(.054 if miss else 0.)

func land()->void:
	_plant=1.
	_jerk=1. if w._stride_left else -1.

func react(kind:String)->void:
	match kind:
		"block":_brace=1.
		"evade":
			_slip=1.
			_dodge_side=-_dodge_side
		"hurt":_hurt=1.

func _look()->void:
	var best:=10000.
	_observing=false
	for id in w._monsters:
		if w._dying_monsters.has(id) or w._missing_monsters.has(id):continue
		var md:Dictionary=w._monsters[id]
		if md.get("is_plant",false) or int(md.get("att",0))!=0:continue
		var g:Vector2i=md.grid
		if int(w.cells.get(g,{}).get("hv",0))!=2:continue
		var d:float=g.distance_squared_to(w._dcss_grid)
		if d>50.:continue
		if id==w.selected_monster_id:d*=.5
		if d>=best:continue
		best=d
		_observing=true
		_watch=md.pos+Vector3.UP*clampf(float(md.height)*.62,.2,2.91)

func tick(dt:float,speed:float,turn_rate:float)->void:
	if not _valid or w.hero_dead:return
	var f:=minf(.082,dt)
	var ease:=1.-exp(-f*12.4)
	_phase=fmod(_phase+f,TAU*9.)
	_mass=lerpf(_mass,load_factor(),ease)
	_shield=w._hero_sh_key not in ["none",""] and is_instance_valid(w._hero_shield_node) and w._hero_shield_node.visible
	_hand=w._hero_wpn_key not in ["unarmed",""]
	_casts=w._hero_wpn_key in ["dstaff","wand","qstaff"] or _light and not _shield
	_scan-=f
	if _scan<=0.:
		_scan=.125
		_look()
	var weight:=smoothstep(.08,4.54,speed)
	var prev:=_stride
	_stride=lerpf(_stride,weight,1.-exp(-f*19.))
	if prev>.31 and weight<.08 and not w.hero_can_fly:_stop=maxf(_stop,_stride)
	if w.hero_can_fly:_stride*=.22
	var side:=1. if w._stride_left else -1.
	var foot:=sin(PI*clampf(w._stride_time,.0,1.))
	_swing=lerpf(_swing,side*foot,1.-exp(-f*25.))
	_turn=lerpf(_turn,clampf(turn_rate*.069,-1.,1.),ease)
	var busy:bool=w._hero_atk_active or w._hero_mark_active or w._hero_action_kind!=""
	_brawl=lerpf(_brawl,1. if busy else .0,1.-exp(-f*19.))
	_guard=lerpf(_guard,1. if _observing else .0,1.-exp(-f*(7.81 if _observing else 2.47)))
	if busy or _observing or speed>.2:_idle=0.
	else:_idle+=f
	var glance:=fmod(_idle,10.73)
	_checking=smoothstep(3.39,4.35,glance)*(1.-smoothstep(4.94,5.86,glance))
	var target:=Vector2.ZERO
	if _observing:
		var q:Vector3=w._hero_root.to_local(_watch)
		var yaw:=atan2(q.x,q.z)
		if absf(yaw)>2.61:yaw=0.
		target=Vector2(clampf(yaw,-.69,.69),clampf(atan2((1.196 if _brawny else 1.47)-q.y,maxf(1.,Vector2(q.x,q.z).length())),-.23,.335))
	else:
		var sway:=sin(glance*1.71)*smoothstep(.96,1.78,glance)
		target.x=.134*sway+(.432 if _shield else -.396)*_checking
		target.y=.236*_checking+.019*sin(_phase*1.64)
	_aim=_aim.lerp(target*(1.-_stride*.62)*(1.-_brawl*.86),1.-exp(-f*5.7))
	_breathing=sin(_phase*(1.92 if _brawny else 1.62))*(1.-_stride)
	_plant=maxf(0.,_plant-f*(4.32 if _brawny else 5.32))
	_stop=maxf(0.,_stop-f*3.82)
	_brace=maxf(0.,_brace-f*2.84)
	_hurt=maxf(0.,_hurt-f*3.8)
	_slip=maxf(0.,_slip-f*3.25)

func _b(index:int,angles:Vector3)->void:
	if index<0 or angles.length_squared()<.00000063:return
	var parent:=_sk.get_bone_parent(index)
	var axis:=Quaternion.IDENTITY
	if parent>=0:axis=_sk.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var q:=axis.inverse()*_skeleton_basis
	var delta:=q*Quaternion.from_euler(angles)*q.inverse()
	_sk.set_bone_pose_rotation(index,(delta*_sk.get_bone_pose_rotation(index)).normalized())

func _process_modification_with_delta(_dt:float)->void:
	if not _valid or not is_instance_valid(w) or not w._hero_initialized or w.hero_dead or w.is_first_person():return
	if w._hero_skel!=_sk or not _sk.is_inside_tree():return
	_skeleton_basis=_sk.global_basis.orthonormalized().get_rotation_quaternion().inverse()*w._hero_root.global_basis.orthonormalized().get_rotation_quaternion()
	var scale0:=.58 if w.reduced_motion else 1.
	var settle:=sin(_plant*PI)*_plant*(.041+.091*_mass)
	var stop:=sin(_stop*TAU)*_stop*.076
	var wind:=1.-_brawl
	var slip:=sin(PI*pow(_slip,2.))*_dodge_side
	var hurt:=sin(_hurt*PI)*_hurt
	var check:=_checking*wind
	var guard:=_guard*(1.-.65*_stride)*(1.-.62*_brawl)
	var block:=sin(PI*sqrt(_brace))*.54+_brace*.55
	var shock:=sin(_brace*29.)*_brace
	# Hip weight settles over the planted foot. The neck counters torso turn.
	var roll:=(_jerk*settle*.42-_swing*(.094-.037*_mass))*.66
	var counter:=_swing*(.167-.059*_mass)-_turn*.065
	var bend:=_stride*(.092*_mass-.039)+settle+stop-.013*_breathing
	var body:=Vector3(bend, counter,roll)*wind
	body+=Vector3(-.231*hurt+.181*absf(slip)+block*.047,slip*.243,-slip*.29-hurt*.129)*(1.-_brawl*.87)
	_b(_bones.Spine,body*(.61*scale0))
	_b(_bones.Spine1,body*(.39*scale0))
	_b(_bones.Spine2,Vector3(.048*guard-.014*_breathing,_aim.x*.21+guard*.113,-_turn*.055+_swing*.047)*scale0*wind)
	var face:=Vector3(_aim.y-bend*.53+hurt*.191,_aim.x*.84-counter*wind*.71,_turn*.12-roll*.72)
	_b(_bones.Neck,face*(.34*scale0))
	_b(_bones.Head,face*(.66*scale0))
	if _shield:
		var lift:=guard*.223+check*.303+block*.613+.087*_stride
		_b(_bones.LeftArm,Vector3(-lift,-lift*.39+shock*.044,-.094*lift-.039*settle)*scale0)
		_b(_bones.LeftForeArm,Vector3(-.46*lift+shock*.081,-.396*lift,-.113*lift)*scale0)
		_b(_bones.LeftHand,Vector3(.174*lift,.134*lift,.214*lift+shock*.152)*scale0)
	elif _casts:
		var free:=_breathing*.077+_swing*.114-check*.37
		_b(_bones.LeftForeArm,Vector3(free-guard*.204,-.12*guard,.123*check)*scale0*wind)
	else:
		_b(_bones.LeftArm,Vector3(.19*_swing-block*.67,.264*slip,.059*_turn)*scale0*wind)
	if not w._hero_atk_active and not w._hero_mark_active and w._hero_action_kind=="":
		var heft:=_mass*(.12*_stride-.083*_swing+settle)
		var read:=.0 if _shield else check*(.53 if _hand else .18)
		_b(_bones.RightArm,Vector3(-heft-read*.58-guard*.107,.053*guard+read*.16,-read*.17)*wind*scale0)
		_b(_bones.RightForeArm,Vector3(-read*.68-.29*heft-.057*_breathing,-.049*guard,.068*_swing)*wind*scale0)
		_b(_bones.RightHand,Vector3(.061*_breathing+read*.17,_swing*.106,read*.35-.062*_swing)*wind*scale0)
