extends SkeletonModifier3D
## Procedural upper body. Wrist goals are expressed at the object in the palm,
## then solved for a real upper arm and forearm. Never translate the hand to
## chase a target beyond the arm's reach. No gameplay events are generated here.
const Forms:=preload("res://scripts/combat_forms.gd")
const FRONT:=Vector3.BACK
const LEFT:=Vector3.RIGHT
const UP:=Vector3.UP
const RELEASE:=.54
const AIM_PEAK:=.439
var w:Node3D
var fit
var sk:Skeleton3D
var ids:Dictionary={}
var arms:=[]
var legs:=[]
var rest_hips:=Vector3.ZERO
var base:Transform3D
var inv:Transform3D
var center:=Vector3.ZERO
var head:=Vector3.ZERO
var span:=.168
var width:=.17
var length:=.5
var k:=1.
var step:=.0
var lean:=.0
var guard:=.0
var scan:=.0
var wind:=.0
var lift:=.0
var flinch:=.0
var evade:=.0
var brace:=.0
var turn:=.0
var work:=.0
var strike:=.0
var aiming:=.0
var hold:=.0
var mode:=""
var tool:=""
var shield:=false
var enough:=false
var phase:=0.
var frame_id:=-1
var kind:=""
var line_to:=Vector3.ZERO
var serial:=0
var strain:=0.
var grip_r:=Transform3D.IDENTITY
var grip_l:=Transform3D.IDENTITY
var aim_world:=Vector3.ZERO
var stroke:=0
var trial:=""
var throw_kind:=""
var _last_gear:=""
var _cycle:=0
const RECOVERY:=.697
var _bow_time:=-1.
var _quick:=1.
var _picking:=1.
var _source_id:=-1

func install(world:Node3D)->void:
	w=world
	fit=w._wardrobe
	sk=w._hero_skel
	name="CombatPosture"
	if not is_instance_valid(sk):return
	for i in sk.get_bone_count():ids[str(sk.get_bone_name(i))]=i
	var rig:Transform3D=w._hero_root.global_transform.affine_inverse()*sk.global_transform
	var s:=1.
	for side in ["Right","Left"]:
		var u:int=ids[side+"Arm"]
		var f:int=ids[side+"ForeArm"]
		var h:int=ids[side+"Hand"]
		var a:=rig*(fit.rest(u) as Transform3D)
		var b:=rig*(fit.rest(f) as Transform3D)
		var d:=rig*(fit.rest(h) as Transform3D)
		var upper:=b.origin-a.origin
		var fore:=d.origin-b.origin
		arms.append({"u":u,"f":f,"h":h,"upper":upper.length(),"fore":fore.length(),
			"upper_direction":upper.normalized(),"lower_direction":fore.normalized(),
			"a":a.basis.orthonormalized(),"b":b.basis.orthonormalized(),
			"palm":Basis(LEFT*s,FRONT,-UP*s),"wrist":Vector3(.081,-.012,-.026*s)})
		var t:int=ids[side+"UpLeg"]
		var j:int=ids[side+"Leg"]
		var l:int=ids[side+"Foot"]
		var o:int=ids[side+"ToeBase"]
		var thigh:Transform3D=rig*fit.rest(t)
		var knee:Transform3D=rig*fit.rest(j)
		var ankle:Transform3D=rig*fit.rest(l)
		var toe:Transform3D=rig*fit.rest(o)
		legs.append({"a":t,"b":j,"d":l,"toe":o,
			"hip":thigh.origin,"ankle":ankle.origin,
			"u":knee.origin-thigh.origin,"v":ankle.origin-knee.origin,
			"basis":thigh.basis.orthonormalized(),"shin":knee.basis.orthonormalized(),
			"last":ankle.basis.orthonormalized(),"tip":toe.basis.orthonormalized()})
		s=-1.
	rest_hips=(rig*(fit.rest(ids.Hips) as Transform3D)).origin
	var sh_l:=rig*(fit.rest(ids.LeftArm) as Transform3D)
	var sh_r:=rig*(fit.rest(ids.RightArm) as Transform3D)
	span=sh_l.origin.distance_to(sh_r.origin)*.5
	length=arms[0].upper+arms[0].fore
	k=clampf(length/.501,.64,1.298)
	width=span+.108*k
	sk.add_child(self)

func _pos(id:int)->Vector3:
	return base*sk.get_bone_global_pose(id).origin

func _orient(id:int,b:Basis)->void:
	var parent:=sk.get_bone_parent(id)
	var local:Basis=base.basis
	if parent>=0:local=local*sk.get_bone_global_pose(parent).basis
	var q:=local.orthonormalized().transposed()*b
	sk.set_bone_pose_rotation(id,q.orthonormalized().get_rotation_quaternion())

func _turn(id:int,angles:Vector3)->void:
	if angles.length_squared()<.00000034:return
	var b:Basis=base.basis*sk.get_bone_global_pose(id).basis
	_orient(id,Basis.from_euler(angles)*b.orthonormalized())

func _tilt(spin:float,bend:float,roll:float,gaze:=.81)->void:
	var yaw0:=Vector3(bend,spin,roll)
	_turn(ids.Spine,yaw0*.295)
	_turn(ids.Spine1,yaw0*.397)
	_turn(ids.Spine2,yaw0*.308)
	var look:=Vector3(-bend*.69,-spin*gaze,-roll*.74)
	_turn(ids.Neck,look*.354)
	_turn(ids.Head,look*.646)

