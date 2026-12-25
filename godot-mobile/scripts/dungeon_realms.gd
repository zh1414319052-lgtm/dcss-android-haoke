extends RefCounted
## The decorative geography only consumes coordinates already in the survey.
## Style is a client setting. Nothing in this object calls a Crawl command.
const MODULES:=preload("res://assets/moonvault/realms.glb")
const BEYOND:=preload("res://assets/moonvault/realms_beyond.glb")
const RELIEF:=preload("res://shaders/realm_relief.gdshader")
const TILE:=1.8
const VOID:=Vector2i(-120,-120)
const NAMES:=["随地牢变化","残辉圣堂","萤火深林","熔火遗迹","幽影墓庭","镜泉水城","鎏金秘库","铁砧战窟","寒霜镜狱","活体酸渊","佐特星穹"]
const BRANCHES:={"Temple":0,"Lair":1,"Swamp":1,"Snake":1,"Spider":1,
		"Hell":2,"Geh":2,"Volcano":2,"Dis":2,"Depths":2,"Crypt":3,"Tomb":3,"Ossuary":3,
		"Tar":3,"Shoals":4,"Sewer":4,"Vaults":5,"Trove":5,"Elf":5,"Bazaar":5,
		"Orc":6,"Bailey":6,"Gauntlet":6,"Arena":6,
		"Coc":7,"IceCv":7,"Desolation":7,
		"Slime":8,"Crucible":8,
		"Zot":9,"Abyss":9,"Pan":9,"WizLab":9,"Zig":9,"Necropolis":9}
const INLAYS:=["Quill","RootGarden","ForgeLink","Everlast","RiverInlay","MeridianPlate",
		"IronTrack","FrostSigil","MyceliumPad","AstralInlay"]
const LIMIT:=96
const STYLES:={"Seraph":1,"ShatteredRib":0,"Elder":2,"IvyVeil":3,"Orchid":4,"Undergrowth":4,
	"Kiln":5,"Fault":5,"Cinders":6,"Reliquary":7,"Bier":7,"Revenant":8,
	"Fountain":9,"Aqueduct":9,"Jet":10,"Curtain":10,"Lotus":4,"Spindrift":15,
	"GreatWheel":11,"MinuteWheel":12,"Treasury":13,"Coffer":13,"GiltEdge":13,"Finch":14,
	"Quill":16,"RootGarden":4,"ForgeLink":16,"Everlast":16,"RiverInlay":16,"MeridianPlate":16,
	"WarArch":17,"ForgeBrazier":17,"WarBanner":18,"AnvilStand":17,"IronTrack":16,
	"FrostSpire":19,"IcicleVeil":19,"FrostCasket":19,"RimeCluster":19,"FrostSigil":16,
	"AcidArch":20,"SlimeVeil":20,"CausticVat":20,"SlimePods":20,"MyceliumPad":16,
	"ZotObelisk":21,"AstralArch":21,"ZotSpinnerA":22,"ZotSpinnerB":25,"VoidCrystals":21,
	"AstralInlay":16,"ZotNexusBase":26,"ZotNexusRings":23,"ZotNexusOrb":23,"BossHalo":24}
const SKY:=[Color("a2ceff"),Color("92dfd1"),Color("e3cdd1"),Color("a6a1ed"),Color("91e0fc"),Color("e1d5c1"),
	Color("e4c2aa"),Color("8eb8d6"),Color("88c49a"),Color("c4bee8")]
const BOUNCE:=[Color("ffd7a0"),Color("f1efbf"),Color("ffdfbd"),Color("d9c2f4"),Color("d8eeff"),Color("ffe1b2"),
	Color("ffcca4"),Color("b4d2e4"),Color("b8d8a8"),Color("f0d6b8")]
const HUE:=[Color("ffb66c"),Color("54ffc4"),Color("ff5720"),Color("67d1ff"),Color("4cdfff"),Color("ffbf46"),
	Color("ff7e2c"),Color("54c2e8"),Color("68d43c"),Color("b486e8")]
# Diffuse pigment multipliers, encoded at half scale for the linear border sampler.
const STONE:=[Vector3(1.02,.99,1.01),Vector3(.718,1.137,.94),Vector3(1.048,.864,.851),
	Vector3(.786,.761,1.069),Vector3(.704,1.125,1.205),Vector3(1.078,.92,.884),
	Vector3(1.02,.86,.80),Vector3(.66,.84,.98),Vector3(.64,.84,.68),Vector3(.82,.79,.96)]
