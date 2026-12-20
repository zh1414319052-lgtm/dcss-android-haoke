extends RefCounted

## A composition adjustment, never a combat target or a direction change.
## Work in the ground plane of the camera. Preserve the player's bearing,
## the native visibility limit, and the size of the hero at melee range.
const NO_AIM:=Vector2i(-9999,-9999)
const MAX_PULL:=30.
var choosing:=false
var target:=NO_AIM
var lead:=Vector3.ZERO
var pull:=0.
var held:=false
var manual:=false
var _last_id:=0
var _swing_grid:=Vector2i.ZERO
var _linger:=0.
var _landing:=NO_AIM
var _through:=0.
var _source:=NO_AIM

func release_shot()->void:
	_through=0.
	_landing=NO_AIM
	_source=NO_AIM

# Do not turn away to the next opponent while an arrow is still in flight.
# This local lens state never sets the native cursor or the selected monster.
func follow_shot(world:Node,g:Vector2i,speed:float,preparation:=.0)->void:
	if manual or world.camera_locked or world.reduced_motion or world.cam_preset!=0:return
	var from:Vector2i=world._dcss_grid
	var span:=g-from
	if maxi(absi(span.x),absi(span.y))<=1 or int(world.cells.get(g,{}).get("hv",0))!=2:return
	if _through>0. and from==_source and g!=target:
		if _landing==target or (_landing-from).length_squared()>=span.length_squared():return
	_source=from
	_landing=g
	_through=1./maxf(speed,2.)+.154+preparation
func follow_cast(world:Node,g:Vector2i,seconds:float)->void:
	follow_shot(world,g,2.)
	if _landing==g and _through>.0:_through=maxf(_through,seconds)

var _slide_velocity:=Vector3.ZERO
var _zoom_velocity:=0.

func reset()->void:
	release_shot()
	target=NO_AIM
	choosing=false
	lead=Vector3.ZERO
	pull=0.
	manual=false
	held=false
	_last_id=0
	_linger=0.
	_slide_velocity=Vector3.ZERO
	_zoom_velocity=0.

func take_over(world:Node)->void:
	if manual or world.cam_preset!=0:return
	manual=true
	release_shot()
	_linger=0.
	_zoom_velocity=0.
	_slide_velocity=Vector3.ZERO
	# Carry the current lens distance into the user's gesture to avoid a jump
	# when pinching halfway through a reveal.
	world._cam_dist+=pull
	world._goal_dist=minf(28.,world._goal_dist+pull)
	pull=0.

func _nearest(world:Node,rear:Vector2)->Vector2:
	var best:=INF
	var aim:=Vector2.ZERO
	var nearest:=0
	var melee:=false
	var front:=-INF
	var adjacent:=Vector2.ZERO
	for id:int in world._monsters:
		var md:Dictionary=world._monsters[id]
		if int(md.get("att",0))!=0 or bool(md.get("is_plant",false)):continue
		if world._dying_monsters.has(id) or world._missing_monsters.has(id):continue
		var g:Vector2i=md.grid
		var cell:Dictionary=world.cells.get(g,{})
		if int(cell.get("hv",0))!=2 or not cell.get("hm") is Dictionary:continue
		var cell_id:=int(cell.hm.get("id",0))
		if cell_id!=0 and cell_id!=id:continue
		var d:=Vector2(g-Vector2i(world._dcss_grid))
		var span:=maxf(absf(d.x),absf(d.y))
		if span<=1.:
			melee=true
			if d.dot(rear)>front:
				front=d.dot(rear)
				adjacent=d
			continue
		var priority:=span+.32*d.length()
		if id==_last_id:priority-=.35
		if id==world.selected_monster_id:priority-=.44
		if priority<best:
			best=priority
			nearest=id
			aim=d*float(world.TILE)
	if melee:
		_last_id=0
		return adjacent*float(world.TILE)
	_last_id=nearest
	return aim

# For a confirmed aim, solve the perspective projection at both feet and
# heads. Positive z is closer to the camera and needs more space under it.
# The margins protect the radial buttons, message log and top status strip.
static func _fit(x:float,z:float,foot:float,sp:float,cp:float,half:float,aspect:float)->float:
	var distance:=0.
	for h:float in [foot,foot+1.85]:
		var y:=z*sp-h*cp
		var width:=absf(x)/(aspect*half*.537)
		var height:=absf(y)/(half*(.508 if y>0. else .65))
		distance=maxf(distance,z*cp+h*sp+maxf(width,height))
	return distance

