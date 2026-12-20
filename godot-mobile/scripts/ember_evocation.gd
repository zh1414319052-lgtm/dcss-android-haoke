extends RefCounted
## Presentation timeline. Damage/kill packets can precede the release by one
## or several visual pauses in Crawl. Buffer the *presentation*, never input.
const Batch=preload("res://scripts/ember_spell_batch.gd")
const Art=preload("res://scripts/ember_wands.gd")
const NO:=Vector2i(-9999,-9999)
const UP:=Vector3.UP
const CORE:=Color("fff6cf")
const ICE:=Color("4dbbff")
const SKY:=Color("a1fcff")
const EMBER:=Color("ff4a0b")
const GOLD:=Color("ffb32b")
const ROSE:=Color("ff4199")
const DEVICE:={"thunder":"7eebff","flood":"57d9ff","gravity":"ba74ff","mirror":"f3acfa","tremor":"ffb354","condense":"8bf5ef","beasts":"ff8e51","spiders":"a3e776","horn":"ff6745"}
var w:Node3D
var b:=Batch.new()
var active:Array[Dictionary]=[]
var waiting:Dictionary={}
var impacts:Dictionary={}
var wand:=""
var marker:=NO
var focus:OmniLight3D
var aimed_for:=.0
var _last_subject:=0
var _last_aim:=NO
var _last_age:=1.
var cast_count:=0
var end_count:=0
var landed_frame:=0
var _focus_energy:=.0
var _focus_point:=Vector3.ZERO
var _focus_color:=Color.WHITE
var _lens:=.0

func setup(world:Node3D)->void:
	w=world
	b.setup(w)
	focus=OmniLight3D.new()
	focus.name="LiveRelicLight"
	focus.omni_range=5.3
	focus.omni_attenuation=1.6
	focus.light_specular=.58
	focus.shadow_enabled=false
	focus.visible=false
	w.add_child(focus)

func reset()->void:
	wand=""
	marker=NO
	aimed_for=.0
	active.clear()
	waiting.clear()
	impacts.clear()
	_last_subject=0
	_last_aim=NO
	_last_age=1.
	b.clear()
	if is_instance_valid(focus):focus.hide()

func sight(id:String,point:=NO)->void:
	if id not in Art.SPEC:id=""
	if id!=wand:aimed_for=.0
	wand=id
	marker=point
	if wand=="charm" and point!=NO and seen(point):
		_last_subject=w.get_live_monster_id_at_grid(point)
		_last_aim=point
		_last_age=.0

func awaiting_impact()->bool:
	if not waiting.is_empty():return true
	for m in active:
		if not m.self_use and m.age<m.end+.101:return true
	return false

# Only let visible tiles of an aimed ray lower foreground masonry. The target
# remains in the core's grid, and cancelling immediately gives the view back.
func corridor(vault:Node,eye:Vector3,targets:Dictionary)->void:
	var goal:=marker if not wand.is_empty() else NO
	if goal==NO:
		for k in waiting:
			goal=waiting[k].aim
			break
	if goal==NO and not active.is_empty():
		var m:=active.back() as Dictionary
		if not m.self_use and m.pin and m.age<m.end+.14:goal=m.goal
	if goal==NO or not seen(goal):return
	var src:Vector2i=w._dcss_grid
	var d:=goal-src
	var n:=maxi(absi(d.x),absi(d.y))
	if n<2 or n>12:return
	for i in range(1,n):
		var k:=src+Vector2i((Vector2(d)*(float(i)/n)).round())
		if not seen(k):break
		if not w._is_wall_feat(str(w.cells.get(k,{}).get("hf",""))):
			vault._open_view(world(k)+UP*.449,eye,.95,targets)

func _subject(m:Dictionary)->Dictionary:
	var mid:=int(m.subject)
	if not mid or not w._monsters.has(mid) or w._missing_monsters.has(mid) or w._dying_monsters.has(mid):return {}
	var md:Dictionary=w._monsters[mid]
	if not seen(md.grid) or w.get_live_monster_id_at_grid(md.grid)!=mid:return {}
	var hm=w.cells.get(md.grid,{}).get("hm")
	if not hm is Dictionary or int(hm.get("id",mid))!=mid:return {}
	return md

func seen(g:Vector2i)->bool:
	return g==w._dcss_grid or int(w.cells.get(g,{}).get("hv",0))==2

func world(g:Vector2i)->Vector3:
	return w.grid_to_world(g.x,g.y)