var echoes:=preload("res://scripts/realm_echoes.gd").new()
var v:Node3D
var choice:=0
var reduced:=false
var current:=-1
var _layout:=""
var _atlas:=Image.create(96,96,false,Image.FORMAT_RGBA8)
var _texture:ImageTexture
var _table:=PackedByteArray()
var _mats:Dictionary={}
var _leaves:Array[ShaderMaterial]=[]
var _center:=VOID
var _visits:Dictionary={}
var _roosts:Dictionary={}
var _flock:Array[Dictionary]=[]
var _delay:=0.
var _hero_tile:=VOID
var _nearest:Array[Dictionary]=[]
var _radiant:OmniLight3D
var _target:=Vector3.ZERO
var _energy:=0.
var _well:=1.
# Keep the crystal well from overwhelming wet foliage or polished brass.
const WELL_GAIN:=[1.,.348,.893,1.,.924,.237,.78,.88,.72,.95]
var _rim:=Color.WHITE
var _focus:=VOID
const SOUNDS:=["plume","glade","furnace","vaulted","spring","ratchet","furnace","vaulted","spring","ratchet"]
const VOLUME:=[-20.,-29.,-20.,-23.,-22.,-24.,-21.,-23.,-23.,-22.]
var _sound:AudioStreamPlayer
var _moments:Array[AudioStream]=[]
var _last_call:=-50.
var _since_move:=.0
var _steps:=0
var _last_zone:=-1
var _pulse:=0.
var _air:MultiMeshInstance3D
var _breath:=ShaderMaterial.new()
var _centers:Dictionary={}
var _step:=Vector4(-400.,-400.,2.,0.)

static func supports(_branch:String)->bool:
	return true

func boss_halo_mesh()->Mesh:
	return v._meshes.get("BossHalo",null) if v else null

func boss_halo_mat()->ShaderMaterial:
	return _mats.get(24,null)

func _register_pack(pack:PackedScene)->void:
	var kit:Node=pack.instantiate()
	for obj in kit.find_children("*","MeshInstance3D",true,false):
		var part:=obj as MeshInstance3D
		var id:=str(part.name)
		if not STYLES.has(id):continue
		var kind:int=STYLES[id]
		if not _mats.has(kind):
			var mat:=ShaderMaterial.new()
			mat.shader=RELIEF
			mat.set_shader_parameter("kind",kind)
			mat.set_shader_parameter("survey",v._tex)
			mat.set_shader_parameter("weather",preload("res://assets/pbr_kit/textures/floor_pbr_albedo.png"))
			_mats[kind]=mat
			if kind==4:_leaves.append(mat)
		v.register(part,_mats[kind])
	kit.free()

func setup(moon:Node3D)->void:
	v=moon
	echoes.setup(v)
	_sound=AudioStreamPlayer.new()
	_sound.name="GalleryAir"
	_sound.bus=v.world._soundscape.AMBIENT
	v.add_child(_sound)
	for key in SOUNDS:_moments.append(v.world._soundscape.clip(key))
	_texture=ImageTexture.create_from_image(_atlas)
	for mat:ShaderMaterial in v._stones:
		mat.set_shader_parameter("region_map",_texture)
	_register_pack(MODULES)
	_register_pack(BEYOND)
	_radiant=OmniLight3D.new()
	_radiant.name="ReflectedLight"
	_radiant.omni_range=4.61
	_radiant.omni_attenuation=1.12
	_radiant.light_energy=0.
	_radiant.light_specular=.68
	_radiant.shadow_enabled=false
	_radiant.hide()
	v.add_child(_radiant)
	_air=MultiMeshInstance3D.new()
	_air.name="Glimmers"
	var points:=MultiMesh.new()
	points.transform_format=MultiMesh.TRANSFORM_3D
	points.use_colors=true
	points.use_custom_data=true
	points.mesh=QuadMesh.new()
	points.instance_count=LIMIT
	points.visible_instance_count=0
	_air.multimesh=points
	_breath.shader=preload("res://shaders/realm_air.gdshader")
	_air.material_override=_breath
	_air.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(_air)

