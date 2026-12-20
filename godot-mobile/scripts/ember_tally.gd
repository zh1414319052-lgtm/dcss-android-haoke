extends RefCounted
## A spell can kill a target between two partial map updates. Store a bounded
## set of visible witnesses for this one command, never serialize them.
const Index=preload("res://scripts/ember_bestiary.gd")
const MAX_EVENTS:=64
var events:Array[Dictionary]=[]
var receipts:Array[Dictionary]=[]
var _verb:=RegEx.create_from_string(r"(?:^|[;；]\s*)(?:你击杀了?|你摧毁了?|你炸死了?|You (?:kill|destroy|blow up) (?:the )?)([^！!；;\n]{1,48})[！!](?:\s*[x×]([0-9]{1,2}))?")

func clear()->void:
	events.clear()
	receipts.clear()

func hit(w:Node,at:Vector2i,turn:int)->Array:
	if int(w.cells.get(at,{}).get("hv",0))!=2:return []
	for row in events:
		if row.turn==turn and row.at==at:return []
	var exact:=[]
	var nearby:={}
	for mid in w._monsters:
		var md:Dictionary=w._monsters[mid]
		if not Index.hostile_in_view(w,mid,md):continue
		var offset:Vector2i=md.grid-at
		if maxi(absi(offset.x),absi(offset.y))>1:continue
		var label:=str(md.get("zh",""))
		if label=="":continue
		nearby[label]=true
		if offset==Vector2i.ZERO:exact.append(label)
	if nearby.is_empty():return []
	if events.size()>=MAX_EVENTS:events.pop_front()
	var who:String=exact[0] if exact.size()==1 else ""
	var result:=[]
	events.append({"at":at,"turn":turn,"name":who,"near":nearby,"claimed":false})
	if who!="":result.append([who,turn])
	if not receipts.is_empty():_pair(result)
	return result

# Only the native monster damage channel contains the confirmed player kill.
# The message carries the original turn even when the next player state is here.
func receipt(text:String,turn:int)->Array:
	if turn<0:return []
	var result:=[]
	for hit_name in _verb.search_all(text):
		var qty:=clampi(int(hit_name.get_string(2)),1,MAX_EVENTS)
		if receipts.size()>=MAX_EVENTS:receipts.pop_front()
		receipts.append({"name":hit_name.get_string(1).strip_edges(),"turn":turn,"qty":qty})
	if not receipts.is_empty():_pair(result)
	return result

func _pair(result:Array)->void:
	for item in receipts:
		# A direct hit has already counted. Consume its line before allowing
		# a second kill of the same species to fill an unresolved position.
		for direct in [true,false]:
			if item.qty<=0:break
			for row in events:
				if item.qty<=0:break
				if row.claimed or row.turn!=item.turn:continue
				if direct:
					if row.name!=item.name:continue
				else:
					if row.name!="" or not row.near.has(item.name):continue
					row.name=item.name
					result.append([item.name,item.turn])
				row.claimed=true
				item.qty-=1
	for i in range(receipts.size()-1,-1,-1):
		if receipts[i].qty<=0:receipts.remove_at(i)