func _arm(index:int,goal:Vector3,axes:Basis,pole:Vector3)->Transform3D:
	var arm:Dictionary=arms[index]
	var a:=_pos(arm.u)
	var offset:Vector3=axes*(arm.wrist as Vector3)*fit.hand_scale
	var to:=goal+offset-a
	var dir:=to.normalized()
	if to.length_squared()<.00001:dir=Vector3.DOWN
	var l:float=arm.upper
	var r:float=arm.fore
	var dist:=clampf(to.length(),absf(l-r)+.028*k,(l+r)*.994)
	var middle:=(dist*dist+l*l-r*r)/(2.*dist)
	var altitude:=sqrt(maxf(.0,l*l-middle*middle))
	var v:=pole-dir*pole.dot(dir)
	if v.length_squared()<.0001:
		v=dir.cross(UP if absf(dir.y)<.92 else FRONT)
	var elbow:=a+dir*middle+v.normalized()*altitude
	var end:=a+dir*dist
	# Both bone lengths remain invariant, including short kobold arms.
	var u:=Basis(Quaternion(arm.upper_direction,(elbow-a).normalized()))
	var f:=Basis(Quaternion(arm.lower_direction,(end-elbow).normalized()))
	_orient(arm.u,u*(arm.a as Basis))
	_orient(arm.f,f*(arm.b as Basis))
	_orient(arm.h,axes*(arm.palm as Basis).transposed())
	var result:=Transform3D(axes,_pos(arm.h)-offset)
	if index==0:grip_r=result
	else:grip_l=result
	return result

## Edge faces -X in the prop rest pose, shaft runs along +Y.
func _blade(pitch:float,yaw:float,bank:=.0)->Basis:
	var edge:=Vector3(sin(yaw)*sin(pitch),-cos(pitch),cos(yaw)*sin(pitch))
	var staff:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	edge=edge.rotated(staff,bank)
	return Basis(-edge,staff,staff.cross(edge)).orthonormalized()

func _point(forward:Vector3,cant:=.0)->Basis:
	var across:=(-forward).cross(UP).normalized()
	var high:=across.cross(-forward)
	return Basis(forward,cant)*Basis(-forward,high,across)

func _handed()->bool:
	return tool in ["qstaff","glaive","greataxe","greatsword","spiked","giant_club","great_mace","heavy_flail","crossbow","trident","barbed","spear"] and not shield

func on_strike()->void:
	var current:=str(w._hero_wpn_key)+"_"+str(fit.career)
	if current!=_last_gear:
		_cycle=0
		_last_gear=current
	stroke=_cycle
	_cycle+=1

func on_ranged(mark:Vector3,proj:String)->void:
	_quick=_picking if _source_id==fit.revision else 1.
	_bow_time=.0 if fit.bow and proj in ["arrow","bolt"] and not w.hero_has_torch else -1.
	_source_id=fit.revision
	serial+=1
	aim_world=Vector3.ZERO
	line_to=mark
	throw_kind=proj

func advance(dt:float)->void:
	if _bow_time<.0:return
	if not fit.bow or _source_id!=fit.revision or w.hero_has_torch or w.hero_dead or w._hero_action_kind=="cast" or w._hero_mark_active:
		_picking=1.
		_bow_time=-1.
		return
	# The recovery may continue after turn input is available. A rapid
	# second shot finishes an unfinished nock inside its wind-up.
	_bow_time+=dt
	var since:=_bow_time-RELEASE*.48
	_picking=clampf(since/RECOVERY,.0,1.) if since>=.0 else lerpf(_quick,1.,smoothstep(.0,.116,_bow_time))
	if since>=RECOVERY:_bow_time=-1.

func _pulse(a:float,b:float,c:float,d:float,u:float)->float:
	return smoothstep(a,b,u)*(1.-smoothstep(c,d,u))

func _state()->void:
	arms[0].wrist=fit.wrist_contact(true)
	base=w._hero_root.global_transform.affine_inverse()*sk.global_transform
	inv=base.affine_inverse()
	var mood=w._pose
	mode=str(w._hero_action_kind)
	tool=str(w._hero_wpn_key)
	shield=w._hero_sh_key not in ["","none"] and not w.hero_has_torch
	strike=clampf(float(w._hero_atk_elapsed)/maxf(.1,w._hero_atk_dur),.0,1.) if w._hero_atk_active else .0
	work=clampf(float(w._hero_action_elapsed)/maxf(.1,w._hero_action_dur),.0,1.) if not mode.is_empty() else .0
	aiming=work if mode=="ranged" else .0
	hold=_pulse(.0,.46,.656,1.,aiming)
	step=mood._stride
	lean=mood._swing
	guard=mood._guard
	scan=mood._checking
	phase=mood._phase
	wind=mood._breathing
	lift=sin(mood._plant*PI)*mood._plant
	flinch=sin(mood._hurt*PI)*mood._hurt
	evade=sin(PI*pow(mood._slip,2.))*mood._dodge_side
	turn=mood._turn
	brace=sin(PI*sqrt(mood._brace))*.581+mood._brace*.46

func _stance()->void:
	var shoulder:=(_pos(ids.LeftArm)+_pos(ids.RightArm))*.5
	center=shoulder
	head=_pos(ids.Head)

func _translate_joint(id:int,offset:Vector3)->void:
	var parent:=sk.get_bone_parent(id)
	var space:Basis=base.basis
	if parent>=0:space=space*sk.get_bone_global_pose(parent).basis
	sk.set_bone_pose_position(id,sk.get_bone_pose_position(id)+space.inverse()*offset)