func reset()->void:
	echoes.reset()
	_layout=""
	current=-1
	_steps=0
	_since_move=0.
	_last_zone=-1
	_last_call=-50.
	_sound.stop()
	_hero_tile=VOID
	_roosts.clear()
	_visits.clear()
	_flock.clear()
	_nearest.clear()
	_focus=VOID
	_energy=0.
	_delay=0.
	_center=VOID
	_radiant.hide()
	_centers.clear()
	_air.hide()
	_step=Vector4(-400.,-400.,2.,0.)
	_mats[16].set_shader_parameter("step_origin",_step)
	v._batches.Finch.hide()

func set_style(index:int)->void:
	var style:=clampi(index,0,10)
	if choice==style:return
	choice=style
	reset()
	v._refresh=true
	v._wait=0.

func set_reduced(value:bool)->void:
	if value==reduced:return
	reduced=value
	v._refresh=true
	for m:ShaderMaterial in _mats.values():
		m.set_shader_parameter("movement",.22 if reduced else 1.)
	if reduced:
		_flock.clear()
		v._batches.Finch.hide()

func name_at_hero()->String:
	return NAMES[current+1] if v._active and current>=0 else ""

func zone(g:Vector2i)->int:
	if _table.size()==0 or g.x<0 or g.y<0 or g.x>=96 or g.y>=96:return 0
	return _table[g.y*96+g.x]

# This atlas is independent of map visibility. The renderer still gates every
# surface, shadow and spawn on the original explored cells. Rebuild only on
# arrival, loading a new floor or changing the style.
func begin(center:Vector2i)->void:
	_center=center
	_centers.clear()
	_roosts.clear()
	_nearest.clear()
	var branch:String=v.world.current_branch
	var depth:int=v.world.current_depth
	var seal:Vector2i=v._seal if branch=="D" and depth==1 else VOID
	var key:="%s.%s.%s.%s"%[branch,depth,seal,choice]
	if _layout==key:return
	_layout=key
	_table.resize(96*96)
	var colors:Array[Color]=[]
	for j in 10:
		var a:Vector3=STONE[j]*.5
		colors.append(Color(a.x,a.y,a.z,(.5+float(j))/10.))
	var fixed:int=choice-1 if choice>0 else int(BRANCHES.get(branch,-1))
	if branch=="Zig":
		fixed=posmod(depth+5,10)
	if fixed>=0:
		_atlas.fill(colors[fixed])
		_table.fill(fixed)
	else:
		for y in 96:
			for x in 96:
				var id:=_pattern(x,y,depth,seal)
				_table[y*96+x]=id
				_atlas.set_pixel(x,y,colors[id])
	_texture.update(_atlas)

func _pattern(x:int,y:int,depth:int,seal:Vector2i)->int:
	if seal!=VOID:
		var delta:=Vector2(x-seal.x,y-seal.y)
		var r:=delta.length()
		if r<3.93+.28*sin(x*1.04-y*.48):return 0
		# Galleries spiral out from the arrival hall on D:1.
		var sector:=floori((delta.angle()+.67+.04*(r-6.))*5./TAU)
		return 1+posmod(sector+2*floori((r+1.)/15.),5)
	var span:=10 if depth>=4 else 8
	var q:=.507*depth
	var u:=floori((x+sin(float(y)*.24+q)*1.54+depth*4.37)/11.9)
	var j:=floori((y+sin(float(x)*.226+q)*1.93+depth*5.)/10.75)
	return posmod(u+2*j+3*depth+floori((u+j)*.228),span)

func _pool(g:Vector2i,at:Vector3,z:int,strength:float)->void:
	if int(v.world.cells.get(g,{}).get("hv",0))!=2:return
	v._lantern(g,at,HUE[z],strength)
	if z>=1:_centers[g]=[at-Vector3.UP*.074,z]
	if _center.distance_squared_to(g)<28:
		_nearest.append({"g":g,"p":at,"z":z,"power":strength})

func _nest(g:Vector2i,at:Vector3,dir:Vector2i)->void:
	if not reduced and not _visits.has(g) and int(v.world.cells.get(g,{}).get("hv",0))==2:
		_roosts[g]=[at,dir]

