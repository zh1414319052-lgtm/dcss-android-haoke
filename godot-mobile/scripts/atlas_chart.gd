extends Control
## Two viewports over the same coordinates. The local view follows the hero.
## The sheet view fits the explored outline, then zooms around the fingers.
const Key=preload("res://scripts/atlas_key.gd")
const Art=preload("res://scripts/ember_art.gd")
const LandShader=preload("res://shaders/atlas_terrain.gdshader")
signal picked(g:Vector2i)
var game:Node
var full:=false
var terrain:Control
var overlay:Control
var step:=12.
var zero:=Vector2.ZERO
var center:=Vector2.ZERO
var fit:=1.
var zoom:=1.
var selected:=Key.NONE
var _pointers:Dictionary={}
var _initial:=Vector2.ZERO
var _dragged:=false
var _hits:Dictionary={}
var _sites:Array=[]
var _labels:Dictionary={}
var _key_state:ShaderMaterial

func install(controller:Node,large:bool)->void:
	game=controller
	full=large
	mouse_filter=Control.MOUSE_FILTER_STOP if full else Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	terrain=Art.fill(self)
	terrain.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_key_state=ShaderMaterial.new()
	_key_state.shader=LandShader
	terrain.material=_key_state
	terrain.draw.connect(_paint)
	overlay=Art.fill(self)
	overlay.draw.connect(_symbols)
	resized.connect(refresh)
	if full:gui_input.connect(_gesture)

func cancel()->void:
	_pointers.clear()
	_dragged=false

func whole()->void:
	zoom=1.
	refresh()

func at(g:Vector2i)->Vector2:
	return zero+(Vector2(g)+Vector2(.5,.5))*step

func focus(g:Vector2i)->void:
	center=Vector2(g)+Vector2(.5,.5)
	zoom=clampf(23./maxf(fit,1.),1.45,4.)
	refresh()

func scale_at(factor:float,pivot:Vector2)->void:
	var grid:=(pivot-zero)/step
	var next:=clampf(zoom*factor,1.,maxf(1.3,minf(6.,78./fit)))
	center=grid-(pivot-size*.5)/(fit*next)
	zoom=next
	refresh()

func refresh()->void:
	if not is_inside_tree() or not is_instance_valid(terrain) or size.x<60. or size.y<60. or not game or not game._in_game:return
	var w:Node=game._world
	var chart=w.chart
	chart.sync(w)
	var r:=Rect2(chart.bounds)
	if not r.has_area():r=Rect2(Vector2(w._dcss_grid),Vector2.ONE)
	var span:=(size-Vector2.ONE*(68. if full else 22.))/r.size
	fit=clampf(floorf(minf(span.x,span.y)),1.,36. if full else 18.)
	if full:
		if zoom<=1.001:
			center=r.get_center()
			zoom=1.
		step=fit*zoom
		var extra:=Vector2(1.,1.)*1.5
		center=center.clamp(r.position-extra,r.end+extra)
	else:
		step=clampf(fit,7.,18.)
		center=Vector2(w._dcss_grid)+Vector2(.5,.5)
		# Keep the whole known wing in view before the floor grows too large.
		var pad:=((size-Vector2(21.,21.))/step)*.5
		for axis in 2:
			if r.size[axis]<=pad[axis]*2.:
				center[axis]=clampf(center[axis],r.end[axis]-pad[axis],r.position[axis]+pad[axis])
			else:
				center[axis]=clampf(center[axis],r.position[axis]+pad[axis],r.end[axis]-pad[axis])
	zero=(size*.5-center*step).round()
	_key_state.set_shader_parameter("pitch",step)
	_hits.clear()
	terrain.queue_redraw()
	overlay.queue_redraw()
	queue_redraw()

func _paint()->void:
	if game and game._in_game:game._world.chart.draw_land(terrain,zero,step)