func _aim_position(g:Vector2i)->Vector3:
	var p:=world(g)+UP*.68
	var id:int=w.get_live_monster_id_at_grid(g)
	if id and w._monsters.has(id):
		var m:Dictionary=w._monsters[id]
		p.y=(m.pos as Vector3).y+clampf(float(m.height)*.59,.36,1.52)
	return p

func _hand(dir:Vector3)->Vector3:
	var hero:Vector3=w._hero_world_pos
	if b.fp:
		return b.camera-b.eye*1.27+b.right*.36-b.up*.21
	var hand:Node3D=w._hero_axe_node
	var p:=hero+UP*1.14
	if is_instance_valid(hand) and hand.is_inside_tree():
		var h:=hand.global_position
		if h.distance_squared_to(hero)<4.7 and h.y>hero.y+.27:p=h+UP*.17
	return p+dir*.38+UP*.22

# This event contains damage already applied by the beam. Keep the normal
# combat bolt bookkeeping so a death is shown together with its own number.
func reserve(fx:Dictionary,at:Vector3,g:Vector2i,mid:int,tint:Color)->Dictionary:
	var serial:=int(fx.get("cast",0))
	var id:=str(fx.get("art",""))
	if not waiting.has(serial):
		waiting[serial]={"key":id,"age":.0,"aim":g}
		w._soundscape.begin_power(id,"wand")
		if seen(g):
			w.play_hero_cast_anim(at,0,"@relic")
			w._encounter.follow_shot(w,g,2.)
	var c:Color=palette(id) if id in Art.SPEC or id in DEVICE else tint
	var m:={"relic":serial,"school":int(fx.get("elem",0)),"dg":g,"from":w._hero_world_pos+UP,"to":at,
		"col":c,"t":.0,"speed":.0,"mid":mid,"hero":false,"damage":int(fx.get("dmg",0)),"linger":.0}
	w._active_bolts.append(m)
	return m

func ready(m:Dictionary,dt:float)->bool:
	m.linger=float(m.linger)+dt
	return (impacts.has(m.relic) and float(impacts[m.relic])<=.0) or m.linger>=1.23

static func palette(id:String)->Color:
	if id in Art.SPEC:return Art.color(id)
	if id in DEVICE:return Color(DEVICE[id])
	match id:
		"heal","cure","ambrosia","resist","enlighten":return Color("59ffaf")
		"magic","blink","teleport","veil","cancel","silence","fog":return Color("65e1ff")
		"fear","expose","torment","mutate","summon","attract","flux":return Color("d26bff")
		"immolate","rage","might","quad","brand","noise":return Color("ff7642")
		"venom","bark":return Color("ade963")
		"butterflies","moonshine":return Color("ff97bb")
	return Color("ffcd65")