func _balance()->void:
	# Leave moving feet on the authored walk cycle. When a stance settles,
	# constrain both soles and distribute the weight over the supporting leg.
	var still:=1.-smoothstep(.018,.655,step)
	if still<=.0 or w.hero_can_fly:return
	var wide:bool=fit.variant in ["dwarf","minotaur"]
	var light:bool=fit.variant in ["human","elf","tengu"]
	var forward:=_pulse(.198,.485,.561,.985,strike)
	var load0:=_pulse(.0,.185,.261,.463,strike)
	var spell:=_pulse(.072,.397,.61,1.,work)
	var watch:=maxf(hold,maxf(guard,spell*.578))
	var reach:=maxf(forward,spell*.397)
	var foot_step:=_pulse(.185,.439,.678,1.,strike)
	var lift0:=_pulse(.127,.26,.31,.462,strike)+_pulse(.69,.8,.84,1.,strike)*.696
	var squat:float=.068*reach+.023*load0+.043*brace+.039*flinch+.033*absf(evade)+.036*watch
	var nudge:=Vector3((-.017 if light else .0)+.029*reach-.031*load0-.032*evade+.006*wind,
		(.018 if light else .004)-squat-.009*lift+.0016*wind,-.016*load0-.066*reach+.009*scan)
	_translate_joint(ids.Hips,nudge*k*still)
	_tilt(-.039*watch+.051*load0,-.088*still*(1.-.6*watch)+.051*reach,.017*wind*still+.057*evade)
	var slide:Vector3=w._hero_model.position
	for side in 2:
		var foot:Dictionary=legs[side]
		var u:Vector3=foot.u
		var v:Vector3=foot.v
		var thigh:=_pos(foot.a)
		var dir:float=-1. if side==0 else 1.
		var radius:=.054 if light else .074
		var pos:Vector3=foot.ankle
		pos.x+=dir*k*(radius+.028*watch+.026*forward)-slide.x*.62
		pos.z+=dir*k*((.098 if light else .13)+.052*watch)
		pos.y-=.004*k
		if side==1:
			pos.y+=lift0*.059*k
			pos.z+=foot_step*.133*k+maxf(.0,slide.z-.217)
		else:
			pos.y+=.037*reach*k
			pos.z+=maxf(.0,slide.z-.174)
		pos.z-=slide.z
		pos=_pos(foot.d).lerp(pos,still)
		var ray:=pos-thigh
		var gap:=clampf(ray.length(),absf(u.length()-v.length())+.02,(u.length()+v.length())*.9985)
		ray=ray.normalized()
		var stride0:=(gap*gap+u.length_squared()-v.length_squared())/(2.*gap)
		var height:=sqrt(maxf(.0,u.length_squared()-stride0*stride0))
		var aim:=Vector3(dir*(.287 if side==1 else .523)+.069*turn,.0,1.)
		var joint:=thigh+ray*stride0+aim.slide(ray).normalized()*height
		var upper:=Basis(Quaternion(u.normalized(),(joint-thigh).normalized()))*(foot.basis as Basis)
		var lower:=Basis(Quaternion(v.normalized(),(thigh+ray*gap-joint).normalized()))*(foot.shin as Basis)
		var yaw:float=(.057+.093*watch if side==1 else -.458-.13*watch)+.074*turn
		var facing:=Basis(UP,yaw)
		var roll:float=.221*reach if side==0 else -.13*lift0
		var ground:=facing*Basis(LEFT,roll)
		var old:=[_axes(foot.a),_axes(foot.b),_axes(foot.d),_axes(foot.toe)] if still<1. else []
		_orient(foot.a,upper if still>=1. else (old[0] as Basis).slerp(upper,still))
		_orient(foot.b,lower if still>=1. else (old[1] as Basis).slerp(lower,still))
		var shoe:Basis=ground*foot.last
		var end:Basis=facing*foot.tip
		_orient(foot.d,shoe if still>=1. else (old[2] as Basis).slerp(shoe,still))
		_orient(foot.toe,end if still>=1. else (old[3] as Basis).slerp(end,still))

func _axes(id:int)->Basis:
	return (base.basis*sk.get_bone_global_pose(id).basis).orthonormalized()