func _draw()->void:
	if not game or size.x<20.:return
	var r:=Rect2(Vector2.ZERO,size)
	Art.gradient(self,r,Color("0d1d2c"),Color("06101b"))
	var sep:=54. if full else 24.
	var mid:=size*.5
	var grid:=Color("88bab912")
	for x in range(int(fmod(mid.x,sep)),int(size.x),int(sep)):draw_line(Vector2(x,0),Vector2(x,size.y),grid)
	for y in range(int(fmod(mid.y,sep)),int(size.y),int(sep)):draw_line(Vector2(0,y),Vector2(size.x,y),grid)
	var radius:=minf(size.x,size.y)*.46
	for r0 in [.42,.72,1.]:draw_arc(mid,radius*r0,0.,TAU,96,Color("90c4d017"),1.25,true)
	for i in 8:
		var ray:=Vector2.from_angle(i*PI*.25)
		draw_line(mid,mid+ray*radius,Color("8dc8d21b"),1.,true)
		if full:
			var a:=mid+ray*radius*(.73 if i%2==0 else .4)
			var b:=mid+ray.orthogonal()*radius*.087
			draw_colored_polygon(PackedVector2Array([mid,a,b]),Color("b1dbdd09"))
	if full:
		for j in range(0,60):
			var d:=Vector2.from_angle(j*TAU/60.)
			draw_line(mid+d*radius,mid+d*(radius-(10. if j%5==0 else 4.)),Color("efd39d34"),1.,true)
		draw_rect(r.grow(-1.),Color("ae8e565d"),false,1.5)
		for v:Vector2 in [Vector2(1,1),Vector2(1,-1),Vector2(-1,-1),Vector2(-1,1)]:
			var tip:=mid+(mid-Vector2(7,7))*v
			draw_line(tip,tip-Vector2(26.*v.x,0),Art.GOLD,1.5)
			draw_line(tip,tip-Vector2(0,26.*v.y),Art.GOLD,1.5)

func _north(o:Control)->void:
	var p:=Vector2(50,65) if full else Vector2(15,16)
	var r:=22. if full else 9.
	o.draw_arc(p,.78*r,0.,TAU,28,Color(Art.GOLD,.53),1.,true)
	for i in 4:
		var v:=Vector2.from_angle(PI*.5*(i-1))
		var a:=p+v*r*(1.38 if i%2==0 else 1.)
		o.draw_colored_polygon(PackedVector2Array([p+v.orthogonal()*r*.23,a,p-v.orthogonal()*r*.23]),Art.GOLD if i==0 else Color("a19a80"))
	o.draw_circle(p,.18*r,Key.DARK)
	if full:Art.middle(o,Key.say("北","N"),Rect2(26,6,48,26),18,Art.GOLD)