func corners(g:Vector2i,at:Vector3,face:Basis)->void:
	var z:=zone(g)
	var full:bool=int(v.world.cells.get(g,{}).get("hv",0))==2
	var xf:=Transform3D(face,at)
	match z:
		1:
			v._add("Orchid",xf)
			v._add("Undergrowth",xf)
			if full:_nest(g,at+Vector3.UP*.28,Vector2i.ZERO)
		2:
			v._add("Cinders",xf)
			v._add("Hearthrose",Transform3D(face.scaled(Vector3.ONE*.86),at))
		3:
			v._add("Votive",xf)
			v._add("Hellebore",xf)
		4:
			v._add("Lotus",xf)
		5:
			v._add("Marigolds",xf)
			v._add("Votive",xf)
		6:
			v._add("AnvilStand",xf)
		7:
			v._add("RimeCluster",xf)
		8:
			v._add("SlimePods",xf)
		9:
			v._add("VoidCrystals",xf)
		_:
			v._add("Hearthrose",xf)
			v._add("Hellebore",xf)
	v._lantern(g,at+Vector3.UP*.36,HUE[z],.71)
	if full and z in [0,1,4,5,7,9]:v._blooms.append(at)
	if full:_centers[g]=[at+Vector3.UP*.25,z]

func decorate(g:Vector2i,d:Vector2i,wall:Transform3D,basis:Basis,side:int,lit:bool,f:String)->bool:
	var pos:=wall.origin
	var ledge:=pos+basis.z*1.308
	var floor0:=f=="floor"
	var z:=zone(g+d)
	var across:=g.y if d.x!=0 else g.x
	var along:=g.x if d.x!=0 else g.y
	var knuckle:=posmod(across+along*2,3)
	var full:=not lit and not f.begins_with("door_")
	var main:=full and (knuckle==1 or (side%7==0 and knuckle!=2 and z in [0,2]))
	var sub:=full and not main and (knuckle==0 or side%5==0)
	var foot:=Transform3D(basis,ledge)
	var offset:=basis.x*(.46 if side%2==1 else -.47)
	match z:
		0:
			if main:
				v._add("Seraph",wall,g)
				_pool(g,ledge+Vector3.UP*1.39,z,.55)
				if floor0:
					v._add("Scree",foot)
					v._add("Primrose",Transform3D(basis,ledge+offset))
					_nest(g,ledge+offset+Vector3.UP*.25,d)
				return true
			if sub and side%23 not in [0,7,16,21] and (side%3==1 or side%11==5):
				v._add("ShatteredRib",wall,g)
				if floor0:v._add("Fern",Transform3D(basis,ledge+basis.x*.48))
				return true
			return false
		1:
			if main or (sub and side%4==0):
				v._add("Elder",wall,g)
				if side%2==1:v._add("IvyVeil",wall,g)
				if floor0:_nest(g,ledge+Vector3.UP*1.16,d)
			elif full:
				if side%7==0:
					v._add("Oculus",wall,g)
				else:
					v._add("IvyVeil",wall,g)
			elif side%3!=1:v._add("TrailingIvy",wall,g)
			if floor0:
				if side%4 in [0,3] or main:
					v._add("Orchid",Transform3D(basis,ledge+offset*.71))
					_pool(g,ledge+offset*.71+Vector3.UP*.38,z,.68)
					if int(v.world.cells[g+d].get("hv",0))==2:
						v._blooms.append(ledge+offset*.71)
				v._add("Undergrowth",Transform3D(basis,ledge-offset))
				if side%3==2:v._add("Fern",foot)
		2:
			if main or (full and side%9==0):
				v._add("Kiln",wall,g)
				_pool(g,ledge+Vector3.UP*.811,z,1.12)
			elif sub:
				v._add("Fault",wall,g)
				_pool(g,ledge+Vector3.UP*.571,z,.854)
			elif full and side%3!=0:
				v._add("ShatteredRib",wall,g)
			if floor0 and side%4!=2:
				v._add("Cinders",foot)
		3:
			if main:
				v._add("Reliquary",wall,g)
				_pool(g,ledge+Vector3.UP*1.28,z,.85)
			elif sub:
				v._add("Bier",wall,g)
				if side%4!=2 and not reduced:
					v._add("Revenant",wall.translated_local(Vector3(.036,1.32,1.261)),g)
					_pool(g,ledge+Vector3.UP*1.31,z,.52)
			elif full:
				v._add("Lancet" if side%2==0 else "ShatteredRib",wall,g)
			if floor0:
				v._add("Scree",foot)
				if not main and side%3==0:v._add("Hellebore",Transform3D(basis,ledge-offset))
		4:
			if main:
				v._add("Fountain",wall,g)
				v._add("Jet",wall,g)
				_pool(g,ledge+basis.z*.57+Vector3.UP*.78,z,.58)
			elif sub or (full and side%4==0):
				v._add("Aqueduct",wall,g)
				v._add("Curtain",wall,g)
				if not reduced:v._add("Spindrift",wall,g)
				_pool(g,ledge+basis.z*.46+Vector3.UP*.751,z,.51)
			elif full:v._add("IvyVeil" if side%2==0 else "Lancet",wall,g)
			if floor0:
				if side%3!=1 or main:v._add("Lotus",Transform3D(basis,ledge-offset))
				if not main and side%3==1:v._add("Undergrowth",foot)
		5:
			if main:
				v._add("Treasury",wall,g)
				v._add("GreatWheel",wall.translated_local(Vector3(0.,1.,1.139)),g)
				for j in [-1,1]:
					var p:=Vector3(.584*j,1.+.547*j,1.182)
					v._add("MinuteWheel",wall.translated_local(p),g)
				_pool(g,ledge+Vector3.UP*1.29,z,.662)
			elif sub or (full and side%2==0):
				v._add("Coffer",wall,g)
				_pool(g,ledge+Vector3.UP*.47,z,.618)
			elif full:v._add("Pennant",wall,g)
			if floor0:v._add("GiltEdge",Transform3D(basis.rotated(Vector3.UP,PI),pos+basis.z*TILE))
		6:
			if main or (full and side%7==0):
				v._add("WarArch",wall,g)
				_pool(g,ledge+Vector3.UP*.72,z,.95)
			elif sub:
				v._add("ForgeBrazier",wall,g)
				_pool(g,ledge+Vector3.UP*1.12,z,.88)
			elif full:
				v._add("WarBanner",wall,g)
			if floor0 and side%3==0:
				v._add("AnvilStand",Transform3D(basis,ledge+offset*.62))
		7:
			if main or (full and side%7==0):
				v._add("FrostSpire",wall,g)
				_pool(g,ledge+Vector3.UP*1.14,z,.76)
			elif sub:
				v._add("FrostCasket",wall,g)
				_pool(g,ledge+Vector3.UP*.98,z,.68)
			elif full:
				v._add("IcicleVeil",wall,g)
			if floor0 and side%3!=1:
				v._add("RimeCluster",Transform3D(basis,ledge-offset*.68))
		8:
			if main or (full and side%7==0):
				v._add("AcidArch",wall,g)
				_pool(g,ledge+Vector3.UP*.96,z,.84)
			elif sub:
				v._add("CausticVat",wall,g)
				_pool(g,ledge+Vector3.UP*.68,z,.78)
			elif full:
				v._add("SlimeVeil",wall,g)
			if floor0 and side%3!=2:
				v._add("SlimePods",Transform3D(basis,ledge+offset*.60))
		9:
			if main or (full and side%7==0):
				v._add("ZotObelisk",wall,g)
				if not reduced:
					v._add("ZotSpinnerA",wall.translated_local(Vector3(0.,1.02,1.15)),g)
					v._add("ZotSpinnerB",wall.translated_local(Vector3(0.,1.02,1.18)),g)
				_pool(g,ledge+Vector3.UP*1.18,z,.46)
			elif sub or (full and side%2==0):
				v._add("AstralArch",wall,g)
				_pool(g,ledge+Vector3.UP*1.04,z,.36)
			elif full:
				v._add("ZotObelisk",wall,g)
			if floor0 and side%3!=1:
				v._add("VoidCrystals",Transform3D(basis,ledge-offset*.65))
	return true