func _shoot()->void:
	var p:=aiming
	var draw_in:=smoothstep(.062,AIM_PEAK,p)
	var fire:=smoothstep(RELEASE,RELEASE+.072,p)
	var relax:=smoothstep(.672,1.,p)
	var nocked:=_picking>=1. and (mode!="ranged" or p<RELEASE)
	strain=draw_in*(1.-fire)
	var release:=_pulse(RELEASE-.013,.612,.675,.941,p)
	var turn0:=-.073+1.033*hold+.087*release
	var line:Vector3=w._hero_root.to_local(line_to)
	var down:=smoothstep(.093,.627,(_pos(ids.Head).y-line.y)/maxf(1.,line.z))
	_tilt(-turn0,.041+(.076+.185*down)*hold,-.069*hold,.87)
	_stance()
	trial="bow"
	var standby:=.226*guard+.053*scan
	var wander:bool=fit.variant in ["human","elf","tengu","drac"]
	var tuck:=minf(1.-smoothstep(.051,.748,guard),1.-smoothstep(.0,.223,aiming)) if wander else .0
	var roll:=-.756+.136*step+.134*guard-.068*scan-.046*turn
	var rest_direction:=Vector3(.664,-.637+standby+.062*wind,.747).normalized()
	var rest:=_point(rest_direction,roll)
	var idle:=center+Vector3(.146+.13*(span-.167)-.017*step,-.443+standby*.662+.039*step-.018*lift,.337+.018*lean+.063*step)*k
	var short:bool=fit.variant=="kobold_hero"
	var dwarf:bool=fit.variant=="dwarf"
	var bull:bool=fit.variant=="minotaur"
	var hawk:bool=fit.variant=="tengu"
	if dwarf or bull:
		idle.y+=-.056 if dwarf else -.065
		idle.z+=.236 if dwarf else .201
		idle.x-=.071 if dwarf else .041
		rest_direction=Vector3(.368,-.448+standby*.231,1.).normalized()
		rest=_point(rest_direction,roll+.153)
	if short:
		idle=center+Vector3(.202,-.176,.352)
		rest_direction=Vector3(.269,-.158,.952).normalized()
		rest=_point(rest_direction,1.09)
	if tuck>.0:
		var travel:=Vector3(.413+.043*turn,-.121+.048*wind,1.).normalized()
		rest=rest.slerp(_point(travel,.182-.034*lean),tuck)
		idle=idle.lerp(center+Vector3(.314+.063*step,-.373+.026*wind+.111*step,.263-.061*lean+.038*step)*k,tuck)
		idle+=Vector3(.019,.174,.166)*sin(tuck*PI)*k
		if dwarf or bull:
			idle+=Vector3(.098,.087,.064)*tuck
		if hawk:idle+=Vector3(.041,.018,.066)*tuck
	var target:=Vector3(.0,clampf((line.y-head.y)/maxf(1.,line.z),-.655,.37),1.).normalized()
	var aim:=_point(target,(.042-.618*down)*hold)
	if short:aim=_point(target,1.222)
	var blend:=_pulse(.0,.399,.666,1.,p)
	var axes:=rest.slerp(aim,blend).orthonormalized()
	var cheek:=head+Vector3(-.222-.037*down,.003,.162)*k
	# Preserve the cheek anchor. A longbow against a low target is canted
	# outwards and drawn only as far as the support arm actually reaches.
	if dwarf:cheek=head+Vector3(-.329-.026*down,-.018,.128)
	if bull:cheek=head+Vector3(-.34-.02*down,-.179,.105)
	if hawk:cheek=head+Vector3(-.254,-.021,.106)
	if short:cheek=center+Vector3(-.075,-.224,.166)
	var bs:float=fit.bow_scale
	var wrist:Vector3=aim*(arms[1].wrist as Vector3)*float(fit.hand_scale)
	var seat:=cheek-aim.y*.092*bs+aim.z*.004*bs
	var start:=seat+wrist-_pos(ids.LeftArm)
	var radial:=start-target*start.dot(target)
	var max_reach:float=(arms[1].upper+arms[1].fore)*.987
	var reach:=maxf(.208*bs,-start.dot(target)+sqrt(maxf(.0,max_reach*max_reach-radial.length_squared())))
	var distance:=minf(.614*bs,reach)
	strain*=clampf((distance/bs-.208)/.406,.0,1.)
	var drawn:=seat+target*distance
	var goal:=idle.lerp(drawn,blend)
	goal+=Vector3(.054,.029,.159)*k*sin(blend*PI)+UP*(.039*release-.018*flinch)
	if short:goal-=Vector3(.024,.051,.091)*sin(blend*PI)
	if dwarf or bull or hawk:goal.x-=(.132 if bull else .086)*sin(blend*PI)
	var pull:=_point((rest_direction.lerp(FRONT,blend)).normalized().rotated(UP,(.271+.292*step)*(1.-blend)),.25-.52*blend)
	if nocked and tuck<.17:
		# The string and the drawing fingers must share a point throughout
		# the lift, not just at full draw. Intersect the shoulder reach balls.
		var slot:=axes*(Vector3(.208+.406*strain,.092,-.004)*bs)
		var rear:Vector3=_pos(ids.RightArm)-slot-pull*(arms[0].wrist as Vector3)*fit.hand_scale
		var guide:Vector3=_pos(ids.LeftArm)-axes*(arms[1].wrist as Vector3)*fit.hand_scale
		for side in 4:
			goal=rear+(goal-rear).limit_length(length*.991)
			goal=guide+(goal-guide).limit_length(max_reach)
	# The bowstring must pass the inside of the arm. Keep the elbow outside
	# the plane of both tips until the arm is almost straight at full draw.
	var behind:Vector3=axes*(arms[1].wrist as Vector3)*float(fit.hand_scale)
	var anchor:=_pos(ids.LeftArm)-behind
	var flex:=lerpf((.917 if dwarf else .849) if dwarf or bull else .856,.991,smoothstep(.233,.811,blend))
	if short:flex=lerpf(.772,.958,smoothstep(.544,.923,blend))
	goal=anchor+(goal-anchor).limit_length(length*flex)
	var out:=axes.z*(1.374 if not bull else 2.15)+Vector3(.221,-.611,-.492)
	if short:out=axes.z*2.-axes.x*.37
	var grip:=_arm(1,goal,axes,out if short else out.lerp(Vector3(1.,-1.503,-.346),smoothstep(.19,.803,blend)))
	var notch:Vector3=fit.draw(strain,true)*fit.bow_scale
	var hand:=grip*notch
	aim_world=w._hero_root.to_global(grip*(Vector3(-.055,.092,-.042)*float(fit.bow_scale)))
	if p>=RELEASE:
		var trail:=cheek+Vector3(-.076,.003,-.109)*k
		hand=hand.lerp(trail,fire*(1.-relax))+Vector3(-.088,-.024,.156)*k*sin(relax*PI)
	# Right fingers pull the nock, left hand supports the bow. Release to
	# the side of the cheek, leaving a clear path for the returning string.
		if short:hand=cheek.lerp(hand,relax)+Vector3(-.097,-.06,-.037)*(1.-relax)
		elif dwarf or bull:hand.x-=.071*release
	var out_pole:=Vector3(-.552,-.833,-.92).lerp(axes.x*.97-axes.z*.789-UP*.21,step*.617+guard*.27)
	# On patrol keep the next arrow by the thigh. Lift its nock onto the
	# string as attention settles on a visible foe.
	var ready:=Vector3(-.158,-.839+.163*step,.742+.172*lean).normalized()
	if tuck>.0:
		hand=hand.lerp(center+Vector3(-.258-.036*step,-.526+.034*scan+.014*wind,.114+.176*lean)*k,tuck)+Vector3(-.108,.018,.207)*sin(tuck*PI)*k
		if dwarf or bull:hand.x-=.118*tuck
		pull=pull.slerp(_point(ready,.068),tuck)
	var pole0:=out_pole.lerp(Vector3(-.763,-.286,-.651),blend)
	if not nocked and is_instance_valid(fit.reserve):
		_take_arrow(grip,hand,pull,pole0,bs,tuck,ready)
		return
	fit.reserve.visible=true
	var action:=_arm(0,hand,pull,pole0)
	if tuck>.0 and nocked:
		var source:Transform3D=Transform3D(grip.basis.scaled(Vector3.ONE*bs),grip.origin)
		var seated:Basis=grip.basis*fit.shaft.basis
		var aim0:=seated.slerp(Basis.looking_at(-ready,UP),smoothstep(.065,1.,tuck))
		aim0=_guide_arrow(aim0,grip,action.origin,bs,tuck)
		fit.shaft.transform=source.affine_inverse()*Transform3D(aim0.scaled(Vector3.ONE*bs),action.origin)
	fit.hands("nock" if nocked else "cast","hold")