func _symbols()->void:
	if not game or not game._in_game or not is_instance_valid(overlay):return
	var w:Node=game._world
	var map=w.chart
	var r:=Rect2(Vector2.ZERO,size)
	var hero:Vector2i=w._dcss_grid
	var pos:=at(hero)
	var footprint:=Vector2.ONE*step
	var o:=overlay
	var badges:Dictionary={}
	_hits.clear()
	_sites.clear()
	_labels.clear()
	for g:Vector2i in map.live:
		var c:Dictionary=w.cells.get(g,{})
		if int(c.get("hv",0))<2 or not r.grow(step).has_point(at(g)):continue
		if c.get("hc") is Dictionary:
			var shade:Color=w._cloud_theme_color(str(c.hc.get("k","smoke")))
			o.draw_rect(Rect2(at(g)-footprint*.5,footprint),Color(shade,.71 if c.hc.get("dmg",false) else .35))
		var mon:String=map.actor(c)
		if mon!="":badges[g]=mon
		elif game._is_pickable_item(c.get("hi")) and g!=hero and not map.marks.has(g):
			Key.badge(o,at(g),"item",clampf(step*.31,2.9,7.1))
	for g:Vector2i in w.get_marked_wall_grids():
		if map.known.has(g) and r.has_point(at(g)):Key.badge(o,at(g),"mark",clampf(step*.39,3.,9.))
	for g:Vector2i in map.marks:
		var k:String=map.marks[g]
		if k in Key.WAYPOINTS:continue
		var p:=at(g)
		if not r.has_point(p) or g==hero or badges.has(g):continue
		var small:bool=k in ["trap","fountain","statue"]
		var rad:=clampf(step*.47,3. if small else 6.,7. if small else 13.)
		if full and not small and step>=8.:rad=maxf(rad,9.)
		Key.badge(o,p,k,rad)
		if not small:_hits[g]=p
	# A landmark under the hero is displayed on a short leader.
	var player_r:=clampf(step*.56,12. if full else 7.,17. if full else 10.)
	if r.grow(-player_r).has_point(pos):
		_sites.append(pos)
		Key.badge(o,pos,"hero",player_r)
	# On a tightly packed floor an adjacent threat must still be readable.
	for g:Vector2i in badges:
		if g!=hero:
			Key.badge(o,at(g),badges[g],clampf(step*.40,3.7,11.))
			_sites.append(at(g))
	for kind in ["stairs_down","stairs_up","escape_up"]:
		for g:Vector2i in map.sites.get(kind,[]):
			_stair(o,g,kind,g==hero or badges.has(g))
	if full and selected!=Key.NONE and map.known.has(selected):
		var a:=at(selected)
		if r.has_point(a):
			var b:=maxf(19.,step*.68)
			var col:Color=Key.hue(map.marks.get(selected,"hero"))
			for i in 4:
				o.draw_arc(a,b,(.075+i*.5)*PI,(.425+i*.5)*PI,12,Key.DARK,5.,true)
				o.draw_arc(a,b,(.075+i*.5)*PI,(.425+i*.5)*PI,12,col,2.6,true)
	if full and zoom<=1.001 and _pointers.is_empty():
		var prior:=Rect2()
		if selected!=hero and map.marks.has(selected) and map.marks[selected] in Key.WAYPOINTS:
			var kind:String=map.marks[selected]
			prior=_tag(o,selected,Key.title(kind),Key.hue(kind),Rect2())
			if prior.has_area():_labels[selected]=prior
		var pin:=_tag(o,hero,Key.say("你在这里","You are here"),Key.HERO,prior)
		if pin.has_area():_labels[hero]=pin
	var compass:=Vector2(50,65) if full else Vector2(15,16)
	var clear:bool=not map.known.has(Vector2i(((compass-zero)/step).floor()))
	for mark:Vector2 in _sites:
		if mark.distance_to(compass)<(54. if full else 28.):clear=false
	if clear:_north(o)

func _tag(o:Control,g:Vector2i,text:String,tint:Color,avoid:Rect2)->Rect2:
	# Only use the empty margin outside the explored drawing. Never cover
	# a door, another stair, or a foe with a caption.
	var anchor:Vector2=_hits.get(g,at(g))
	var area:=Rect2(Vector2.ZERO,size).grow(-13.)
	if not area.has_point(anchor):return Rect2()
	var map=game._world.chart
	var width:=maxf(94.,Art.Bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+32.)
	var extent:=Vector2(width,40.)
	var side:=1. if anchor.x>size.x*.5 else -1.
	for gap:float in [39.,71.,116.,159.]:
		for sign0:float in [side,-side]:
			for offset:float in [0.,-50.,50.]:
				var mid:=anchor+Vector2(sign0*(gap+width*.5),offset)
				var box:=Rect2((mid-extent*.5).round(),extent)
				if not area.encloses(box) or box.intersects(avoid.grow(9.)) or box.intersects(Rect2(10,10,76,97)):continue
				var start:=Vector2i(((box.position-zero-Vector2(9.,9.))/step).floor())
				var end:=Vector2i(((box.end-zero+Vector2(9.,9.))/step).ceil())
				var free:=true
				for x in range(start.x,end.x):
					for y in range(start.y,end.y):
						if map.known.has(Vector2i(x,y)):
							free=false
							break
					if not free:break
				if not free:continue
				var tip:=mid-Vector2(sign0*width*.5,0.)
				var begin:=anchor+anchor.direction_to(tip)*20.
				o.draw_line(begin,tip,Key.DARK,3.7,true)
				o.draw_line(begin,tip,tint,1.5,true)
				Art.Frame._metal(o,box,8.,Color(tint,.87),Color(tint,.57))
				Art.Frame._metal(o,box.grow(-1.4),7.,Color("14283b"),Color("08121e"))
				Art.middle(o,text,box,20,tint)
				o.draw_circle(tip,3.1,tint,true,-1.,true)
				return box
	return Rect2()

