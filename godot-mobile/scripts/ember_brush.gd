extends RefCounted
## Small reusable brush tips for CanvasItem batches. A filled antialiased
## circle costs a separate polygon (and edge) every frame on mobile GLES.
## The four textures stay independent of HUD scale, actor, colour or seed.
static var _dot:GradientTexture2D
static var _ember:GradientTexture2D
static var _shade:GradientTexture2D
static var _pearl:GradientTexture2D

static func _tip(px:int,stops:PackedFloat32Array,colors:PackedColorArray)->GradientTexture2D:
	var g:=Gradient.new()
	g.offsets=stops
	g.colors=colors
	var brush:=GradientTexture2D.new()
	brush.width=px
	brush.height=px
	brush.fill=GradientTexture2D.FILL_RADIAL
	brush.fill_from=Vector2(.5,.5)
	brush.fill_to=Vector2(1.,.5)
	brush.gradient=g
	return brush

static func warm()->void:
	if _dot:return
	var m:=Color("080e20f5")
	_dot=_tip(32,[0.,.31,.46,.586,.76,.97],[Color.WHITE,Color.WHITE,Color("fffffffa"),m,m,Color(m,0.)])
	_ember=_tip(32,[0.,.135,.244,.34,.48,.66,1.],[Color.WHITE,Color("fffffff5"),Color("ffffffc4"),Color("ffffff4e"),Color("ffffff32"),Color("ffffff15"),Color("ffffff00")])
	_shade=_tip(128,[0.,.155,.44,.71,.9,1.],[Color.WHITE,Color.WHITE,Color("ffffffb0"),Color("ffffff5c"),Color("ffffff27"),Color("ffffff00")])
	_pearl=_tip(48,[0.,.80,.925,1.],[Color.WHITE,Color.WHITE,Color("ffffff5f"),Color("ffffff00")])

static func guide(o:CanvasItem,center:Vector2,c:Color)->void:
	if not _dot:warm()
	o.draw_texture_rect(_dot,Rect2(center-Vector2(4.6,4.6),Vector2(9.2,9.2)),false,c)

static func spark(o:CanvasItem,center:Vector2,rad:float,c:Color,stretch:=1.)->void:
	if not _ember:warm()
	var ha:=Vector2(1.,stretch)*maxf(rad*3.45,1.12)
	o.draw_texture_rect(_ember,Rect2(center-ha,ha*2.),false,c)

static func glow(o:CanvasItem,center:Vector2,rad:float,c:Color)->void:
	if not _shade:warm()
	var span:=Vector2.ONE*rad
	o.draw_texture_rect(_shade,Rect2(center-span,span*2.),false,c)

static func dot(o:CanvasItem,center:Vector2,rad:float,c:Color)->void:
	if not _pearl:warm()
	var span:=Vector2.ONE*rad*1.13
	o.draw_texture_rect(_pearl,Rect2(center-span,span*2.),false,c)
