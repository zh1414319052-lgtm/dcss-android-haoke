extends SceneTree
# Offline, periodic scalar fields for the shore shaders. No colour data.
# Red = warped plate boundary distance, green/blue = turbulence at two scales,
# alpha = a second independent low-frequency displacement. All units linear.
const SIDE:=512
const COUNT:=15
const OUTPUT:="res://assets/ember/current_field.res"
var points:=PackedVector2Array()
var field:=FastNoiseLite.new()

func height(uv:Vector2,cycles:float,offset:float)->float:
	var p:=uv*cycles+Vector2(offset,47.61)
	var a:=smoothstep(.0,1.,uv.x)
	var b:=smoothstep(.0,1.,uv.y)
	return lerpf(lerpf(field.get_noise_2d(p.x,p.y),field.get_noise_2d(p.x-cycles,p.y),a),
		lerpf(field.get_noise_2d(p.x,p.y-cycles),field.get_noise_2d(p.x-cycles,p.y-cycles),a),b)

func distance(p:Vector2)->float:
	var loc:=Vector2i(p.floor())
	var first:=999.
	var second:=999.
	for y in range(loc.y-1,loc.y+2):
		for x in range(loc.x-1,loc.x+2):
			var d:=p.distance_squared_to(Vector2(x,y)+points[posmod(y,COUNT)*COUNT+posmod(x,COUNT)])
			if d<first:
				second=first
				first=d
			elif d<second:
				second=d
	return clampf((sqrt(second)-sqrt(first))*1.39,0.,1.)

func _initialize()->void:
	if not ProjectSettings.globalize_path(OUTPUT).replace("\\","/").contains("godot-mobile/assets/ember/"):quit(5);return
	var rng:=RandomNumberGenerator.new()
	rng.seed=872016
	for i in COUNT*COUNT:
		points.append(Vector2(rng.randf_range(.12,.88),rng.randf_range(.12,.88)))
	field.seed=187204
	field.frequency=1.
	field.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.fractal_type=FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves=5
	field.fractal_gain=.57
	field.fractal_lacunarity=2.06
	var values:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var uv:=(Vector2(x,y)+Vector2(.5,.5))/SIDE
			var g:=height(uv,4.33,87.)
			var b:=height(uv,26.5,11.)+.33*height(uv,85.,97.)
			var a:=height(uv,5.07,48.)
			var r:=distance(uv*COUNT+Vector2(g,a)*.89+Vector2(b,-b)*.087)
			values.set_pixel(x,y,Color(r,.5+g*1.31,.5+b*1.33,.5+a*1.31).clamp())
	values.generate_mipmaps()
	var table:=ImageTexture.create_from_image(values)
	var err:=ResourceSaver.save(table,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err!=OK:print(error_string(err));quit(2);return
	var round_trip:=load(OUTPUT) as Texture2D
	if round_trip==null or round_trip.get_size()!=Vector2(SIDE,SIDE):quit(3);return
	print("CURRENT_FIELD ",round_trip.get_size()," mip levels ",values.get_mipmap_count()," linear RGBA ",values.get_data_size()," bytes")
	quit(0)