func release(fx:Dictionary)->void:
	if w.hero_dead or not w._hero_initialized:return
	var id:=str(fx.get("art",""))
	var serial:=int(fx.get("cast",0))
	if id.is_empty() or serial<=0 or impacts.has(serial):return
	var src:=Vector2i(int(fx.ax),int(fx.ay))
	var dst:=Vector2i(int(fx.dx),int(fx.dy))
	var via:=str(fx.via)
	var is_self:=via in ["potion","scroll"] or (via=="device" and dst==src)
	var info:Dictionary=waiting.get(serial,{})
	waiting.erase(serial)
	var warmup:=minf(.172,info.get("age",.0))
	var pin:=seen(dst)
	if not pin and not is_self:
		dst=src
	var point:=_aim_position(dst)
	var origin:Vector3=w._hero_world_pos
	if not is_self and int(fx.get("result",0))>0:
		for bullet:Dictionary in w._active_bolts:
			if bullet.get("relic",-1)==serial and bullet.dg==dst:point=bullet.to
	var dir:=Vector3(point.x-origin.x,.0,point.z-origin.z).normalized()
	if is_self or dir.length_squared()<.02:dir=Vector3(sin(w._hero_yaw),0.,cos(w._hero_yaw))
	var side:=dir.cross(UP)
	var span:=float((dst-src).length())
	var wind:=.151 if id not in ["iceblast","charm","gravity","flood"] else .192
	var travel:=clampf(.131+.034*span,.156,.372)
	if id in ["thunder","light","mindburst"]:travel=.092
	if w.reduced_motion:
		wind=.038
		travel=.14
		warmup=.0
	if is_self:
		travel=.0
		wind=.12 if not w.reduced_motion else .028
	var cells:Array[Vector3]=[]
	for loc in fx.get("marks",[]):
		var g:=Vector2i(int(loc[0]),int(loc[1]))
		if seen(g):cells.append(_aim_position(g))
	var trail:Array[Vector3]=[]
	for loc in fx.get("route",[]):
		var g:=Vector2i(int(loc[0]),int(loc[1]))
		if not seen(g) or g==dst:break
		trail.append(world(g))
	var tint:=palette(id)
	var subject:=0
	if id=="charm" and int(fx.get("result",0))==1 and pin:
		subject=w.get_live_monster_id_at_grid(dst)
		if _last_aim==dst and _last_age<.54 and _last_subject:subject=_last_subject
	var stamp:={"id":id,"via":via,"serial":serial,"age":warmup,"wind":wind,"flight":travel,"end":wind+travel,
		"pin":pin,"self_use":is_self,"subject":subject,"source":src,"goal":dst,"point":point,"origin":origin,
		"start":Vector3.ZERO,"dir":dir,"side":side,"result":int(fx.get("result",0)),"ground":bool(fx.get("ground",false)),
		"tint":tint,"marks":cells,"route":trail,"struck":false,"launched":false,"salt":fposmod(float(serial)*.73417,.97)}
	cast_count+=1
	if active.size()>=3:active.pop_front()
	active.append(stamp)
	impacts[serial]=wind+travel-warmup
	if not is_self and pin:
		if info.is_empty():w.play_hero_cast_anim(point,0,"@relic")
		w._encounter.follow_cast(w,dst,wind+travel-warmup+.58)
	if is_self and via=="device" and info.is_empty():w.play_hero_cast_anim(Vector3.ZERO,0,"@relic")
	sight("")
	if info.is_empty():w._soundscape.begin_power(id,via)

func _illuminate(p:Vector3,c:Color,energy:float)->void:
	if energy<=_focus_energy:return
	_focus_point=p
	_focus_color=c
	_focus_energy=energy

func _contact(m:Dictionary)->void:
	m.struck=true
	end_count+=1
	landed_frame=Engine.get_process_frames()
	if m.pin or m.self_use:w._soundscape.contact(m.id,m.self_use,m.result,m.ground,m.marks.size())
	if not m.pin or m.self_use:return
	var id:=str(m.id)
	var p:Vector3=m.point
	if m.result<0:
		w._feedback(p+UP*.83,"未生效",Color("fad697"),.76,false)

func tick(dt:float)->void:
	if not w._hero_initialized or w.hero_dead:
		if b.drawn or not active.is_empty() or not waiting.is_empty() or wand!="":reset()
		return
	if _last_age<=.55:_last_age+=dt
	if not impacts.is_empty():
		for k in impacts.keys():
			impacts[k]-=dt
			if impacts[k]< -1.5:impacts.erase(k)
	if active.is_empty() and waiting.is_empty() and wand.is_empty():
		if b.warm<2:b.prime(w)
		elif b.drawn:b.clear()
		if focus.visible:focus.hide()
		return
	b.begin(w)
	_focus_energy=.0
	if wand!="":
		aimed_for+=dt
		var aim:=_aim_position(marker) if marker!=NO and seen(marker) else (w._hero_world_pos as Vector3)+Vector3(sin(w._hero_yaw),.0,cos(w._hero_yaw))
		var dir:=Vector3(aim.x-w._hero_world_pos.x,0.,aim.z-w._hero_world_pos.z).normalized()
		var p:=_hand(dir)
		var pulse:=.0 if b.reduced else sin(aimed_for*4.8)
		charge(wand,p,Art.color(wand),(.32+.041*pulse)*smoothstep(.0,.14,aimed_for),.0)
	if not waiting.is_empty():
		for key in waiting.keys():
			var info:Dictionary=waiting[key]
			info.age+=dt
			if info.age>.93:
				waiting.erase(key)
				continue
			if seen(info.aim):
				var p:=world(info.aim)
				var dir:=Vector3(p.x-w._hero_world_pos.x,0.,p.z-w._hero_world_pos.z).normalized()
				charge(info.key,_hand(dir),palette(info.key),.51+.48*smoothstep(.0,.15,info.age),info.age)
	for i in range(active.size()-1,-1,-1):
		var fx:=active[i]
		fx.age+=dt
		if fx.age>=fx.wind and not fx.launched:
			fx.launched=true
			if not fx.self_use:w._soundscape.flight(fx.id)
		if fx.age>=fx.end and not fx.struck:_contact(fx)
		if fx.age>=fx.end+(.49 if b.reduced else 1.31):
			active.remove_at(i)
			continue
		if fx.self_use:_aura(fx)
		else:_ray(fx)
	b.flush()
	focus.visible=_focus_energy>.021 and not b.reduced
	if focus.visible:
		focus.position=_focus_point
		focus.light_color=_focus_color
		focus.light_energy=_focus_energy*(.51 if b.fp else 1.)

