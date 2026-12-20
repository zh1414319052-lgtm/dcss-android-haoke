extends RefCounted
## All mixes are local to this game. A single ceiling after summing both
## buses protects simultaneous hits. We never change the phone volume.
const OUTPUT:=&"Ember output"
const ACTION:=&"Ember effects"
const AMBIENT:=&"Ember space"
const DIR:="res://assets/ember/foley/"
const SOLES:={"slate":6,"velvet":4,"pool":4,"bronze":4,"mail":2,"moss":4,"cinder":4,"marble":4,"weave":2}
const NAMES:=[
	"arm arrival arrow axe beast bind bite blade blast block bolt bow brute clarity cloak cloth_drop coins combust current door0 door1 dread drink echo entrance equip fall farewell finish0 finish1 fist",
	"flare_hit flare flash flood forge furnace gear glade gravity graze guard heavy hex holy horn invoke_fire invoke_frost invoke_rose level mend mercury miss net new ooze orders paper plume pool_cast potion quake",
	"rage ratchet resist scroll seal_burst seal shatter shift shrink spark spray spring stab stone storm sunrise surge swarm swing0 swing1 swing2 tap throw vaulted venom vine ward whisper win"]
const RELEASE:={
	"flame":"invoke_fire","charm":"invoke_rose","iceblast":"invoke_frost",
	"mindburst":"whisper","morph":"pool_cast","acid":"pool_cast","paralyse":"hex",
	"roots":"whisper","warp":"whisper","dig":"throw","quicksilver":"current",
	"flood":"pool_cast","gravity":"whisper","mirror":"invoke_rose","thunder":"current"}
const BURST:={
	"flame":"combust","charm":"entrance","iceblast":"shatter","acid":"spray","paralyse":"seal_burst","dig":"quake",
	"mindburst":"echo","light":"holy","roots":"bind","warp":"gravity","morph":"shrink","quicksilver":"mercury",
	"flood":"flood","gravity":"gravity","mirror":"clarity","thunder":"storm","tremor":"quake","condense":"spray",
	"beasts":"dread","spiders":"vine","horn":"horn","quad":"rage","zig":"forge","flux":"hex",
	"heal":"mend","cure":"mend","ambrosia":"mend","magic":"clarity","enlighten":"sunrise","haste":"current",
	"rage":"rage","might":"blast","brilliance":"holy","attract":"gravity","veil":"cloak","cancel":"mercury",
	"moonshine":"echo","experience":"sunrise","mutate":"shrink","resist":"ward","bark":"vine",
	"identify":"clarity","teleport":"cloak","fear":"dread","summon":"echo","noise":"horn","hone":"forge",
	"temper":"forge","brand":"forge","torment":"dread","immolate":"combust","blink":"shift","reveal":"sunrise",
	"fog":"cloak","acquire":"holy","expose":"hex","silence":"cloak","forget":"echo","venom":"venom","butterflies":"swarm"}
const SPELL:=["spark","flare_hit","shatter","spray","flash","hex"]
const LIMIT:=12
var field:AudioStreamPlayer
var slots:Array[AudioStreamPlayer]=[]
var groups:Array[String]=[]
var ranks:=PackedInt32Array()
var birth:=PackedInt64Array()
var recent:Dictionary={}
var samples:Dictionary={}
var by_type:Dictionary={}
var _duck:=.0
var _swell:=.0
var _active:=false
var _focused:=true
var _game_bus:=-1
var _action_bus:=-1
var _air_bus:=-1
var _action_gain:=.0
var _ambience_gain:=.0
var _fx:=80
var _air:=60

static func bus(tag:StringName,sink:StringName)->int:
	var idx:=AudioServer.get_bus_index(tag)
	if idx<0:
		idx=AudioServer.get_bus_count()
		AudioServer.add_bus()
		AudioServer.set_bus_name(idx,tag)
	AudioServer.set_bus_send(idx,sink)
	return idx

func setup(parent:Node)->void:
	_game_bus=bus(OUTPUT,&"Master")
	_action_bus=bus(ACTION,OUTPUT)
	_air_bus=bus(AMBIENT,OUTPUT)
	if AudioServer.get_bus_effect_count(_game_bus)==0:
		var limiter:=AudioEffectHardLimiter.new()
		limiter.ceiling_db=-1.9
		limiter.release=.087
		AudioServer.add_bus_effect(_game_bus,limiter)
	AudioServer.set_bus_mute(_game_bus,false)
	levels(_fx,_air)
	for j in LIMIT:
		var voice:=AudioStreamPlayer.new()
		voice.name="Voice_%02d"%j
		voice.bus=ACTION
		parent.add_child(voice)
		slots.append(voice)
		groups.append("")
		ranks.append(0)
		birth.append(0)
	for words:String in NAMES:
		for id in words.split(" ",false):_load_sample(id)
	for surface:String in SOLES:
		for i in SOLES[surface]:_load_sample(surface+str(i),surface)
	field=AudioStreamPlayer.new()
	field.name="DungeonAir"
	field.stream=loop("hollow")
	field.volume_db=-22.6
	field.bus=AMBIENT
	parent.add_child(field)

