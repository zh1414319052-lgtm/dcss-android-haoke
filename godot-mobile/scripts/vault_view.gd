extends Control
## UI-free view for a landscape screenshot. All commands stay in the game
## controller. The touch that brings the HUD back must not also issue a step.
const Gallery:=preload("res://scripts/vault_gallery.gd")
var _game:Node
var _hint:Label
var _fade:Tween
var _back_quits:=false
var _start:Vector2
var _dragged:=false
var _points:Dictionary={}
var _zoom:=0.

func attach(controller:Node)->void:
	_game=controller
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint=Gallery.tag("",21,Color("ffefd2"),true)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left=-329.
	_hint.offset_right=329.
	_hint.offset_top=-126.
	_hint.offset_bottom=-64.
	_hint.add_theme_constant_override("outline_size",6)
	_hint.add_theme_color_override("font_outline_color",Color("061321"))
	add_child(_hint)
	hide()
	set_process_input(false)

func enter()->void:
	if visible or not _game._in_game or _game._is_dead or _game._input_mode!=1 or _game._menu_overlay.visible:
		return
	if not _game._turns.open() or _game._turns.forced:return
	_game._turns.release_all()
	_game._close_hud_popups()
	_game._play_hud.hide()
	_game._world_overlay.hide()
	_back_quits=get_tree().quit_on_go_back
	get_tree().quit_on_go_back=false
	_points.clear()
	_hint.text="轻触画面返回" if _game._world.camera_locked else "滑动环顾   ·   双指缩放   ·   轻触返回"
	_hint.modulate.a=1.
	if is_instance_valid(_fade):_fade.kill()
	_fade=create_tween()
	_fade.tween_interval(1.33)
	_fade.tween_property(_hint,"modulate:a",0.,.52)
	show()
	set_process_input(true)

func leave()->void:
	if not visible:return
	_points.clear()
	set_process_input(false)
	hide()
	get_tree().quit_on_go_back=_back_quits
	_game._play_hud.visible=_game._in_game and not _game._is_dead
	_game._world_overlay.show()
	_game._world_overlay.queue_redraw()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if visible and is_inside_tree() and _game:leave()

func _press(id:int,p:Vector2,down:bool,cancelled:=false)->void:
	if down:
		_points[id]=p
		if _points.size()==1:
			_start=p
			_dragged=false
			_zoom=0.
		else:
			_dragged=true
			_zoom=_span()
	elif _points.has(id):
		_points.erase(id)
		if not cancelled and not _dragged and p.distance_to(_start)<14. and _points.is_empty():leave()

func _span()->float:
	var points:=_points.values()
	return Vector2(points[0]).distance_to(points[1]) if points.size()>1 else 0.

func _move(id:int,p:Vector2)->void:
	if not _points.has(id):return
	var d:Vector2=p-_points[id]
	_points[id]=p
	if _points.size()>1:
		var distance:=_span()
		if _zoom>10.:_game._world.zoom_camera((_zoom-distance)*.025)
		_zoom=distance
	elif _dragged or p.distance_to(_start)>=12.:
		_dragged=true
		_game._world.orbit_camera(d.x,d.y)

func _input(ev:InputEvent)->void:
	if not visible:return
	get_viewport().set_input_as_handled()
	if ev is InputEventScreenTouch:
		_press(ev.index,ev.position,ev.pressed,ev.canceled)
	elif ev is InputEventScreenDrag:
		_move(ev.index,ev.position)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		leave()
	elif not OS.get_name() in ["Android","iOS"]:
		if ev is InputEventMouseButton:
			if ev.button_index==MOUSE_BUTTON_LEFT:_press(-1,ev.position,ev.pressed)
			elif ev.pressed and ev.button_index==MOUSE_BUTTON_WHEEL_UP:_game._world.zoom_camera(-.9)
			elif ev.pressed and ev.button_index==MOUSE_BUTTON_WHEEL_DOWN:_game._world.zoom_camera(.9)
		elif ev is InputEventMouseMotion:_move(-1,ev.position)
