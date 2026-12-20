extends RefCounted
# All rectangles are in the stretched viewport's own canvas units. Action
# buttons can be independently scaled, and the log can be open or folded.
static func reserve(g:Node)->Array[Rect2]:
	var out:Array[Rect2]=[]
	var t:Node=g._turns
	for item:Control in [g._status_crest.get_parent() if is_instance_valid(g._status_crest) else null,g._btn_sys_menu.get_parent(),g._minimap_panel,g._btn_map_chip,
			g._target_bar,g._target_info_panel,g._prompt_bar,g._danger_banner,g._log_panel,
			t.pad,t.left,t.round_label,t.plate,g._trail.button if is_instance_valid(g._trail) else null]:
		if is_instance_valid(item) and item.is_visible_in_tree():out.append(item.get_global_rect().grow(6.))
	for b:Button in t.actions:
		if b.is_visible_in_tree():out.append(b.get_global_rect().grow(4.))
	return out

static func place(origin:Vector2,dimensions:Vector2,bounds:Vector2,occupied:Array[Rect2])->Rect2:
	var size:=dimensions.ceil()
	var start:=Vector2(origin.x-size.x*.5,origin.y-size.y)
	var pitch:=size+Vector2(8,5)
	var lower:=Vector2(10.,12.)
	var upper:=bounds-size-Vector2(10.,12.)
	var best:=Rect2(start.clamp(lower,upper).round(),size)
	var score:=INF
	# Most plaques fit immediately. Search a few directions for close groups.
	for offset:Vector2 in [Vector2.ZERO,Vector2.UP,Vector2.LEFT,Vector2.RIGHT,
			Vector2(-1,-1),Vector2(1,-1),Vector2(0,-2),Vector2(-1,1),Vector2(1,1),
			Vector2(0,2),Vector2(-2,0),Vector2(2,0),Vector2(0,-3),Vector2(0,-4)]:
		var box:=Rect2((start+pitch*offset).clamp(lower,upper).round(),size)
		var cost:=box.position.distance_squared_to(start)*.0001
		for old:Rect2 in occupied:
			if old.intersects(box):cost+=old.intersection(box).get_area()
			if cost>=score:break
		if cost<score:
			best=box
			score=cost
			if score<.051:break
	occupied.append(best.grow(3.))
	return best

static func mark(c:Control,anchor:Vector2,box:Rect2,tint:Color,top:bool)->void:
	var p:=anchor.clamp(box.position,box.end)
	var d:=p.distance_to(anchor)
	if d>6. and d<199.:
		c.draw_line(p,anchor,Color("040a11c4"),3.4,true)
		c.draw_line(p,anchor,Color(tint,.82),1.39,true)
		c.draw_circle(anchor,2.75,tint,true,-1.,true)
	elif top and d<6.:
		var stem:=box.get_center().x
		var y:=box.end.y+1.
		c.draw_colored_polygon(PackedVector2Array([Vector2(stem-4.,y),Vector2(stem+4.,y),Vector2(stem,y+5.5)]),tint)

# Protect actual actor silhouettes before placing any name, including a
# neighbour's. Use the same canvas coordinates as camera aim and picking.
static func guard_actors(w:Node,actors:Array,bounds:Vector2,reserved:Array[Rect2])->void:
	var eye:Camera3D=w._cam
	if not eye or actors.is_empty():return
	var axis:=eye.global_basis.x
	var view:=Rect2(Vector2.ZERO,bounds)
	for row:Dictionary in actors:
		if row.get("behind",false) or not w._monsters.has(row.id):continue
		var md:Dictionary=w._monsters[row.id]
		var p:Vector3=md.pos
		if eye.is_position_behind(p):continue
		var chest:=p+Vector3.UP*(float(md.height)*.52)
		if eye.is_position_behind(chest):continue
		var b:=eye.unproject_position(chest)
		var width:=clampf(b.distance_to(eye.unproject_position(chest+axis*float(md.radius))),18.,84.)
		var feet:=eye.unproject_position(p)
		var head:Vector2=row.screen
		var top:=minf(head.y+6.,b.y-width*.61)
		var bottom:=maxf(feet.y+6.,b.y+width*.74)
		var body:=Rect2(Vector2(minf(feet.x,head.x)-width,top),Vector2(width*2.+absf(feet.x-head.x),bottom-top))
		if view.intersects(body):reserved.append(body)

static func hero_space(w:Node)->Rect2:
	if w.is_first_person() or not w._hero_initialized:return Rect2()
	var eye:Camera3D=w._cam
	var p:Vector3=w._hero_world_pos
	var up:=p+Vector3.UP*1.57
	if not eye or eye.is_position_behind(p) or eye.is_position_behind(up):return Rect2()
	var a:=eye.unproject_position(p)
	var b:=eye.unproject_position(up)
	var span:=.37*clampf(a.distance_to(b),58.,228.)
	if w.is_top_down():span=29.
	return Rect2(Vector2(b.x-span,b.y-span*.69),Vector2(span*2.,maxf(span*1.74,a.y-b.y+span*.91)))