func charge(id:String,p:Vector3,c:Color,power:float,age:float)->void:
	b.halo(p,c,1.42*power,power*.87)
	b.star(p,CORE,.65*power,power,.283 if b.reduced else w._time_s*.87)
	if b.reduced:return
	_illuminate(p,c,power*1.54)
	var r:=.19+power*.38
	var theta:=float(w._time_s)*3.
	if id=="iceblast":
		for i in 6:
			var a:=theta+TAU*i/6.
			var d:=b.right*cos(a)+b.up*sin(a)
			b.jewel(p+d*r*.76,-d*r*.42,.043*power,ICE,power+.22,a,age)
	elif id=="charm":
		b.heart(p+b.eye*.073,r*.487,power+.133,.09*sin(theta),age)
	else:
		b.sheet(8,p,c,r*1.87,r*1.87,power,theta*.81,age)
	for i in 6:
		var a:=theta*1.97+i*2.39
		var q:=b.right*cos(a)+b.up*sin(a)
		var k:=fposmod(float(w._time_s)*1.3+i*.196,1.)
		b.line(p+q*(2.-k)*r,p+q*(1.62-k)*r,.048*power,c,sin(k*PI)*power,3)

func _curve(m:Dictionary,q:float)->Vector3:
	var p:Vector3=m.start
	var target:Vector3=m.point
	var v:Vector3=p.lerp(target,q)
	var curve:=sin(q*PI)
	var trail:Array=m.route
	var size:=trail.size()+1
	if size>1:
		var x:=q*size
		var index:=clampi(floori(x),0,size-1)
		var left:Vector3=trail[index-1] if index>0 else p
		var right:Vector3=trail[index] if index<trail.size() else target
		var center:=left.lerp(right,x-index)
		center.y=v.y
		var shift:=center-v
		# Ease over staircase steps. Keep deflected paths in the actual corridor.
		v+=shift*(.3 if shift.length_squared()<.81 else .91)
	v.y+=curve*(.11 if m.id in ["light","thunder","quicksilver"] else .6)
	return v

func _wake(m:Dictionary,q:float)->void:
	if b.reduced:
		if q>=.0 and q<1.:b.star(_curve(m,q),m.tint,.46,.77)
		return
	if q<0. or q>1.74:return
	var id:=str(m.id)
	var c:Color=m.tint
	var l:=maxf(.0,q-.74)
	var h:=minf(1.,q)
	if h<=l:return
	var d0:Vector3=_curve(m,l)
	var side:Vector3=m.side
	var s0:=d0
	var t0:=d0
	var last:Vector3=d0
	var base:Color=GOLD if id=="flame" else (SKY if id=="iceblast" else c.lightened(.27))
	var count:=(25 if id=="charm" else 19) if q<1.38 else 8
	for i in range(count+1):
		var u:=lerpf(l,h,float(i)/count)
		var p:=_curve(m,u)
		var ease:=1.-smoothstep(.0,.75,q-u)
		var alpha:=ease*(1.-smoothstep(.97,1.67,q))
		var a:=u*14.-q*6.9
		var path:=UP*cos(a)+side*sin(a)
		var t:=sin(PI*u)
		var spread:=.31*t+.023
		if id=="charm":spread*=1.34
		var l1:=p+path*spread
		var l2:=p-path*spread*.76
		if i:
			var weight:=.085+.325*ease
			b.line(last,p,weight*2.12,c,alpha*.38)
			b.line(last,p,weight*.55,base,alpha*.98)
			if id in ["thunder","mindburst","light","quicksilver"]:
				b.line(s0,l1,.104,c,alpha*.93,11 if id=="thunder" else 2)
			else:
				b.line(s0,l1,weight*.372,c,alpha*.94)
				b.line(t0,l2,weight*.298,base,alpha*.86)
		if i%2==0:
			var sparkle:=p+path*(.125+spread*(.8+sin(u*27.+q)*.64))
			if id=="iceblast":
				b.jewel(sparkle,((m.dir as Vector3)+path*.2)*.245,.056,SKY,alpha*.98,a,u)
			elif id=="charm":
				b.sheet(5,sparkle,ROSE,.118,.28,alpha*.91,a,u,u)
			elif id=="flame":
				b.sheet(4,sparkle,EMBER,.273,.546,alpha,.26*sin(u*18.),m.age,u)
			else:b.star(sparkle,c,.226,alpha,a)
		last=p
		s0=l1
		t0=l2
	if q>=1.:return
	_illuminate(last,c,3.63)
	b.halo(last,c,1.79,.81)
	b.star(last,base,.92,.86,q*4.)
	var axis:Vector3=m.dir
	if id=="iceblast":
		b.jewel(last-axis*.47,axis*.78,.21,ICE,.96,q*6.,q)
		for i in 5:
			var d:=UP*cos(q*4.+i*1.257)+side*sin(q*4.+i*1.257)
			b.jewel(last-axis*.12+d*.03,d*.31-axis*.39,.077,SKY,.94,q*5.,q)
	elif id=="flame":
		for i in 4:
			var off:=UP*cos(i*1.57+q*4.)+side*sin(i*1.57+q*4.)
			b.line(last-axis*.73+off*.27,last+axis*.31,.28 if i%2 else .47,EMBER if i%2 else GOLD,.94,3)
		b.star(last,CORE,.618,.98)
	elif id=="charm":
		b.heart(last+b.eye*.162,.22,.94,.137*sin(q*TAU),q)
	elif id=="acid":b.sheet(9,last,c,.72,.72,.92)