func _guide_arrow(current:Basis,grip:Transform3D,nock:Vector3,bs:float,resting:float)->Basis:
	# Approach the arrow shelf from above, keeping the shaft off the bow
	# thumb at the instant the fingertips hook it onto the string.
	var seat:=grip*(Vector3(.0,.092,-.042)*bs)
	var u:=1.-smoothstep(.027,.336,resting)
	if u<.001:return current
	var point:=seat+grip.basis*Vector3(.0,.075,-.051)*bs*sin(resting*PI)*u
	var line:=point-nock
	if line.length_squared()<.0001:return current
	var on_shelf:=Basis(Quaternion(current.z.normalized(),line.normalized()))*current
	return current.slerp(on_shelf,u)

func _take_arrow(grip:Transform3D,rest_hand:Vector3,rest_palm:Basis,pole:Vector3,bs:float,tuck:float,ready:Vector3)->void:
	var t:=_picking
	var case_xf:Transform3D=base*sk.get_bone_global_pose(ids.Spine2)*fit._pack.transform*w._arrow_case.transform
	var on_back:Transform3D=case_xf*fit.reserve.transform
	var tip:=on_back.basis.z.normalized()
	var dest:Basis=grip.basis*fit.shaft.basis
	var aim:=dest.z.slerp(ready,smoothstep(.065,1.,tuck))
	var rise:=smoothstep(.071,.354,t)
	var lift1:=smoothstep(.354,.476,t)
	var across:=smoothstep(.476,.692,t)
	var front:=smoothstep(.686,1.,t)
	var offset:=bs*.163*(1.-smoothstep(.523,.92,t))
	var take:=on_back.origin+tip*offset
	var shoulder:=_pos(ids.RightArm)
	var swing:=shoulder+Vector3(-.399,.018,.193)*k
	var loose:=case_xf.basis.x.normalized()*.12*k+case_xf.basis.y.normalized()*.032*k
	var grasp:Vector3=take+loose*lift1
	var arc:=Vector3(-.084,.055,.0)*sin(across*PI)*k
	var p:=grasp.lerp(swing,across)+arc
	p=p.lerp(rest_hand,front)+Vector3(-.026,-.034,.138)*sin(front*PI)*k
	p=rest_hand.lerp(p,rise)+Vector3(-.246,.063,.043)*sin(rise*PI)*k
	var case_axes:=case_xf.basis.orthonormalized()
	var palm_axis:=(case_axes.x*.801-case_axes.z*.597).normalized()
	var under:=Vector3(-.206,-.966,.162).normalized()
	var direction:=tip.slerp(under,smoothstep(.392,.632,t))
	direction=direction.slerp(aim,smoothstep(.652,.966,t)).normalized()
	var normal:=palm_axis.lerp(Vector3(.176,.05,1.),across).slide(direction).normalized()
	var take_basis:=Basis(normal,-direction,normal.cross(-direction))
	var palm:=rest_palm.slerp(take_basis,rise*(1.-smoothstep(.634,.873,t))).orthonormalized()
	var reach_pole:=case_axes*Vector3(.304,.749,-1.).lerp(Vector3(1.,-.395,-.69),smoothstep(.443,.636,t))
	var elbow:=pole.lerp(reach_pole,rise*(1.-front))
	var grasped:=_arm(0,p,palm,elbow)
	var drawn:=t>=.354
	fit.hands("nock" if t>.67 else ("pinch" if t>.193 else "cast"),"hold")
	fit.shaft.visible=drawn
	fit.reserve.visible=not drawn
	if not drawn:return
	if t>.817 and tuck<.337:
		var nock:=grasped.origin-direction*offset
		var guided:=_guide_arrow(Basis.looking_at(-direction,UP),grip,nock,bs,tuck)
		direction=direction.slerp(guided.z,smoothstep(.817,.901,t))
	var end:=grasped.origin-direction*offset
	var frame0:=Basis(Quaternion(tip,direction))*on_back.basis.orthonormalized()
	var target_basis:=dest.slerp(Basis.looking_at(-ready,UP),smoothstep(.065,1.,tuck))
	var twist:=Basis(Quaternion(target_basis.z,direction))*target_basis
	var basis0:=frame0.slerp(twist,smoothstep(.793,1.,t))
	var source:=Transform3D(grip.basis.scaled(Vector3.ONE*bs),grip.origin)
	fit.shaft.transform=source.affine_inverse()*Transform3D(basis0.scaled(Vector3.ONE*bs),end)

