class_name CoopStoryMirror
extends RuleStory
var connection: WeakRef
func send(name: String,args: Array = []) -> void:
	if connection!=null and connection.get_ref()!=null: connection.get_ref().command(name,args)
func accept_quest(id: String) -> bool: send("accept",[id]); return true
func abandon_quest(id: String) -> bool: send("abandon",[id]); return true
func travel_to(id: String) -> bool: send("travel",[id]); return true
func buy(id: String) -> Variant: send("buy",[id]); return null
## Instant Transfer runs on the host (same checks there); the cooldown is mirrored so the picker does not reopen at once.
func instant_transfer(key: String) -> Variant:
	var why: Variant = transfer_blocked()
	if why!=null: return why
	send("transfer",[key]); transfer_ready = game().time+TRANSFER_DELAY+TRANSFER_COOLDOWN; return null
func toggle_transfer_favorite(key: String) -> void:
	super.toggle_transfer_favorite(key); send("transfer_fav",[key])
func place_ki_mark() -> Variant:
	var why: Variant = super.place_ki_mark()
	if why==null: send("mark_place")
	return why
func rename_ki_mark(i: int,new_name: String) -> Variant:
	var why: Variant = super.rename_ki_mark(i,new_name)
	if why==null: send("mark_rename",[i,new_name])
	return why
func delete_ki_mark(i: int) -> void:
	super.delete_ki_mark(i); send("mark_delete",[i])
## The room's roster (snapshot "players", CoopRoom.player_list) minus you and anyone still in a menu.
func teammates() -> Array:
	var client: Variant = connection.get_ref() if connection!=null else null
	if client==null: return []
	var me: String = str(client.latest.get("self",""))
	return client.latest.get("players",[]).filter(func(p: Dictionary) -> bool: return str(p.get("id",""))!=me and bool(p.get("active",false)) and p.has("map"))
func call_teammates() -> Variant: send("summon"); return null
func use_item(id: String) -> bool: send("item",[id]); return true
func interact(_choose: bool = false) -> Variant: send("talk"); return "offer"
func track_quest(id: String) -> bool:
	if not super.track_quest(id): return false
	send("track",[id]); return true

func check_instant(_quest: Dictionary) -> void: pass
func update(_dt: float,_intents: Dictionary = {}) -> void: pass