func _stair(o:Control,g:Vector2i,k:String,occupied:bool)->void:
	var p:=at(g)
	var radius:=clampf(step*.6,12. if full else 8.,17. if full else 10.)
	var inset:=Vector2.ONE*(radius+3.)
	var pad:=size*.5-inset
	if pad.x<0. or pad.y<0.:return
	var d:=p-size*.5
	if not full and not Rect2(Vector2.ZERO,size).has_point(p):
		# Bearings are relative to the player, even at the edge of a floor.
		d=p-at(game._world._dcss_grid)
		var f:=maxf(absf(d.x)/pad.x,absf(d.y)/pad.y)
		if f>0.:d*=maxf(1.,1.1/f)
	var edge:=maxf(absf(d.x)/pad.x,absf(d.y)/pad.y)
	if edge>1. and full and not Rect2(Vector2.ZERO,size).has_point(p):return
	var here:=size*.5+d/maxf(1.,edge)
	if edge>1. and not full:here-=d.normalized()*3.25
	var real:=here
	var restricted:=occupied and edge<=1.
	for i in 18:
		var hit:=restricted and i==0
		for other:Vector2 in _sites:
			if here.distance_squared_to(other)<pow(radius*2.07,2):hit=true
		if not hit:break
		var unit:=Vector2.from_angle((i-2)*TAU/8.)
		here=(real+unit*radius*(2.46+floorf(i/8.)*1.24)).clamp(inset,size-inset)
	_sites.append(here)
	if real.distance_to(here)>2. and edge<=1.:
		var ray:=(here-real).normalized()
		var line:=real+ray*(minf(step*.54,radius) if occupied else 0.)
		o.draw_line(line,here,Key.DARK,4.,true)
		o.draw_line(line,here,Key.hue(k),1.8,true)
		if not occupied:o.draw_circle(real,2.,Key.hue(k))
	if edge>1. and not full:
		var dir:=d.normalized()
		var tip:=here+dir*(radius+3.)
		o.draw_colored_polygon(PackedVector2Array([tip-dir.orthogonal()*4.,tip+dir*4.,tip+dir.orthogonal()*4.]),Key.hue(k))
		o.draw_circle(here,radius+2.,Color(Key.DARK,.8))
	Key.badge(o,here,k,radius)
	_hits[g]=here

func _pick(p:Vector2)->void:
	for g:Vector2i in _labels:
		if _labels[g].has_point(p):
			picked.emit(g)
			return
	var target:=Vector2i(((p-zero)/step).floor())
	var best:=clampf(step*.7,17.,23.)
	for g:Vector2i in _hits:
		var distance:=p.distance_to(_hits[g])
		if distance<best:
			target=g
			best=distance
	if game._world.chart.known.has(target):picked.emit(target)

func _gesture(e:InputEvent)->void:
	if e is InputEventMouseButton:
		if e.device==InputEvent.DEVICE_ID_EMULATION:return
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			scale_at(1.33 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .75,e.position)
		elif e.button_index==MOUSE_BUTTON_LEFT:_pointer(-1,e.position,e.pressed,false)
	elif e is InputEventMouseMotion and e.device!=InputEvent.DEVICE_ID_EMULATION:_motion(-1,e.position)
	elif e is InputEventScreenTouch:_pointer(e.index,e.position,e.pressed,e.canceled)
	elif e is InputEventScreenDrag:_motion(e.index,e.position)
	else:return
	accept_event()

func _pointer(id:int,p:Vector2,pressed:bool,canceled:bool)->void:
	if pressed:
		_initial=p
		_dragged=not _pointers.is_empty()
		_pointers[id]=p
	elif _pointers.erase(id):
		if _pointers.is_empty():
			if not _dragged and not canceled and p.distance_to(_initial)<13.:_pick(p)
			elif zoom<=1.001:overlay.queue_redraw()

func _motion(id:int,p:Vector2)->void:
	if not _pointers.has(id):return
	var old:Vector2=_pointers[id]
	if not _dragged and p.distance_to(_initial)<9.:return
	_dragged=true
	if _pointers.size()==1:
		if zoom>1.:
			center-=(p-old)/step
			refresh()
	elif _pointers.size()==2:
		var other:Vector2=_pointers.values()[1 if _pointers.keys()[0]==id else 0]
		var dist:=old.distance_to(other)
		if dist>16.:
			scale_at(p.distance_to(other)/dist,(old+other)*.5)
			center-=(p-old)*.5/step
			refresh()
	_pointers[id]=p