func _at_ease()->void:
	var focus:=maxf(guard,scan*.73)
	var step0:=lean*.224
	var recoil:=flinch+.39*absf(evade)
	var float0:=.014*wind-.018*lift
	var m:float=.33 if fit.career=="Air Elementalist" else .0
	var right:=center+Vector3(-.209-.029*step,-.531+focus*.19+float0+recoil*.233+m*.216,.127+.227*focus+step0+.083*m)*k
	var left:=center+Vector3(.236+.033*step,-.506+.096*focus+.018*wind+.146*brace-.029*m,.142+.157*focus-step0+.119*brace)*k
	var r_axis:=_blade(.217+focus*.825+lean*.161,-.36-.279*focus,-.063-.042*wind)
	var l_axis:=_blade(.384+focus*.619-lean*.17,.258+turn*.109,.097)
	if shield or w.hero_has_torch:
		left=center+Vector3(width+.078*k,(-.252+.176*brace)*k,(.292+.145*brace)*k)
		l_axis=_point(Vector3(.535-.419*brace,.0,1.).normalized(),-.072)
	var armed:bool=shield or w.hero_has_torch
	fit.hands("cast" if focus>.781 else "rest","hold" if armed else "rest")
	_arm(0,right,r_axis,Vector3(-.442,-.167,-1.))
	_arm(1,left,l_axis,Vector3(.336,-.661,-1.))

func _natural()->void:
	_stance()
	var stance:=.226*guard+.087*scan
	var swing:=lean*.155
	var right:=center+Vector3(-width,-.407*k+stance*.501,(.173+stance+swing)*k)
	var left:=center+Vector3(width,-.413*k+guard*.172,(.159+guard*.19-swing)*k)
	var empty:=tool in ["unarmed",""]
	var right_axis:=_blade(.286+stance*.753+.164*wind-.18*step,-.434+guard*.29,.086)
	var left_axis:=_blade(.331+.37*guard,.192,-.125)
	if shield:
		left=center+Vector3(width+.055*k,-.309*k+stance*.318+.197*k*brace,(.247+.139*guard+.119*brace)*k)
		left_axis=_point(Vector3(.54-.411*brace,.032,1.).normalized(),-.06+brace*.138)
	if w.hero_has_torch:
		left=center+Vector3(width+.096*k,-.092*k,.286*k)
		left_axis=_point(FRONT,-.158)
	fit.hands("fist" if empty else "hold","hold" if shield or w.hero_has_torch else "fist")
	_arm(0,right,right_axis,_pole(0))
	_arm(1,left,left_axis,_pole(1))

func _process_modification_with_delta(dt:float)->void:
	if not is_instance_valid(w) or not w._hero_initialized or w._hero_skel!=sk or not fit.fitted or not sk.is_inside_tree():return
	if not w.hero_dead and not w._hero_mark_active:
		_state()
		_balance()
		if fit.variant in ["elf","human","dwarf"]:
			# Compensate the pitched rest animation. Keep the chin level
			# through breathing and the eye line aligned with the loose.
			_turn(ids.Head,Vector3(-.212+.009*hold+.031*scan,.0,.0))
		_stance()
		if fit.bow and not w.hero_has_torch:_shoot()
		elif mode=="":_fight()
		else:_natural()
	# A modifier is temporary. Sample the actual transformed edge before
	# Skeleton3D restores the source animation's pose at frame end.
	var current:=Engine.get_process_frames()
	if current!=frame_id:
		frame_id=current
		w._on_post_ik_tick(dt)

func advance_swing(p:float)->void:
	var lmax:float=w._hero_atk_lunge_max
	var goal:=smoothstep(.235,.495,p)*(1.-smoothstep(.584,1.,p))
	var coil:=_pulse(.0,.216,.272,.455,p)
	var amount:=goal*lmax+coil*(.293*lmax if lmax>.733 else -.053)
	var x:=.0
	if amount>.01:
		var yaw:float=w._hero_root.rotation.y
		var f:=Vector3(sin(yaw),0.,cos(yaw))
		var safe:Vector3=w._clamp_lunge_arc_world(w._hero_world_pos,f*amount,w._hero_atk_side_world,clampf(amount/maxf(.18,lmax),.0,1.),w.HERO_RADIUS*.72)
		x=safe.dot(Vector3(f.z,.0,-f.x))
		amount=safe.dot(f)
	w._hero_model.position.x=x
	w._hero_model.position.z=amount

func _pole(index:int)->Vector3:
	# Anatomical elbow pole: primarily backward and downward, only slightly outward
	# so the upper arm hangs naturally instead of chicken-winging out sideways.
	return Vector3(-0.46 if index==0 else 0.46,-0.56,-1.0)


func _elbow_hint(index:int,goal:Vector3,pole:Vector3)->Vector3:
	var arm:Dictionary=arms[index]
	var a:=_pos(arm.u)
	var to:=goal-a
	var dir:=to.normalized() if to.length_squared()>.00001 else Vector3.DOWN
	var l:float=arm.upper
	var r:float=arm.fore
	var dist:=clampf(to.length(),absf(l-r)+.028*k,(l+r)*.994)
	var middle:=(dist*dist+l*l-r*r)/(2.*dist)
	var altitude:=sqrt(maxf(.0,l*l-middle*middle))
	var v:=pole-dir*pole.dot(dir)
	if v.length_squared()<.0001:
		v=dir.cross(UP if absf(dir.y)<.92 else FRONT)
	return a+dir*middle+v.normalized()*altitude