func end()->void:
	_fill_air()
	# At most one additional pooled omnidirectional bounce in the whole scene.
	# Fade out before moving it so it never sweeps through walls.
	var nearest:=999.
	_target=Vector3.ZERO
	for row in _nearest:
		var g:Vector2i=row.g
		var d:=float(_center.distance_squared_to(g))-(2. if g==_focus else 0.)
		if d>=nearest:continue
		nearest=d
		_target=row.p
		_rim=HUE[row.z]
		_focus=g
		_energy=float(row.power)*[.61,.84,1.34,.93,.83,.92,1.08,.62,.64,.72][row.z]
	if nearest>90.:
		_focus=VOID
		_energy=0.
	if not _flock.is_empty():_draw_flock(0.)

func _shade(dt:float)->void:
	var amp:=_energy if not v._lowered.has(_focus) and not v.world.is_top_down() else 0.
	var changing:=_radiant.position.distance_squared_to(_target)>.09
	var flicker:=.931+.042*sin(_pulse*4.)+.027*sin(_pulse*7.23) if (current==2 or current==6) and not reduced else 1.
	if changing and _radiant.light_energy<.056:
		_radiant.position=_target
		changing=false
	if not changing:_radiant.light_color=_rim
	_radiant.light_energy=lerpf(_radiant.light_energy,0. if changing else amp*flicker,1.-exp(-dt*9.41))
	_radiant.visible=_radiant.light_energy>.015

