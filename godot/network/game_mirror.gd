class_name CoopGameMirror
extends RuleGame
var connection: WeakRef
func send(name: String,args: Array = []) -> void:
	if connection!=null and connection.get_ref()!=null: connection.get_ref().command(name,args)
func give_zeni(target_player_id: String,amount: Variant) -> Variant:
	var client: Variant = connection.get_ref() if connection!=null else null
	if client==null or not client.connected: return "Join a server to send zeni"
	var error := RuleZeniTransfer.amount_error(amount)
	if error!="": return error
	send("give_zeni",[target_player_id,amount])
	return null
func zeni_recipients() -> Array:
	var client: Variant = connection.get_ref() if connection!=null else null
	if client==null or not client.connected: return []
	var self_id: String = str(client.latest.get("self",""))
	var out := []
	for peer: Dictionary in client.latest.get("players",[]):
		if peer.id!=self_id: out.append({"id":str(peer.id),"name":str(peer.name)})
	return out
func set_style(id: String) -> Variant: send("set_style",[id]); return null
func select_form(id: String) -> Variant: send("form",[id]); return null
func choose_form_path(path: String) -> Variant: send("path",[path]); return null
func customize_appearance(changes: Dictionary) -> Variant: send("appearance",[changes]); return null
func equip_accessory(id: String) -> Variant: send("accessory",[id]); return null
func equip_outfit(id: String) -> bool: send("outfit",[id]); return true
func spend_stat_point(stat: String,amount: Variant = 1) -> Variant: send("stat",[stat,amount]); return null
func toggle_favorite_form(id: String) -> Variant: send("favorite",[id]); return true
class CombatMirror extends RuleCombat:
	var remote: Dictionary = {}
	func set_technique(id: String) -> bool: game.send("technique",[id]); return true
	func snapshot() -> Dictionary: return remote if not remote.is_empty() else super.snapshot()
	func avatar_state() -> Dictionary:
		return remote.get("avatar",{}).merged({"pos":p.pos,"yaw":p.yaw},true)
class KaiokenMirror extends RuleKaioken:
	var remote: Dictionary = {}
	func select(rank: int) -> Variant: game.send("kaioken_rank",[rank]); return null
	func snapshot() -> Dictionary: return remote if not remote.is_empty() else super.snapshot()
	func multiplier() -> float: return float(remote.get("multiplier",1))

func start_rift_mission(id: String) -> Variant:send("rift_start",[id]);return null
func enter_rift_hub() -> Variant:send("rift_hub");return null
func continue_rift_story() -> Variant:send("rift_continue");return null
func abandon_rift_mission() -> Variant:send("rift_abandon");return null
func equip_hero_card(id: String,index: Variant) -> Variant:send("hero_card",[id,index]);return null
func active_rift_mission() -> Dictionary:
	var client: Variant=connection.get_ref() if connection!=null else null
	return client.latest.get("rift",{}) if client!=null else {}

func simulates_rift() -> bool:return false