func _ray(m:Dictionary)->void:
	var elapsed:=float(m.age)
	var delta:=elapsed-float(m.end)
	var q:=(elapsed-float(m.wind))/float(m.flight)
	var id:=str(m.id)
	var power:=smoothstep(.0,m.wind,elapsed)
	var c:Color=m.tint
	if m.start==Vector3.ZERO or q<0.:m.start=_hand(m.dir)
	if q<.58:
		var level:=(.413+power*.64)*(1.-smoothstep(.0,.58,q))
		charge(id,m.start,c,level,elapsed)
		if q>=0. and not b.reduced:b.flash(m.start,c,(.54+q*3.1),1.-smoothstep(.0,.39,q))
	if not m.pin or not seen(m.goal):return
	if id!="dig" or m.goal!=m.source:_wake(m,q)
	if delta<.0:return
	var p:Vector3=m.point
	var ground:=Vector3(p.x,.0,p.z)
	if b.reduced:
		var fade:=1.-smoothstep(.138,.46,delta)
		if m.result<0:
			b.sheet(8,p,Color("c4b6a6"),1.22,1.42,fade)
		elif id=="iceblast":
			for i in 6:
				var d:=radial(TAU*i/6.)
				b.jewel(ground+d*.27,UP*(.83+.23*cos(i*2.39))+d*.57,.202,ICE,fade,i,.18)
			b.floor_mark(7,ground,ICE,3.19,.82*fade)
		elif id=="charm" and m.result==1:
			var actor:=_subject(m)
			if not actor.is_empty():
				var spot:Vector3=actor.pos+UP*actor.height+b.up*1.19
				b.heart(spot,.345,fade,.0,.18)
				b.halo(spot,c,1.28,.5*fade)
		elif id=="flame" and m.result>0:
			for i in [-1.,.0,1.]:
				b.sheet(4,p+b.right*.27*float(i)+UP*.32,EMBER,.644,1.5-absf(i)*.445,fade,-.27*float(i),.18,.292*float(i))
		else:b.star(p,c,.978,.94*fade)
		return
	if m.result<0:
		deflect(m,p,delta)
		return
	if m.result==0 and not id in ["iceblast","roots","warp","dig","flood","thunder","gravity"]:
		# Residual light fades where the beam stopped, without a hit marker.
		b.halo(p,c,1.12+delta*.77,.52*(1.-smoothstep(.0,.21,delta)))
		return
	if id=="iceblast":glacier(p,ground,delta)
	elif id=="flame":fire(p,ground,delta)
	elif id=="charm" and m.result==1:
		var follow:=_subject(m)
		if follow.is_empty():
			b.halo(p,c,1.38,.7*(1.-smoothstep(.0,.26,delta)))
			return
		var at:Vector3=follow.pos
		var actor:=at+UP*clampf(float(follow.height)*.67,.36,1.64)
		var u:=smoothstep(.0,.158,delta)
		if delta<.26 and actor.distance_squared_to(p)>.09:
			var prev:=p
			for j in range(1,13):
				var v:=u*j/12.
				var next:=p.lerp(actor,v)+b.up*(sin(v*PI)*.32)
				b.line(prev,next,.135,ROSE,v*(1.-smoothstep(.117,.26,delta)))
				prev=next
		devotion(p.lerp(actor,u),ground.lerp(at,u),delta)
	else:other(m,p,ground,delta)
	for mark:Vector3 in m.marks:
		if mark.distance_squared_to(p)>.63 and delta<.28:
			b.star(mark,c,1.67,1.-smoothstep(.034,.27,delta),delta*.86)