# Align the palm-to-wrist axis with the anatomical forearm (elbow -> palm) projected
# normal to the weapon shaft, keeping the wrist straight and preserving the edge.
func _grasp(index:int,goal:Vector3,blade:Basis)->Basis:
	var axis:=blade.y
	var pole:=_pole(index)
	var elbow_est:=_elbow_hint(index,goal,pole)
	var back:=elbow_est-goal
	back-=axis*axis.dot(back)
	if back.length_squared()<.00007:
		back=pole-axis*pole.dot(axis)
		if back.length_squared()<.0002:back=blade.x
	back=back.normalized()
	var hold_axis:=Basis(back,axis,back.cross(axis)).orthonormalized()
	var wrist:Vector3=arms[index].wrist
	var res:=Basis(axis,atan2(wrist.z,wrist.x))*hold_axis
	if index==0:
		w._hero_axe_node.basis=(res.transposed()*blade).scaled(Vector3.ONE*float(fit.weapon_scale)/float(fit.hand_scale))
		w._cache_hero_axe_in_hand_xf()
	return res

func _paired(goal:Vector3,axes:Basis,gap:float,twist:float)->void:
	# A rigid shaft joins two hands. Project the rear grip into both
	# reach spheres; the guide hand can slide, never stretch its arm.
	var rear:=_grasp(0,goal,axes)
	var guide:=_grasp(1,goal+axes.y*gap,axes).rotated(axes.y,twist*.225)
	var center_r:Vector3=_pos(ids.RightArm)-rear*(arms[0].wrist as Vector3)*fit.hand_scale
	var center_l:Vector3=_pos(ids.LeftArm)-guide*(arms[1].wrist as Vector3)*fit.hand_scale
	var radius_r:float=(arms[0].upper+arms[0].fore)*.943
	var radius_l:float=(arms[1].upper+arms[1].fore)*.948
	var spacing:=gap
	var joint:=center_l-axes.y*spacing
	for pass0 in 8:
		if joint.distance_to(center_r)<radius_l+radius_r-.012:break
		spacing=maxf(.137*float(fit.hand_scale),spacing*.935)
		joint=center_l-axes.y*spacing
	var pos:=goal
	for pass0 in 6:
		pos=center_r+(pos-center_r).limit_length(radius_r)
		pos=joint+(pos-joint).limit_length(radius_l)
	var offset:=axes.y*spacing
	rear=_grasp(0,pos,axes)
	guide=_grasp(1,pos+offset,axes).rotated(axes.y,twist*.126)
	center_r=_pos(ids.RightArm)-rear*(arms[0].wrist as Vector3)*fit.hand_scale
	joint=_pos(ids.LeftArm)-guide*(arms[1].wrist as Vector3)*fit.hand_scale-offset
	for pass0 in 5:
		pos=center_r+(pos-center_r).limit_length(radius_r*1.029)
		pos=joint+(pos-joint).limit_length(radius_l*1.029)
	_arm(0,pos,rear,_grip_elbow(0,rear))
	_arm(1,pos+offset,guide,_grip_elbow(1,guide))

func _grip_elbow(index:int,palm:Basis)->Vector3:
	var nat:=_pole(index).normalized()
	var axis:=palm.y
	var palm_back:=palm*(arms[index].wrist as Vector3)
	var proj:=palm_back-axis*axis.dot(palm_back)
	if proj.length_squared()>.00001:
		var pdir:=proj.normalized()
		pdir.y=minf(pdir.y,0.06)
		pdir.z=minf(pdir.z,-0.18)
		if pdir.length_squared()>.0001:
			return (nat*0.78+pdir.normalized()*0.22).normalized()
	return nat