func _release(g:Vector2i)->void:
	if _delay>0. or _roosts.is_empty() or not _flock.is_empty() or reduced:return
	if v.world.is_top_down() or v.world.is_first_person() or v.world.hero_dead:return
	for roost:Vector2i in _roosts:
		if _visits.has(roost) or roost.distance_squared_to(g)>6: continue
		if v._lowered.has(roost) or int(v.world.cells.get(roost,{}).get("hv",0))<2:continue
		var at:Vector3=_roosts[roost][0]
		var dir:=Vector2(_roosts[roost][1])
		var side:=Vector2(-dir.y,dir.x)
		if dir.length_squared()<.1:
			dir=Vector2(-1.,.22).normalized()
			side=Vector2(.0,-1.)
		if (g.x+g.y+roost.x)%2==1:side=-side
		var n:=2+int(current==1)
		for i in n:
			var motion:=(dir*(.61+.16*i)+side*(1.16-.26*i)).normalized()
			var track:=Vector3(motion.x,0.,motion.y)
			_flock.append({"start":at+Vector3(side.x,0.,side.y)*(.264*i),"dir":track,
				"time":-.081*i,"span":1.16+.17*i,"yaw":atan2(track.x,track.z),"bend":.75-.46*i})
		_soundmark(0,3.7)
		_visits[roost]=true
		_delay=5.7
		break

func _draw_flock(dt:float)->void:
	var birds:MultiMeshInstance3D=v._batches.Finch
	if birds.multimesh.instance_count<3:birds.multimesh.instance_count=3
	var n:=0
	for i in range(_flock.size()-1,-1,-1):
		var flight:Dictionary=_flock[i]
		flight.time+=dt
		var t:=float(flight.time)/float(flight.span)
		if t<0.:continue
		var at:Vector3=flight.start
		var dir:Vector3=flight.dir
		var drift:float=t*t*flight.bend
		var pos:=at+dir*(t*2.48)+Vector3(dir.z,0.,-dir.x)*drift+Vector3.UP*(2.37*t+.26*sin(t*PI))
		var g:Vector2i=v.world.world_to_grid(pos)
		if t>=1. or int(v.world.cells.get(g,{}).get("hv",0))<2 or v.world.is_first_person() or v.world.is_top_down():
			_flock.remove_at(i)
			continue
		var size:=smoothstep(0.,.12,t)*(1.-smoothstep(.62,1.,t))
		if size<.007:continue
		var rot:=Basis(Vector3.UP,float(flight.yaw)+drift*.91)*Basis(Vector3.RIGHT,-.46+.15*t)
		birds.multimesh.set_instance_transform(n,Transform3D(rot.scaled(Vector3.ONE*size),pos))
		n+=1
	birds.multimesh.visible_instance_count=n
	birds.visible=n>0

