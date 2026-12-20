extends Node
## The boot scene loads no combat HUD, 3D world, bestiary or records. The
## selected card lives in the actual lobby; no queued taps or run commands.
const Lobby=preload("res://scripts/ember_lobby.gd")
const PLAY:="res://scenes/PlayableDungeon.tscn"
var menu:Lobby
var _layer:CanvasLayer
var _retry:Button
var _loading:=false
var _pending:PackedScene
var _suspended:=false
var _mounting:=false
var _since:=0
var _last_pct:=-1

func _ready()->void:
	get_tree().quit_on_go_back=false
	_layer=CanvasLayer.new()
	_layer.layer=10
	add_child(_layer)
	menu=Lobby.new()
	_layer.add_child(menu)
	menu.setup(null)
	_retry=Lobby.Art.action(menu,"重新加载",_request,"compass",true,27)
	_retry.hide()
	menu.resized.connect(_arrange)
	_arrange()
	_request()

func _arrange()->void:
	_retry.position=menu._band.position
	_retry.size=menu._band.size

func _request()->void:
	if _loading or _pending or _mounting:return
	_retry.hide()
	menu._band.show()
	menu.stage("正在准备地牢")
	_since=Time.get_ticks_msec()
	_last_pct=-1
	_loading=ResourceLoader.load_threaded_request(PLAY,"PackedScene",false)==OK
	if not _loading:_failure()

func _failure()->void:
	_loading=false
	_pending=null
	_mounting=false
	menu._band.hide()
	_retry.text="场景加载失败，点此重试"
	_retry.show()
	_arrange()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_suspended=true
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		_suspended=false

func _process(_delta:float)->void:
	if _suspended or _mounting:return
	if _pending:
		_mount()
		return
	if not _loading:return
	var progress:=[]
	var state:=ResourceLoader.load_threaded_get_status(PLAY,progress)
	if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var amount:=clampi(floori(float(progress[0])*100.),0,100) if not progress.is_empty() else 0
		if amount!=_last_pct or Time.get_ticks_msec()-_since>=12000:
			_last_pct=amount
			var msg:="正在准备地牢" if Time.get_ticks_msec()-_since<12000 else "地牢仍在加载，请稍候"
			menu.stage(msg,amount,100 if amount>0 else 0)
		return
	_loading=false
	if state==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_failure()
		return
	_pending=ResourceLoader.load_threaded_get(PLAY) as PackedScene
	if not _pending:
		_failure()
		return
	menu.stage("正在点亮地牢")

func _mount()->void:
	_mounting=true
	var next:=_pending.instantiate()
	_pending=null
	if not next or not next.has_method("_build_title_overlay"):
		if next:next.free()
		_failure()
		return
	# Old touches on the progress band never reach a newly enabled button.
	_retry.hide()
	_retry.queue_free()
	menu.resized.disconnect(_arrange)
	next.set("_title_overlay",menu)
	var tree:=get_tree()
	get_parent().add_child(next)
	if tree.current_scene==self:tree.current_scene=next
	queue_free()