func deflect(m:Dictionary,p:Vector3,t:float)->void:
	if t>.47:return
	var fade:=1.-smoothstep(.04,.46,t)
	for sign0 in [-1.,1.]:
		var dr:=b.right*float(sign0)
		b.sheet(8,p+dr*(.12+t*.93),Color("b8a992"),1.14,1.39,fade,.0,t,.5 if sign0<.0 else .0)
		for i in 5:
			var dir:Vector3=(dr*(.77+sin(i*19.)*.33)+b.up*(.45*i-.8)).normalized()
			var pt:=p+dir*(.24+t*(1.5+.3*i))-UP*3.68*t*t
			b.line(pt,pt+dir*.124,.064,m.tint,fade*.82,3)

static func radial(a:float)->Vector3:
	return Vector3(cos(a),0.,sin(a))

func cut(p:Vector3,n:Vector3,r:float,glow:float,tilt:float,life:float)->void:
	b.jewel(p,n,r,Color("1997fd"),glow,tilt,life)
	if glow<=.01:return
	var rt:=n.cross(b.eye).normalized()
	var tip:=p+n
	var knee:=p+n*.64+rt*r*.93
	var light:=p+b.eye*(.66*r)
	b.line(light,knee,r*.41,SKY,.87*glow)
	b.line(knee,tip,r*.29,SKY,.92*glow)
	b.halo(tip,SKY,.27+r*2.,.674*glow)

func glacier(p:Vector3,root:Vector3,t:float)->void:
	var blow:=1.-smoothstep(.033,.246,t)
	var shock:=1.-pow(1.-minf(t/.46,1.),3.)
	var chill:=1.-smoothstep(.39,1.13,t)
	var bounce:=smoothstep(.0,.123,t)
	var sky:=Color("3ca7ff")
	_illuminate(root+UP*1.46,Color("52caff"),blow*4.7+chill*2.86)
	b.floor_mark(0,root,sky,6.16,chill*.634)
	b.floor_mark(7,root,SKY,.43+shock*5.81,chill*.64)
	b.floor_mark(6,root+UP*.064,ICE,.45+shock*6.12,(1.-smoothstep(.097,.52,t))*.92,t)
	b.flash(p,SKY,1.64+shock*2.01,blow*.86)
	# The first layer opens up sharply. Leave a notch in the foreground so
	# the player can see the impact number and the original target.
	var forward:=Vector3(b.eye.x,0.,b.eye.z).normalized()
	for i in 12:
		var a:=i*TAU/12.+.135
		var d:=radial(a)
		var front:=maxf(.0,d.dot(forward))
		var salt:=fposmod(i*.619,1.)
		var age:=t-.012-.053*salt
		var u:=smoothstep(.0,.096+salt*.062,age)
		var fall:=smoothstep(.269+salt*.18,.669+salt*.22,age)
		var h:=(.82+1.13*salt+(.41 if i%3==0 else .0))*(1.-.65*front)
		var out:=(.92+.23*sin(i*2.7)+.52*front)*u
		var axis:=(d*out+UP*h*u)*(1.-.68*fall)
		var origin:=root+d*(.24+.53*u+salt*.148)+UP*(-.03-.32*fall)
		var alpha:=u*(1.-fall)
		cut(origin,axis,(.174+salt*.194)*u*(1.-.53*fall),alpha,a,t)
		if i%2 and alpha>.12:
			b.star(origin+axis+b.eye*.047,SKY,.33+.33*salt,alpha*(.75+.22*cos(29.*t+i)),a+t)
	if t<.53:
		var crown:=smoothstep(.0,.088,t)*(1.-smoothstep(.14,.49,t))
		for j in 6:
			var a:=.57+j*PI/3.
			var d:=b.right*cos(a)+b.up*sin(a)
			var edge:=d*(1.85+shock*.86)
			b.line(p+edge*.24,p+edge,.114,SKY,crown*.763,3)
			b.line(p+edge*.36,p+edge*1.08,.043,Color.WHITE,crown*.89,3)
			for k in [-1.,1.]:
				var dir:=d.rotated(b.eye,k*.834)
				b.line(p+edge*.58,p+edge*.58+dir*.44,.084,ICE,crown*.92,3)
	# The little falling pieces catch the light after the larger crystals dim.
	for j in 36:
		var x:=fposmod(j*.754868,1.)
		var age:=t-x*.103
		if age<0.:continue
		var a:=j*2.399963
		var d:=radial(a)
		var v:=d*(1.24+fposmod(j*.443,1.)*4.35)+UP*(1.6+5.54*x)
		var q:=p+v*age-UP*(7.77*age*age)
		var amp:=smoothstep(.0,.054,age)*(1.-smoothstep(.39+x*.19,.685+x*.38,age))
		if q.y<.019 or amp<.01:continue
		if j%3==0:
			var tip:=d.rotated(UP,age*7.)+UP*sin(a-t*10.)
			b.jewel(q,tip*(.214-.12*t),.058,SKY,amp,a+age,t)
			b.star(q,SKY,.18,amp,a)
		else:
			var tail:=v-UP*15.54*age
			b.line(q-tail*.054,q+tail*.011,.041+.024*x,SKY,amp,3)
			b.star(q,Color.WHITE,.12+.19*x,amp*.91,a+age*.48)
	if bounce>.0:b.halo(p,sky,3.36,bounce*chill*.247)