func tick(delta:float,hero:Vector3,g:Vector2i)->void:
	_pulse=fmod(_pulse+delta,100.)
	var fresh:=current<0
	current=zone(g)
	var mix0:=1. if fresh else 1.-exp(-delta*3.05)
	v._sun.light_color=v._sun.light_color.lerp(SKY[current],mix0)
	v._aura.light_color=v._aura.light_color.lerp(BOUNCE[current],mix0)
	_well=lerpf(_well,WELL_GAIN[current],mix0)
	v._altar_light.light_energy*=_well
	v.well_bloom(_well)
	_shade(delta)
	if _air.visible:_breath.set_shader_parameter("hero",Vector2(hero.x,hero.z))
	if _step.z<1.:
		_step.z+=delta
		_mats[16].set_shader_parameter("step_origin",_step)
	for m in _leaves:m.set_shader_parameter("hero",Vector2(hero.x,hero.z))
	_delay=maxf(.0,_delay-delta)
	_since_move+=delta
	if g!=_hero_tile:
		if current!=_last_zone:_steps=0
		if not fresh and g.distance_squared_to(_hero_tile)<=4:
			_release(g)
			if not reduced:echoes.cross_into(_hero_tile,g,current)
			_steps+=1
			if current>0 and (_steps==2 or (_steps%11==0 and _since_move<1.2)):
				_soundmark(current,6.1)
		_since_move=0.
		_last_zone=current
		_hero_tile=g
	if not _flock.is_empty():_draw_flock(delta)
	echoes.tick(delta,reduced)

func _soundmark(key:int,cooldown:float)->void:
	var time:float=v.world._time_s
	if time-_last_call<cooldown or _sound.playing or v.world.hero_dead:return
	if is_instance_valid(v.world._pose) and v.world._pose._observing:return
	if _moments[key]==null:return
	_last_call=time
	_sound.volume_db=VOLUME[key]
	_sound.pitch_scale=.939+.012*posmod(_hero_tile.x+_hero_tile.y,11)
	_sound.stream=_moments[key]
	_sound.play()

func footfall(foot:Vector2)->void:
	if not reduced:_step=Vector4(foot.x,foot.y,0.,.77)

func grout(g:Vector2i,pos:Vector3,h:int)->void:
	if v.world.is_top_down():return
	var z:=zone(g)
	var density:int=[13,4,8,7,6,8,6,5,5,5][z]
	if (h>>6)%density!=0:return
	var spot:=pos+Vector3(TILE*.5,0.,TILE*.5)
	if v._seal!=VOID and (Vector2(spot.x,spot.z)-Vector2(v._seal)*TILE).length_squared()<27.:return
	var live:=true
	for at in [g,g+Vector2i(1,0),g+Vector2i(0,1),g+Vector2i(1,1)]:
		var c:Dictionary=v.world.cells.get(at,{})
		if int(c.get("hv",0))<1 or c.get("hf","")!="floor":return
		if int(c.get("hv",0))<2:live=false
	var size:=.734+float(h%13)*.021
	var mat:=Basis(Vector3.UP,float((h>>3)%4)*PI*.5+(h%5-2)*.088)
	var xf:=Transform3D(mat.scaled(Vector3.ONE*size),spot)
	v._add(INLAYS[z],xf)
	if not live:return
	if z==1:
		if h%4!=0:v._add("Undergrowth",Transform3D(mat.scaled(Vector3.ONE*.56),spot+mat.x*.48))
		if h%5==0:v._blooms.append(spot+Vector3.UP*.21)
	_centers[g]=[spot+Vector3.UP*.13,z]

func _fill_air()->void:
	if reduced or v.world.is_top_down() or _centers.is_empty():
		_air.hide()
		return
	var n:=0
	var points:MultiMesh=_air.multimesh
	var grid:=_centers.keys()
	grid.sort_custom(func(a:Vector2i,b:Vector2i):return a.distance_squared_to(_center)<b.distance_squared_to(_center))
	var center3:=Vector3(_center.x*TILE,0.,_center.y*TILE)
	_air.custom_aabb=AABB(center3-Vector3(16.,2.,16.),Vector3(32.,8.,32.))
	for g:Vector2i in grid:
		if g.distance_squared_to(_center)>53 or n>=LIMIT:break
		var row:Array=_centers[g]
		var pos:Vector3=row[0]
		var z:int=row[1]
		var hue:Color=HUE[z]
		for i in [3,7,9,4,4,6,8,7,6,9][z]:
			var h:=absi(g.x*1375739 ^ g.y*1176857 ^ i*256297)
			points.set_instance_transform(n,Transform3D(Basis.IDENTITY,pos))
			points.set_instance_custom_data(n,Color((h%321)/321.,((h>>7)%579)/579.,0.,(float(z)+.5)/10.))
			points.set_instance_color(n,hue)
			n+=1
			if n>=LIMIT:break
	points.visible_instance_count=n
	_air.visible=n>0