func _load_sample(id:String,family:="")->void:
	var stream:=load(DIR+id+".wav") as AudioStream
	if stream==null:
		push_error("Missing audio "+id)
		return
	samples[id]=stream
	by_type[stream]=family if family!="" else (id.left(-1) if id.right(1).is_valid_int() else id)

func clip(id:String)->AudioStream:
	return samples.get(id)

func loop(id:String)->AudioStream:
	var stream:=load(DIR+id+".ogg") as AudioStreamOggVorbis
	if stream:stream.loop=true
	return stream

func levels(effects:int,space:int)->void:
	_fx=clampi(effects,0,100)
	_air=clampi(space,0,100)
	_action_gain=linear_to_db(pow(maxi(_fx,1)/80.,1.42))
	_ambience_gain=linear_to_db(pow(maxi(_air,1)/60.,1.71))
	if _air_bus<0:return
	AudioServer.set_bus_volume_db(_action_bus,_action_gain)
	AudioServer.set_bus_mute(_action_bus,_fx==0)
	AudioServer.set_bus_mute(_air_bus,_air==0)
	AudioServer.set_bus_volume_db(_air_bus,_ambience_gain-_duck)
	if _fx==0:clear()

func focus(awake:bool)->void:
	_focused=awake
	if _game_bus<0:return
	if not awake:clear()
	AudioServer.set_bus_mute(_game_bus,not awake)

func clear()->void:
	for p in slots:
		if p.playing:p.stop()
	recent.clear()
	_swell=.0

func tick(dt:float,running:bool)->void:
	if _game_bus<0:return
	var want:=running and _air>0 and _focused
	if want!=_active:
		_active=want
		if want:field.play()
		else:field.stop()
	var next:=_swell
	_swell=move_toward(_swell,.0,dt*11.5)
	if next==_duck:return
	_duck=move_toward(_duck,next,dt*94.)
	AudioServer.set_bus_volume_db(_air_bus,_ambience_gain-_duck)

func play(id:String,gain:float,pitch:=1.,priority:=3)->void:
	voice(clip(id),gain,pitch,priority)

func voice(stream:AudioStream,gain:float,pitch:float,priority:=0)->void:
	if not stream or not _focused or _fx==0 or slots.is_empty():return
	var key:=str(by_type.get(stream,""))
	var step:=key in SOLES
	var tiny:=key in ["tap","arm"]
	var tail:=key in ["fall","finish","cloth_drop","miss","graze"]
	if priority==0:
		priority=1 if step or key=="seal" else (2 if tiny or tail or key=="swing" else 3)
	var now:=Time.get_ticks_usec()
	var gap:=now-int(recent.get(key,-500000))
	# One audible response per contact frame. Keep a second hit from the
	# same cleave but leave the start of the first sample untouched.
	if gap<(64000 if step else (41000 if tiny or tail else 21500)):return
	if not step and gap<88000:gain-=3.4
	var which:=-1
	var rank:=priority+1
	var oldest:=now
	var same:=0
	var quiet:=false
	for i in slots.size():
		if not slots[i].playing:
			if not quiet:which=i
			quiet=true
			continue
		if groups[i]==key:same+=1
		if quiet or ranks[i]>priority or now-birth[i]<43000:continue
		if ranks[i]<rank or (ranks[i]==rank and birth[i]<oldest):
			which=i
			rank=ranks[i]
			oldest=birth[i]
	if which<0 or same>=(3 if priority>=3 or step else 2):return
	recent[key]=now
	if priority>=4:_swell=maxf(_swell,5.94)
	elif priority>=3:_swell=maxf(_swell,3.25)
	if _swell>3.9 and priority<3 and not tiny:gain-=3.11
	var p:=slots[which]
	if p.playing:p.stop()
	groups[which]=key
	ranks[which]=priority
	birth[which]=now
	p.stream=stream
	p.volume_db=gain-(1.78 if same>0 else .0)
	p.pitch_scale=clampf(pitch,.63,1.43)
	p.play()

func begin_power(id:String,via:String)->void:
	play("potion" if via=="potion" else ("scroll" if via=="scroll" else "arm"),-10.6 if via in ["scroll","potion"] else -15.2,.91 if id=="flame" else (1.14 if id=="iceblast" else 1.),3)

func flight(id:String)->void:
	play(RELEASE.get(id,"surge"),-6.4,1.,4)

func contact(id:String,self_use:bool,result:int,ground:bool,marks:int)->void:
	if result<0 and not self_use:
		play("resist",-6.4,.958,4)
		return
	if not self_use and result==0:
		if not (ground and id in ["iceblast","warp","roots","dig","flood","gravity","thunder"]) and marks==0:
			return
	var k:String=BURST.get(id,"spark")
	var loud:=-5.35 if self_use else -3.12
	if k in ["holy","clarity","ward","entrance","sunrise","mend"]:loud-=1.15
	play(k,loud,1.,5)

func hit_spell(school:int)->void:
	play(SPELL[clampi(school,0,SPELL.size()-1)],-5.2,randf_range(.965,1.033),4)