func fire(p:Vector3,root:Vector3,t:float)->void:
	var hot:=1.-smoothstep(.08,.57,t)
	var r:=smoothstep(.0,.22,t)
	var flash:=1.-smoothstep(.012,.19,t)
	var ash:=1.-smoothstep(.23,1.17,t)
	_illuminate(p+UP*.612,Color("ff6025"),flash*4.52+hot*3.21+ash*.77)
	b.floor_mark(0,root,EMBER,3.8,ash*.93)
	b.floor_mark(7,root,Color("ff590b"),1.6+r*1.91,ash*.79,t)
	b.floor_mark(6,root,GOLD,.83+3.91*r,flash*.91,t)
	b.flash(p,GOLD,1.3+r*3.31,flash)
	var forward:=Vector3(b.eye.x,0.,b.eye.z).normalized()
	# Two banks, in opposite rotation. The inner one burns out first.
	for i in 10:
		var a:=2.4*i
		var depth:=float(i%4)/4.
		var start:=depth*.193
		var age:=t-start
		var life:=.415+fposmod(i*.617,1.)*.312
		if age<=.0 or age>life:continue
		var d:=radial(a+age*(2.66 if i%2 else -1.43))
		var sw:=smoothstep(.0,.087,age)
		var flame:=sw*(1.-smoothstep(life*.29,life,age))
		var width:=.47+sw*(.8 if i%2 else .26)
		var z:=.6+.51*absf(cos(a))
		var h:=z*(1.5+sw*(.32+.94*absf(sin(i*3.77))))*(1.-.46*age)
		var q:=root+d*sw*(.52+.41*depth)+UP*(.44*h+age*.81)
		b.sheet(4,q,EMBER,width,h,flame*.75,.23*sin(a)+.38*sin(a+3.*t),age,depth)
		b.halo(q,Color("ff4218"),width*1.42,flame*.162)
	for k in 2:
		var alpha:=1.-smoothstep(.19,.63,t)
		if alpha<.01:break
		var prev:=p
		for j in 13:
			var v:=j/12.
			var angle:=t*9.+k*PI+v*3.1
			var s:=(.39+r*.69)*(.55+v*.45)
			var q:=root+UP*(.21+1.21*t+v*(.69+1.147*r))+radial(angle)*s
			if j:b.line(prev,q,.028+.164*(1.-v),EMBER if k else GOLD,alpha*(1.-v*.64))
			prev=q
	for i in 38:
		var a:=2.399*i
		var x:=fposmod(i*.627,1.)
		var age:=t-.11*x
		var life:=.464+x*.648
		if age<=.0 or age>life:continue
		var v:=radial(a)*(1.+fposmod(i*.31,1.)*3.8)+UP*(1.97+x*3.92)
		var q:=p+v*age/(1.+2.82*age)+UP*age*(1.41 if i%3 else -1.69)
		var tint:=GOLD.lerp(EMBER,minf(1.,age*1.64))
		var glow:=1.-smoothstep(.13,life,age)
		var tip:=(q-p).normalized()
		if i%3==0:tip+=UP
		b.line(q-tip*(.23-.11*age),q+tip*.05,.058,tint,glow,3)
		b.halo(q,tint,.21,glow*.78)
		if i%4==0:b.star(q,CORE,.228,glow*.83,a)