func _fight()->void:
	var style:=Forms.style(tool,fit.career,shield,stroke,bool(w._hero_atk_sweep),bool(w._hero_atk_is_crit))
	var paired:bool=Forms.two_hand(tool,shield) and not w.hero_has_torch
	var unarmed:=tool in Forms.NONE
	if unarmed and not w._hero_atk_active and fit.variant in ["elf","human","tengu"]:
		_at_ease()
		return
	var rest:=Forms.guard(tool,shield,fit.career,guard,step,lean,wind,scan)
	var by:float=w._hero_atk_target_world.y-w._hero_world_pos.y
	var at_height:=clampf((by-(center.y-.21))*.811,-.626,.247)
	var rank:float=w._pose._mass
	var score:=Forms.pose(rest,style,strike,at_height,rank,fit.career,tool,str(w._hero_atk_mode))
	var hand:Vector3=score[0]
	var ang:Vector3=score[1]
	var coil:Vector3=score[2]
	trial=style if strike>.0 else "carry"
	if w.reduced_motion:coil*=.738
	if paired:
		hand.x=clampf(hand.x,-.278,-.048)
		hand.z=maxf(.275,hand.z-.065)
		hand.y=maxf(hand.y,-.348)
		ang.x=clampf(ang.x,-.47,1.367)
		ang.y=clampf(ang.y,-.69,1.281)
		# The lead shoulder has to come forward for a two-handed thrust.
		# The hips rotate into a cut while the front elbow leads the tip.
		var draw_yaw:=clampf(ang.y-.935,-1.124,.323)
		var side_line:=_pos(ids.LeftArm)-_pos(ids.RightArm)
		var base_yaw:=atan2(-side_line.z,side_line.x)
		coil.y=draw_yaw-base_yaw+clampf(coil.y*.178,-.126,.126)
		coil.z*=.81
	if unarmed:
		hand.x+=.017
		ang.x+=.537*(1.-_pulse(.12,.32,.66,.95,strike))
	_tilt(coil.y,coil.x,coil.z)
	_stance()
	var goal:=center+hand*k
	goal.x-=maxf(.0,span-.16*k)*(.913-.78*_pulse(.21,.49,.64,.93,strike))
	goal+=Vector3(-.071*flinch+.05*evade,.031*lift+.057*evade,.033*turn)
	if fit.variant=="kobold_hero":
		# Clear the muzzle when chambering the club. The tinker reaches by
		# rotating the shoulder and staying low instead of lifting the elbow.
		var working:=_pulse(.01,.136,.762,.964,strike)
		goal.x=minf(goal.x,head.x-.252*working)
		goal.y-=.064*working
	if not unarmed and not paired:
		var tip:Vector3=w._hero_wpn_spec.get("b_out",Vector3(0.,.8,.0))
		var end:float=(absf(tip.y)+float(fit.stave_offset))*float(fit.weapon_scale)*float(w._hero_wpn_spec.get("scale",1.))
		var room:float=(goal.y-.099-absf(tip.x)*float(fit.weapon_scale))/maxf(.131,end)
		ang.x=maxf(ang.x,-asin(clampf(room,.076,.98)))
	if not paired and not unarmed:
		goal.z+=.078*k*_pulse(.475,.63,.846,1.,strike)
		goal.x-=.047*k*_pulse(.452,.604,.881,1.,strike)
	var blade:=_blade(ang.x,ang.y,ang.z)
	if paired:
		fit.hands("hold","hold")
		var axis:=(_pos(ids.LeftArm)-_pos(ids.RightArm)).normalized()
		var across:=Vector3(axis.x,.0,axis.z).normalized()
		var forward:=across.cross(UP)
		var reach:=clampf(blade.y.dot(forward),-.46,.637)
		if blade.y.dot(across)<.41 and absf(blade.y.y)<.86:
			var level:=Vector3(blade.y.x,.0,blade.y.z)
			var change:=atan2(level.dot(across),level.dot(forward))
			blade=blade.rotated(UP,clampf(.768-change,.0,.732))
			reach=clampf(blade.y.dot(forward),-.46,.637)
		var gap:float=fit.span_hands*fit.weapon_scale*float(w._hero_wpn_spec.get("scale",1.))
		var thrust:=_pulse(.201,.483,.57,.918,strike)
		var push:=clampf((hand.z-.295)*.515,-.026,.073)
		var bring:=clampf(hand.x+.154,-.12,.122)
		var side_pos:=-.616*span-.19*gap+bring*.454*k+thrust*.064*k
		var space:=.279*k+.178*span+push*k-maxf(.0,reach-.20)*gap*.291
		var relative_y:=clampf(hand.y,-.299,.212)
		goal=center+across*side_pos+forward*space+UP*relative_y*k
		_paired(goal,blade,gap,.178)
		return
	var left:=center+Vector3(width,-.429*k+guard*.173,(.126+guard*.23-lean*.182)*k)
	var left_axis:=_blade(1.032+.163*guard,.203,-.112)
	var force:=_pulse(.151,.392,.69,.991,strike)
	if style in ["return","pivot","draw","scythe"]:force=maxf(force,_pulse(.0,.157,.344,.541,strike))
	if shield:
		var deflect:=brace*(1.-force*.67)
		var windup:=_pulse(.0,.15,.221,.36,strike)*(1.-force)
		var side:=.091 if w._hero_sh_key=="tower" else .042
		left=center+Vector3(width+side*k+.132*k*force-.119*k*deflect,-.279*k+guard*.136*k+.216*k*deflect+.053*windup,
			(.305+.09*guard+.132*deflect-.108*force+.086*windup)*k)
		left_axis=_point(Vector3(.548-.461*deflect+.392*force,.032+.058*flinch,1.).normalized(),-.06+deflect*.153)
	elif w.hero_has_torch:
		left=center+Vector3(width+.112*k,-.064*k,.267*k)
		left_axis=_point(FRONT,-.139)
	else:
		left+=Vector3(.108,.093,-.068)*force
		if fit.career=="Berserker":left+=Vector3(.079,.011,-.118)*force
		if unarmed:left+=Vector3(-.037,.054,.034)*guard
	if fit.variant=="kobold_hero" and not shield:
		left.x=maxf(left.x,center.x+.246)
		left.z+=.078
	if shield and w._hero_sh_key=="tower":left.y=maxf(.631*k,left.y)
	fit.hands(("cast" if style=="palm" and force>.1 else "fist") if unarmed else "hold","hold" if shield or w.hero_has_torch else "fist")
	if shield and style in ["return","pivot","draw"]:
		var tuck:=_pulse(.01,.19,.315,.471,strike)
		left+=Vector3(.033,-.13,-.158)*tuck*k
		left_axis=left_axis.rotated(UP,.36*tuck)
	var wrist_basis:=blade if unarmed else _grasp(0,goal,blade)
	if not unarmed:
		var to_arm:=_pos(ids.RightArm)
		var shift:Vector3=wrist_basis*(arms[0].wrist as Vector3)*fit.hand_scale
		goal=to_arm+(goal+shift-to_arm).limit_length(length*.968)-shift
	var elbow_pole:=_pole(0) if unarmed else _grip_elbow(0,wrist_basis)
	_arm(0,goal,wrist_basis,elbow_pole)
	_arm(1,left,left_axis,_pole(1))