func update(world:Node,dt:float,yaw:float,pitch:float,base:float)->void:
	if _through>0.:
		_through-=dt
		if _through<=0. or manual or world.camera_locked or world.reduced_motion or world.cam_preset!=0 or world.hero_dead or world._dcss_grid!=_source or int(world.cells.get(_landing,{}).get("hv",0))!=2:
			release_shot()
	if held or (world.camera_locked and world.cam_preset==0):
		_zoom_velocity=0.
		_slide_velocity=Vector3.ZERO
		_linger=0.
		return
	var end:=Vector3.ZERO
	var extra:=0.
	var aimed:=false
	if not manual and not world.reduced_motion and world.cam_preset==0 and world._hero_initialized and not world.hero_dead:
		var right:=Vector2(cos(yaw),-sin(yaw))
		var rear:=Vector2(-right.y,right.x)
		# A kill may remove the victim from the map before the weapon lands.
		# Frame the swing actually being played until its follow-through ends.
		var actor:Vector2i=world._dcss_grid
		if world._hero_atk_active:
			_swing_grid=world._hero_atk_target_grid
			_linger=.153
		else:
			_linger=maxf(0.,_linger-dt)
		var offset:Vector2i=_swing_grid-actor
		var attacking:=_linger>0. and offset!=Vector2i.ZERO and offset.length_squared()<=8
		var d:=Vector2(offset)*float(world.TILE) if attacking else _nearest(world,rear)
		var point:=target if choosing or target!=NO_AIM else _landing
		aimed=point!=NO_AIM and int(world.cells.get(point,{}).get("hv",0))==2
		if aimed:
			d=Vector2(point-actor)*float(world.TILE)
			_linger=0.
		if aimed and maxf(absf(d.x),absf(d.y))>float(world.TILE):
			var x:=d.dot(right)
			var z:=d.dot(rear)
			var dolly:=z*.5+absf(z)*.139
			var slide:=x*(.50+.106*clampf(z/8.,-1.,1.))
			var pan:Vector2=right*slide+rear*dolly
			end=Vector3(pan.x,0.,pan.y)
			var view:Vector2=world.get_viewport().get_visible_rect().size
			var aspect:=maxf(1.,view.x/maxf(1.,view.y))
			var half:=tan(deg_to_rad(float(world._cam.fov))*.5)
			var sp:=sin(pitch)
			var cp:=cos(pitch)
			var dest:Vector3=world.grid_to_world(point.x,point.y)
			var dy:float=world._get_actor_stair_y(point,dest)-world._hero_world_pos.y
			var hero:=_fit(-slide,-dolly,-.55,sp,cp,half,aspect)
			var mark:=_fit(x-slide,z-dolly,dy-.55,sp,cp,half,aspect)
			extra=clampf(maxf(hero,mark)-base,0.,MAX_PULL)
		elif not d.is_zero_approx() and maxf(absf(d.x),absf(d.y))<=float(world.TILE):
			# Keep the front diagonal (including the ring at the feet)
			# above the message panel, with no change in magnification.
			var lift:float=maxf(0.,d.dot(rear)-1.56)*.82
			end=Vector3(rear.x*lift,0.,rear.y*lift)
		elif not d.is_zero_approx():
			var x:=d.dot(right)
			var z:=d.dot(rear)
			# Leave an inner region around the player completely stable.
			var slide:=signf(x)*maxf(0.,absf(x)-2.55)*.52
			var dolly:=signf(z)*maxf(0.,absf(z)-1.8)*(.632 if z>0. else .347)
			var shift:Vector2=(slide*right+dolly*rear).limit_length(6.5)
			end=Vector3(shift.x,0.,shift.y)
			# Solve the perspective inequalities for the feet and nameplate,
			# keeping enough space for the HUD, the action arc and the log.
			var viewport:Vector2=world.get_viewport().get_visible_rect().size
			var aspect:=viewport.x/maxf(1.,viewport.y)
			var tan_half:=tan(deg_to_rad(float(world._cam.fov))*.5)
			var dz:float=(d-shift).dot(rear)
			var depth:=dz*cos(pitch)
			var fit_x:=absf((d-shift).dot(right))/(tan_half*aspect*.572)+depth
			var fit_y:=(absf(dz*sin(pitch))+.48)/(tan_half*.591)+depth
			var fit_player:=absf(shift.dot(rear)*sin(pitch))/(tan_half*.536)-shift.dot(rear)*cos(pitch)
			extra=clampf(maxf(fit_player,maxf(fit_x,fit_y))-base,0.,8.35)
	else:
		_linger=0.
	# Closed-form critically damped response. No initial snap on a new
	# target, and a fixed horizontal field of view during manual control.
	var rate:=11.85 if aimed else (8.6 if extra>pull else 7.95)
	var fade:=exp(-rate*dt)
	var shift:=lead-end
	var advance:=(_slide_velocity+shift*rate)*dt
	lead=end+(shift+advance)*fade
	_slide_velocity=(_slide_velocity-advance*rate)*fade
	var remaining:=pull-extra
	var step:=(_zoom_velocity+remaining*rate)*dt
	pull=clampf(extra+(remaining+step)*fade,0.,MAX_PULL)
	_zoom_velocity=(_zoom_velocity-step*rate)*fade
	if lead.length_squared()<.000004 and end.is_zero_approx():lead=Vector3.ZERO
	if pull<.002 and extra==0.:pull=0.