func devotion(p:Vector3,root:Vector3,t:float)->void:
	var flash:=1.-smoothstep(.009,.166,t)
	var pulse:=1.-smoothstep(.52,1.03,t)
	var spread:=smoothstep(.0,.231,t)
	var beat:=.5+.5*cos(t*19.-2.2)
	var q:=p+UP*.33+b.up*(.63+spread*.67+t*.21)+b.eye*.14
	var blush:=Color("ffd3c0")
	_illuminate(p+UP*.61,ROSE,1.92*pulse+flash*3.21)
	b.floor_mark(0,root,ROSE,3.83,pulse*.539)
	b.floor_mark(8,root,ROSE,1.82+t*.72,1.-smoothstep(.21,.97,t),t,1.7*t)
	b.flash(p,blush,1.62+spread*1.46,flash*.78)
	b.halo(q,ROSE,2.1+.33*beat,pulse*.66)
	var radius:=(.409+.099*beat)*(.38+.62*spread)
	b.heart(q,radius,pulse,.088*sin(t*7.),t)
	b.star(q+b.eye*.24+b.up*radius*.65-b.right*radius*.67,CORE,.428,pulse,.279)
	for side in [-1.,1.]:
		var u:=b.right*float(side)
		var roll:=.24*sin(10.*t-.51)
		var width:=spread*(.97+.086*beat)
		var shoulder:=q+u*radius*.697
		var end:=shoulder+u*width+b.up*(.178+.457*spread+roll)
		var prev:=shoulder
		for i in 8:
			var s:=i/7.
			var next:=shoulder.lerp(end,s)+b.up*sin(s*PI)*.121
			if i:b.line(prev,next,(1.-s*.631)*.111,blush,pulse*.94)
			prev=next
			var scale0:=(.291-.071*s)*(.37+.63*spread)
			var length:=(.394+s*.49)*(.28+.72*spread)
			var angle:=float(side)*(.319+1.54*s+roll)
			var axis:=-b.right*sin(angle)+b.up*cos(angle)
			b.sheet(5,next-axis*length*.424,ROSE.lerp(blush,s*.86),scale0,length,pulse*.88,angle,t,s)
			if i<7:
				b.sheet(5,next-axis*length*.166+u*.061,blush,scale0*.78,length*.675,pulse*.64,angle-.23*float(side),t,s*.9)
				var fleck:=next-axis*length*.903
				if i%2==0:b.star(fleck,blush,.18+.117*beat,pulse*.97,angle)
		b.star(end,blush,.327+.18*beat,pulse,float(side)*.3)
		for i in 11:
			var age:=t-.021*i
			if age<.0:continue
			var h:=fposmod(.615*i,1.)
			var a:=h*TAU+t*2.8
			var pt:=p+u*(.38+1.31*h+sin(a)*.26)*(.48+spread*.51)+UP*(1.843*age+.77*sin(a))+b.eye*.24*cos(a)
			var opacity:=1.-smoothstep(.24,.678+.316*h,age)
			if i%3==0:b.sheet(5,pt,blush,.126,.28,opacity,a,t,h)
			else:b.star(pt,blush,.157+.11*h,opacity,a)

func other(m:Dictionary,p:Vector3,root:Vector3,t:float)->void:
	var c:Color=m.tint
	b.flash(p,c,2.43,1.-smoothstep(.02,.22,t))
	b.floor_mark(7,root,c,4.31*smoothstep(.0,.234,t),1.-smoothstep(.25,.88,t))
	_illuminate(p+UP*.6,c,3.17*(1.-smoothstep(.026,.43,t)))

func _aura(m:Dictionary)->void:
	var t:=float(m.age)-float(m.end)
	var c:Color=m.tint
	var p:Vector3=w._hero_world_pos
	var k:=smoothstep(-.11,.1,t)*(1.-smoothstep(.21,.91,t))
	b.halo(p+UP*.94,c,2.9,.66*k)
	b.floor_mark(8,p,c,2.33,k,t,t*.78)
	_illuminate(p+UP*1.41,c,3.24*k)
