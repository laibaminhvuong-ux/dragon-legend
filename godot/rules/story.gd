class_name RuleStory
extends RefCounted
const TALK_RANGE := 4.5
const PICKUP_RANGE := 2.6
var _game: WeakRef
var events: Object
var slot: Dictionary
var zone: RuleZone
var player: Dictionary
var state: Dictionary
var quests: Array = RuleTables.table("quests")
var npc_defs: Array = RuleTables.table("npcs")
var characters: Dictionary = RuleTables.table("characters")
var worlds: Dictionary = RuleTables.table("zones")
var narrative: Dictionary = RuleTables.table("narrative")
var quest: Dictionary = {}
var npc: Dictionary = {}
var positions: Dictionary = {}
var tracked_id: String = ""
var guide_pos: Variant = null
var guide_area := ""
var combat_available: bool = RuleTables.table("schema").combat_available
func _init(game: RuleGame,bus: Object = null) -> void:
	_game = weakref(game)
	events = bus if bus!=null else game.events
	slot = game.slot
	zone = game.zone
	player = game.player
	game.schema._ensure_story(slot)
	state = slot.story
	tracked_id = str(state.flags.get("trackedQuest",""))
	for q: Dictionary in quests:
		quest[q.id] = q
	for n: Dictionary in npc_defs:
		npc[n.id] = n
	var start_area: String = str(slot.zone) if zone.has_region(str(slot.zone)) else zone.id
	if start_area not in state.visited:
		state.visited.append(start_area)
	if start_area not in state.unlocked:
		state.unlocked.append(start_area)
	for q: Dictionary in active_quests():
		check_instant(q)
	game.combat.set_story(self)
func game() -> RuleGame:
	return _game.get_ref()
func emit(event: String,payload: Dictionary) -> void:
	if event=="dialogue":
		player.lockTarget = null   # talking lets go of a lock
	RuleRuntime.emit(events,event,payload)
func say(speaker: String,text: String,kind: String,id: String = "") -> void:
	emit("dialogue",{"speaker":speaker,"text":text,"kind":kind,"questId":id})
	emit("notify",{"text":speaker+": "+text})
func is_done(id: String) -> bool:
	var s: Dictionary = slot.quests.get(id,{})
	return s.get("status")=="done" or s.get("completions",0)>0
func is_active(id: String) -> bool:
	return slot.quests.get(id,{}).get("status")=="active"
func visible(n: Dictionary) -> bool:
	if not RuleSeason.row_on(n) or not zone.has_region(n.zone) or (n.has("after") and not is_done(n.after)) or (n.has("before") and is_done(n.before)) or (n.has("flagged") and not state.flags.get(n.flagged,false)):
		return false
	if n.has("afterStep") and not is_done(n.afterStep[0]) and not (is_active(n.afterStep[0]) and slot.quests[n.afterStep[0]].step>=n.afterStep[1]):
		return false
	return true
func npc_pos(n: Dictionary) -> Dictionary:
	if not positions.has(n.id):
		var p: Dictionary = zone.place_in(n.zone,n.x,n.z)
		if n.has("y"):
			p.y = float(n.y)+zone.lift_of(n.zone)
		# seated NPCs (King Yemmo on his throne) stay exactly where authored: free_position would push them out of the chair's collider
		positions[n.id] = RuleRuntime.position(Vector3(float(p.x),float(p.y),float(p.z))) if n.get("sit",false) and n.has("y") else RuleRuntime.position(zone.free_position(p))
	elif not n.has("y"):   # landmark platforms register when the world is built, after the first placement
		var at_p: Dictionary = positions[n.id]
		var top: float = zone.surface_top(float(at_p.x),float(at_p.z))
		if top>float(at_p.y)+0.001:
			at_p.y = top
	return positions[n.id]
func at(step: Dictionary) -> Dictionary:
	return zone.place_in(step.zone,step.get("x",0),step.get("z",0)) if zone.has_region(str(step.get("zone",""))) else {"x":step.get("x",0),"z":step.get("z",0)}
## The area the player stands in: the loaded area, or on a planet map the area around them.
func here() -> String:
	return game().current_region() if zone is RulePlanet else zone.id
## Only new fighters must finish childhood before the adult campaign.
func is_main(q: Dictionary) -> bool:
	return q.get("main",false) and (not q.get("origins",false) or state.flags.get("originsRequired",false))
func required_after(q: Dictionary) -> Array:
	var required: Array = q.get("after",[]).duplicate()
	if q.id=="m01_arrival" and not state.flags.get("originsRequired",false):
		required.erase("k07_piccor_jr")
	return required
func can_accept(q: Dictionary) -> bool:
	if not RuleSeason.row_on(q) or q.get("legacy",false) or q.get("automatic",false) or is_active(q.id) or (is_done(q.id) and not q.get("repeat",false)) or slot.level<q.get("level",1):
		return false
	if q.has("path") and not game().forms.has_form_path(slot,q.path):
		return false
	if q.has("races") and slot.race not in q.races:
		return false
	for id: String in required_after(q):
		if not is_done(id):
			return false
	return true
func active_quests() -> Array:
	# an event quest left active when its season ended sleeps until the event returns (no pickups, tracker, foes)
	return quests.filter(func(q: Dictionary) -> bool: return is_active(q.id) and RuleSeason.row_on(q))
func step_of(q: Dictionary) -> Dictionary:
	return q.steps[int(slot.quests[q.id].step)]
func advance(q: Dictionary,quiet: bool = false) -> void:
	var s: Dictionary = slot.quests[q.id]
	s.step += 1
	s.t = 0.0
	s.count = 0
	s.collected = []
	if s.step>=q.steps.size():
		complete(q)
		return
	if not quiet:
		emit("questProgress",{"id":q.id,"objective":step_of(q).text})
	emit("notify",{"text":q.title+": "+step_of(q).text})
	check_instant(q)
func check_instant(q: Dictionary) -> void:
	if not is_active(q.id):
		return
	var s: Dictionary = step_of(q)
	if s.type=="travel" and s.zone not in state.unlocked:
		state.unlocked.append(s.zone)
		emit("notify",{"text":"New world: "+worlds[s.zone].name})
	if (s.type=="level" and slot.level>=s.level) or (s.type=="travel" and here()==s.zone):
		advance(q)
func accept(q: Dictionary) -> void:
	var completions: int = int(slot.quests.get(q.id,{}).get("completions",0))
	slot.quests[q.id] = {"status":"active","step":0,"t":0.0,"count":0,"collected":[],"completions":completions}
	say(characters[npc[q.giver].who].name,q.offer,"offer",q.id)
	emit("questAccepted",{"id":q.id,"title":q.title})
	emit("notify",{"text":"New quest: %s. %s" % [q.title,q.steps[0].text]})
	check_instant(q)
func complete(q: Dictionary) -> void:
	var s: Dictionary = slot.quests[q.id]
	s.status = "repeatable" if q.get("repeat",false) else "done"
	s.completions = s.get("completions",0)+1
	var final_npc: String = q.steps.back().npc if q.get("dragonHunt",false) else q.giver
	say(characters[npc[final_npc].who].name,q.done,"done",q.id)
	var r: Dictionary = q.get("rewards",{})
	var xp: Variant = r.get("xp",0)
	if xp is String:
		xp = game().progression.xp_for_levels(int(slot.level),float(xp.substr(7))) if xp.begins_with("levels:") else maxf(40,RuleRuntime.js_round(game().progression.xp_to_next(int(slot.level))*float(xp.substr(6))))
	if r.get("zeni",0)!=0:
		game().add_zeni(r.zeni)
	slot.statPoints += r.get("statPoints",0)
	if r.get("restore",false):
		player.health = player.maxHealth
		player.ki = player.maxKi
	for id: String in r.get("moves",[]):
		var move: Dictionary = RuleTables.table("moves")[id]
		if id not in slot.moves and (move.get("races")==null or slot.race in move.races):
			slot.moves.append(id)
	for id: String in r.get("forms",[]):
		if game().forms.form_for_race(id,slot.race) and id not in slot.forms:
			slot.forms.append(id)
	for id: String in r.get("outfits",[]):
		if id not in slot.outfits:
			slot.outfits.append(id)
	for id: String in r.get("unlock",[]):
		if id not in state.unlocked:
			state.unlocked.append(id)
	for id: String in r.get("items",{}):
		state.items[id] = state.items.get(id,0)+r.items[id]
	for id: String in r.get("flags",[]):   # unlock flags (Winter Festival outfits, read by the outfit/character side)
		state.flags[id] = true
	emit("questCompleted",{"id":q.id,"title":q.title})
	emit("notify",{"text":"Quest complete: %s (+%s XP)" % [q.title,xp]})
	if xp:
		game().add_xp(xp)
	else:
		emit("stats",game().hud())
	for a: Dictionary in active_quests():
		check_instant(a)
func quest_place(q: Dictionary) -> Variant:
	if not is_active(q.id):
		return npc.get(q.giver,{}).get("zone")
	var s: Dictionary = step_of(q)
	return npc.get(s.npc,{}).get("zone") if s.type=="talk" else s.get("zone")
func story_quests() -> Array:
	return quests.filter(func(q: Dictionary) -> bool: return is_main(q) and not q.get("legacy",false) and not q.get("automatic",false) and (is_active(q.id) or can_accept(q)))
func tasks_here() -> Array:
	return story_quests().filter(func(q: Dictionary) -> bool: return quest_place(q)==here()).map(func(q: Dictionary) -> String: return q.title)
## The pilot's destinations; any=true (Instant Transfer) skips the pilot's "finish the local story first" rule.
func travel_options(any: bool = false) -> Array:
	if game().rift!=null and game().rift.active():return []
	if not any and not tasks_here().is_empty():
		return []
	var next: Array = []
	for q: Dictionary in story_quests():
		var z: Variant = quest_place(q)
		if z!=null and z!=here() and z not in next:
			next.append(z)
	for q: Dictionary in quests:
		if not is_main(q) or q.get("legacy",false) or q.get("automatic",false) or is_done(q.id) or is_active(q.id):
			continue
		if q.has("races") and slot.race not in q.races:
			continue
		if q.has("path") and not game().forms.has_form_path(slot,q.path):
			continue
		var after_done: bool = true
		for id: String in required_after(q):
			after_done = after_done and is_done(id)
		if not after_done:
			continue
		var z: Variant = npc.get(q.giver,{}).get("zone")
		if z!=null and z!=here() and z not in next:
			next.append(z)
		break
	var out: Array = []
	var order: Array = next.duplicate()
	var planets: Dictionary = {}
	for z: String in state.unlocked:
		if z not in order:
			order.append(z)
		if worlds.has(z):
			planets[str(worlds[z].get("planet",""))] = true
	# open-world towns on any planet you have reached are always listed, found on foot or not (user: "can't find Snowpeak Village")
	for z: String in worlds:
		if z not in order and str(worlds[z].get("kind",""))=="town" and planets.has(str(worlds[z].get("planet",""))):
			order.append(z)
	for z: String in order:
		if z==here() or z==zone.id or z=="test" or not worlds.has(z):
			continue
		var need: int = travel_level(z)
		out.append({"zone":z,"story":z in next,"name":worlds[z].name,"planet":worlds[z].planet,"level":need,"locked":int(slot.level)<need})
	return out
func travel_guide() -> Variant:
	# no pilot inside a building (in-game check 2026-11-13: he stood in the room and took the exit door's interact)
	if str(zone.def.get("kind",""))=="interior" or travel_options().is_empty():
		return null
	if guide_pos==null or guide_area!=here():
		guide_area = here()
		var tp_v: Variant = zone.region_travel_point(guide_area)
		var tp: Dictionary = tp_v if tp_v!=null else zone.region_spawn(guide_area)
		var p: Dictionary = zone.place(0,tp.z+4) if zone.def.terrain.has("path") else {"x":tp.x+2.5,"z":tp.z+2.5}
		guide_pos = RuleRuntime.position(zone.free_position(p))
	var n: Dictionary = {"id":"travel_guide_"+zone.id,"name":RuleRuntime.rename_text("Capsule Corp Pilot"),"look":{"race":"Human","skin":0,"face":"Calm","hair":"Short","hairColor":2,"build":"Average","outfit":"CapsuleCorp","outfitTint":4},"scale":1,"rot":0,"boss":false,"marker":"✈","main":true,"guide":true}
	n.merge(guide_pos)
	return n
func pads() -> Array:
	return []
func track_quest(id: String) -> bool:
	if not is_active(id):
		return false
	tracked_id = id
	state.flags.trackedQuest = id
	return true
func npcs() -> Array:
	var out: Array = []
	if game().rift!=null and game().rift.active():return out
	for n: Dictionary in npc_defs:
		if not visible(n):
			continue
		var marker: Variant = null
		for q: Dictionary in active_quests():
			var s: Dictionary = step_of(q)
			if s.type=="talk" and s.npc==n.id:
				marker = "?"
			if s.type=="defeat" and s.enemy==n.id:
				marker = "⚔"
		var main: bool = false
		for q: Dictionary in quests:
			if q.giver==n.id and can_accept(q):
				if marker==null:
					marker = "!"
				if is_main(q) and marker=="!":
					main = true
		var c: Dictionary = characters[n.who]
		var row: Dictionary = {"id":n.id,"name":c.name,"style":c.get("style","turtle"),"look":c.get("look"),"dragon":c.get("dragon"),"scale":c.get("scale",1),"rot":n.get("rot",0),"boss":n.get("boss",false),"marker":marker,"main":main,"sit":n.get("sit",false)}
		row.merge(npc_pos(n))
		out.append(row)
	var guide: Variant = travel_guide()
	if guide!=null:
		out.append(guide)
	var recruiter: Variant = rift_recruiter()
	if recruiter!=null:out.append(recruiter)
	return out
func travel_to(id: String) -> bool:
	var guide: Variant = travel_guide()
	if guide==null or player.health<=0 or distance(guide)>TALK_RANGE*1.1:
		return false
	for option: Dictionary in travel_options():
		if option.zone==id and option.get("locked",false):
			emit("notify",{"text":"Reach Lv. %d to travel to %s. Train with patrols and side quests first." % [int(option.level),option.name]})
			return false
		if option.zone==id:
			_go(id,str(option.name))
			return true
	return false
func _go(id: String,where: String) -> void:
	if id not in state.unlocked:
		state.unlocked.append(id)
	if zone.has_region(id) and zone is RulePlanet:   # same planet: fly there, no loading
		var sp: Dictionary = zone.region_spawn(id)
		player.pos = Vector3(sp.x,zone.height_at(sp.x,sp.z)+0.2,sp.z)
		player.vel = Vector3.ZERO
		slot.zone = id
		guide_pos = null
		emit("notify",{"text":"Flew to %s." % where})
		emit("teleport",{"zone":id})
		return
	emit("notify",{"text":"Travelling to %s..." % where})
	emit("travel",{"zone":id})

# ---- special events (data events.json; the guild's Event Map, ui/event_map.gd) ----
## Go: point the waypoint at the event's start (its NPC, else its spot) until the player gets there.
func guide_event(id: String) -> bool:
	if not RuleTables.table("events").has(id) or event_target(id)==null:
		return false
	state.flags.eventGuide = id
	return true
func stop_event_guide() -> void:
	state.flags.erase("eventGuide")
## Where an event starts: {zone, x, z[, y]} in this map's coordinates when its area is loaded, else area-local.
func event_target(id: String) -> Variant:
	var g: Dictionary = RuleTables.table("events").get(id,{}).get("guide",{})
	if g.is_empty():
		return null
	if str(g.get("npc",""))=="rift_recruiter":   # Archivist Tem stands beside the pilot of whatever area you are in
		var r: Variant = rift_recruiter()
		if r!=null:
			return {"zone":here(),"x":r.x,"y":r.y,"z":r.z}
	var n: Dictionary = npc.get(str(g.get("npc","")),{})
	if not n.is_empty():
		return step_target({"type":"talk","npc":n.id})
	var z: String = str(g.zone)
	var out: Dictionary = zone.place_in(z,float(g.x),float(g.z)) if zone.has_region(z) else {"x":float(g.x),"z":float(g.z)}
	out.zone = z
	return out
func event_route() -> Variant:
	var id: String = str(state.flags.get("eventGuide",""))
	var ev: Dictionary = RuleTables.table("events").get(id,{})
	var t: Variant = event_target(id) if not ev.is_empty() else null
	if t==null:
		state.flags.erase("eventGuide")
		return null
	var out := {"eventId":id,"title":str(ev.name),"text":str(ev.guide.get("start",ev.name)),"kind":"event","zone":t.zone}
	if zone.has_region(str(t.zone)):
		out.merge(t,true)
		if distance(out)<6.0:
			state.flags.erase("eventGuide")
			emit("notify",{"text":"%s starts here." % ev.name})
			return null
	else:
		var guide: Variant = travel_guide()
		var destination: String = worlds.get(str(t.zone),{}).get("name",str(t.zone))
		out.kind = "travel" if guide!=null else "blocked"
		out.text = "Visit the travel pilot for %s · %s" % [destination,out.text] if guide!=null else "Finish local story tasks to reach %s · %s" % [destination,out.text]
		if guide!=null: out.merge({"x":guide.x,"y":guide.y,"z":guide.z})
	if out.has("x"):
		out.y = out.get("y",zone.height_at(out.x,out.z))
	return out
## Fast travel to an event's area (from the Event Map): null when on the way, else why not.
func event_travel(id: String) -> Variant:
	var ev: Dictionary = RuleTables.table("events").get(id,{})
	if ev.is_empty():
		return "No such event."
	if str(ev.get("unlock",""))=="rift":
		return game().enter_rift_hub()
	if not RuleSeason.active(id):
		return "%s has not started yet." % ev.name
	if game().rift!=null and game().rift.active():
		return "Finish the Rift mission first."
	if player.health<=0:
		return "Recover before travelling."
	var z: String = str(ev.guide.zone)
	var where: String = str(worlds.get(z,{}).get("name",z))
	if z not in state.unlocked:
		return "Fast travel opens once you have been to %s." % where
	if int(slot.level)<travel_level(z):
		return "Reach Lv. %d to travel to %s." % [travel_level(z),where]
	guide_event(id)
	if z!=here():
		_go(z,where)
	return null
## A dated event (events.json `from`/`to`) that is live and not yet announced to this fighter, or the Time Nexus once Rift
## Patrol opens (key "rift"): {id, key, name, start[, title]}, else null.
## One notice per event per run of its window (key "<id>:<year it opened>", kept in flags.eventNotices).
func event_notice(date: Dictionary = {}) -> Variant:
	var today: Dictionary = date if not date.is_empty() else Time.get_date_dict_from_system()
	var seen: Array = state.flags.get("eventNotices",[])
	var events: Dictionary = RuleTables.table("events")
	var rift: RuleRiftPatrol = game().rift
	if events.has("rift") and "rift" not in seen and rift!=null and rift.available() and not state.flags.get("riftPatrol",false):
		return {"id":"rift","key":"rift","name":str(events.rift.name),"title":"The Time Nexus is open",
			"start":"Rift Patrol is recruiting. Archivist Tem waits beside every travel pilot."}   # once, when the main story ends
	for id: String in events:
		var ev: Dictionary = events[id]
		if not ev.has("from") or not ev.has("guide") or not (RuleSeason.active(id) if date.is_empty() else RuleSeason.active(id,date)):
			continue
		var opened: int = int(today.get("year",2000))-(1 if int(today.month)*100+int(today.day)<int(ev.from[0])*100+int(ev.from[1]) else 0)
		var key: String = "%s:%d" % [id,opened]
		if key not in seen:
			return {"id":id,"key":key,"name":str(ev.name),"start":str(ev.guide.get("start",""))}
	return null
func dismiss_event_notice(key: String) -> void:
	var seen: Array = state.flags.get("eventNotices",[]).duplicate()
	if key not in seen:
		seen.append(key)
	state.flags.eventNotices = seen.slice(-20)
## The notice's "Go now": an Instant Transfer to the event's start when learned and allowed, else the Event Map's
## waypoint. null when on the way, else the toast to show.
func event_go_now(id: String) -> Variant:
	if str(RuleTables.table("events").get(id,{}).get("unlock",""))=="rift":
		return event_travel(id)   # the Event Map's way in: straight through the Time Nexus gate
	if not guide_event(id):
		return "No route to that event from here."
	var why: Variant = transfer_blocked()
	if why!=null:
		return "Waypoint set. Follow the marker." if not transfer_learned() else "Waypoint set. %s" % why
	var err: Variant = instant_transfer("objective")
	return null if err==null else "Waypoint set. %s" % err
# ---- Instant Transfer (the I key, ui/transfer_picker.gd): jump to the next objective, an unlocked area or a named spot ----
const TRANSFER_COOLDOWN := 3.0
const TRANSFER_DELAY := 0.45   # the forehead pose + departure columns play before you vanish
const TRANSFER_FAVS_MAX := 24
var transfer_pending: Dictionary = {}
var transfer_ready := 0.0
## Learned from the Yardrat Elder's quest (move InstantTransmission, or its reward item on older saves).
func transfer_learned() -> bool:
	return "InstantTransmission" in slot.get("moves",[]) or int(state.items.get("instantTransmission",0))>0
## Why Instant Transfer can't be used right now, or null.
func transfer_blocked() -> Variant:
	if not transfer_learned():
		return "You haven't learned Instant Transfer yet."
	if game().rift!=null and game().rift.active():
		return "Not during a Rift mission."
	if str(zone.def.get("kind",""))=="interior":
		return "Step outside first."
	if player.health<=0 or player.stun>0:
		return "Get back on your feet first."
	for e: Dictionary in game().combat.enemies:
		if e.get("boss",false) and e.health>0 and e.get("aggro",false):
			return "Not in the middle of a boss fight."
	if not transfer_pending.is_empty():
		return "Already on your way."
	if game().time<transfer_ready:
		return "Instant Transfer is recharging (%d s)." % ceili(transfer_ready-game().time)
	return null
## Picker rows, objective first: {key, group objective|place|spot, name, sub, zone, x?, z?, rift?, locked, level, fav}.
## Places reuse the pilot's list (same unlock and level rules); spots are named landmarks and quest NPCs in this area.
func transfer_options() -> Array:
	var out: Array = []
	var obj: Variant = _transfer_objective()
	if obj!=null:
		out.append(obj)
	for o: Dictionary in travel_options(true):
		if str(worlds[o.zone].get("kind",""))=="interior":   # rooms are entered through their doors
			continue
		out.append({"key":"zone:"+str(o.zone),"group":"place","name":str(o.name),"sub":str(o.planet)+(" · Lv. %d" % int(o.level) if int(o.level)>0 else ""),
			"zone":str(o.zone),"locked":bool(o.locked),"level":int(o.level)})
	var area: String = here()
	for l: Dictionary in zone.landmarks:
		var lr: String = str(l.get("region","")) if l.get("region")!=null else zone.region_at(float(l.x),float(l.z))
		if not l.has("name") or lr!=area:
			continue
		var spot: Dictionary = {"x":float(l.x),"z":float(l.z)}
		if str(l.get("type",""))!="town":   # in front of it (its door side), not on top of it; towns keep their plaza
			var front: float = float(l.get("collide",4.0))*float(l.get("scale",1.0))+3.0
			spot = {"x":float(l.x)+sin(float(l.rot))*front,"z":float(l.z)+cos(float(l.rot))*front,"lx":float(l.x),"lz":float(l.z)}
		for d: Dictionary in zone.doors():   # a building's door is a safe place to land; its centre is the roof
			if str(d.name)==str(l.name) and not d.get("exit",false):
				spot = {"x":float(d.x),"z":float(d.z)}
		out.append({"key":"spot:"+str(l.name),"group":"spot","name":str(l.name),"sub":str(worlds.get(area,{}).get("name",area)),"zone":area,"x":spot.x,"z":spot.z,
			"lookX":spot.get("lx",float(l.x)),"lookZ":spot.get("lz",float(l.z)),"locked":false,"level":0})
	for n: Dictionary in npcs():
		if n.get("marker")==null or n.get("guide",false) or n.get("rift",false) or n.boss or zone.region_at(float(n.x),float(n.z))!=area:
			continue
		out.append({"key":"npc:"+str(n.id),"group":"spot","name":str(n.name),"sub":"Quest","zone":area,"x":float(n.x),"z":float(n.z),"locked":false,"level":0})
	var favs: Array = slot.loadout.get("transferFavs",[])
	for r: Dictionary in out:
		r.fav = str(r.key) in favs
	var objective: Array = out.filter(func(r: Dictionary) -> bool: return r.group=="objective")
	var rest: Array = out.filter(func(r: Dictionary) -> bool: return r.group!="objective")
	return objective+_mark_rows()+_mate_rows()+rest.filter(func(r: Dictionary) -> bool: return r.fav)+rest.filter(func(r: Dictionary) -> bool: return not r.fav)
## Ki Marks (slot.loadout.kiMarks): on this map a jump to the spot; on another map a trip that lands there.
func _mark_rows() -> Array:
	var out: Array = []
	var marks: Array = ki_marks()
	for i: int in marks.size():
		var m: Dictionary = marks[i]
		var area: String = str(worlds.get(str(m.zone),{}).get("name",m.zone))
		var row: Dictionary = {"key":"mark:%d" % i,"group":"mark","mark":i,"name":str(m.name),"sub":"" if str(m.name).begins_with(area) else area,
			"zone":str(m.zone),"locked":false,"level":0,"fav":false}
		_land_or_arrive(row,str(m.map),float(m.x),float(m.z))
		out.append(row)
	return out
## Teammates in this co-op room: land beside them; their area must be one you could travel to, and not a room or a
## Rift mission (refused with why).
func _mate_rows() -> Array:
	var out: Array = []
	for t: Dictionary in teammates():
		var area: String = str(t.zone)
		var row: Dictionary = {"key":"mate:"+str(t.id),"group":"mate","name":str(t.name),"zone":area,"locked":false,"level":0,"fav":false,
			"sub":"%s · Lv. %d" % [str(worlds.get(area,{}).get("name",area)),int(t.level)]}
		if bool(t.get("indoors",false)):
			row.refuse = "%s is indoors. Try again once they step outside." % t.name
		elif bool(t.get("rift",false)):
			row.refuse = "%s is on a Rift mission." % t.name
		elif area!=here() and area not in state.unlocked:
			row.refuse = "You haven't been to %s yet." % worlds.get(area,{}).get("name",area)
		_land_or_arrive(row,str(t.map),float(t.x),float(t.z))
		out.append(row)
	return out
## Same map: land at (x, z). Another map: travel to the row's area, then land at (x, z) there (slot.transferArrive),
## with that area's level gate.
func _land_or_arrive(row: Dictionary,map: String,x: float,z: float) -> void:
	if map==str(zone.id):
		row.merge({"x":x,"z":z})
		return
	row.arrive = {"map":map,"x":x,"z":z,"name":str(row.name)}
	if worlds.has(str(row.zone)) and str(row.zone)!=here():
		row.level = travel_level(str(row.zone))
		row.locked = int(slot.level)<int(row.level)
## Other fighters in this co-op room (CoopRoom.teammates); none when playing alone.
func teammates() -> Array:
	var party: WeakRef = game().combat.party
	return party.get_ref().teammates(str(player.id)) if party!=null and party.get_ref()!=null else []
## "Call teammates": the room asks them over (CoopStoryMirror sends `summon`); playing alone there is no one to call.
func call_teammates() -> Variant:
	return "Calling teammates works in co-op."
## The HUD arrow's target (navigation(): tracked / main quest, event waypoint), else the next main quest's giver, else
## the Rift story's next chapter.
func _transfer_objective() -> Variant:
	var route: Variant = navigation()
	if route==null:
		for q: Dictionary in quests:
			if is_main(q) and can_accept(q):
				var t: Variant = step_target({"type":"talk","npc":q.giver})
				if t!=null:
					route = {"title":q.title,"text":"Talk to "+str(characters[npc[q.giver].who].name),"zone":t.zone,"kind":"offer"}
					if zone.has_region(str(t.zone)):
						route.merge(t)
				break
	if route==null:
		var rs: Dictionary = game().rift_story()
		if not rs.is_empty() and not rs.get("done",false):
			return {"key":"objective","group":"objective","name":"Rift story · Chapter %d" % int(rs.chapter),"sub":str(rs.name),"zone":str(rs.zone),"rift":true,"locked":false,"level":0}
		return null
	var z: String = str(route.get("zone",here()))
	var row: Dictionary = {"key":"objective","group":"objective","name":str(route.get("title","Objective")),"sub":str(route.get("text","")),"zone":z,"locked":false,"level":0}
	if zone.has_region(z):
		if route.has("x") and str(route.get("kind","")) not in ["travel","blocked"]:
			row.merge({"x":float(route.x),"z":float(route.z)})
		else:
			var sp: Dictionary = zone.region_spawn(z) if zone is RulePlanet else zone.spawn
			row.merge({"x":float(sp.x),"z":float(sp.z)})
	elif not worlds.has(z) or z=="test":
		return null
	else:
		row.level = travel_level(z)
		row.locked = int(slot.level)<row.level
	return row
func toggle_transfer_favorite(key: String) -> void:
	var favs: Array = slot.loadout.get("transferFavs",[]).duplicate()
	if key in favs:
		favs.erase(key)
	elif favs.size()<TRANSFER_FAVS_MAX:
		favs.append(key)
	if favs.is_empty():
		slot.loadout.erase("transferFavs")
	else:
		slot.loadout.transferFavs = favs
## Starts a jump to the row with this key: null when on the way, else why not. The landing happens TRANSFER_DELAY later.
func instant_transfer(key: String) -> Variant:
	var why: Variant = transfer_blocked()
	if why!=null:
		return why
	var row: Dictionary = {}
	for r: Dictionary in transfer_options():
		if r.key==key:
			row = r
	if row.is_empty():
		return "You can't sense that place from here."
	if row.has("refuse"):
		return row.refuse
	if row.locked:
		return "Reach Lv. %d to travel to %s." % [int(row.level),worlds.get(str(row.zone),{}).get("name",row.name)]
	var c: RuleCombat = game().combat
	player.attackSerial += 1
	player.vel = Vector3.ZERO
	emit("attack",c.skill_packet(_transfer_context(),"release",{"id":player.id,"kind":"cross","pose":"forehead_transfer","pos":player.pos,"transfer":true}))
	transfer_pending = {"row":row,"at":game().time+TRANSFER_DELAY}
	transfer_ready = game().time+TRANSFER_DELAY+TRANSFER_COOLDOWN
	return null
func _transfer_context() -> Dictionary:
	return {"presentation_version":1,"move_id":"InstantTransmission","actor_id":player.id,"action_sequence":int(player.attackSerial),
		"seed":int(player.attackSerial),"color":RuleRuntime.ki_color(slot.appearance)}
func _transfer_land(row: Dictionary) -> void:
	transfer_pending = {}
	if row.get("rift",false):
		var err: Variant = game().continue_rift_story()
		if err is String: emit("notify",{"text":err})
		return
	if not row.has("x"):
		if row.has("arrive"):
			slot.transferArrive = row.arrive.duplicate()   # landed by update() once the new map is loaded
		_go(str(row.zone),str(worlds.get(str(row.zone),{}).get("name",row.name)))
		return
	_transfer_place(row)
## After a cross-map Instant Transfer: put the fighter at the saved landing spot on the map that just loaded.
func _transfer_arrive() -> void:
	var a: Variant = slot.get("transferArrive")
	slot.erase("transferArrive")
	if a is Dictionary and str(a.get("map",""))==str(zone.id):
		_transfer_place(a,false)
## glide: the camera glides from where you left (same map); a new map keeps the cut.
func _transfer_place(row: Dictionary,glide: bool = true) -> void:
	var p: Vector3 = transfer_spot(float(row.x),float(row.z))
	player.pos = p
	player.vel = Vector3.ZERO
	player.lockTarget = null
	player.flying = false
	player.onGround = true
	var look := Vector2(float(row.get("lookX",row.x))-p.x,float(row.get("lookZ",row.z))-p.z)
	if look.length()>0.5:
		player.yaw = atan2(look.x,look.y)   # face what you came for
	if zone is RulePlanet:
		slot.zone = zone.region_at(p.x,p.z) if zone.region_at(p.x,p.z)!="" else str(row.get("zone",here()))
	emit("attack",game().combat.skill_packet(_transfer_context(),"impact",{"id":player.id,"pos":p,"destination":p,"transfer":true,"glide":glide}))
	emit("notify",{"text":"Instant Transfer: %s." % row.name})
# ---- Ki Marks: up to 3 spots a fighter marks to come back to by Instant Transfer (slot.loadout.kiMarks) ----
const KI_MARKS_MAX := 3
func ki_marks() -> Array:
	return slot.loadout.get("kiMarks",[])
## Marks where you stand, named "<Area> · <nearest named landmark>": null, or why not.
func place_ki_mark() -> Variant:
	if not transfer_learned():
		return "You haven't learned Instant Transfer yet."
	if game().rift!=null and game().rift.active():
		return "Not during a Rift mission."
	if str(zone.def.get("kind",""))=="interior":
		return "Ki Marks can't be placed indoors."
	var marks: Array = ki_marks().duplicate(true)
	if marks.size()>=KI_MARKS_MAX:
		return "You can hold %d Ki Marks. Delete one first." % KI_MARKS_MAX
	var area: String = here()
	var name: String = str(worlds.get(area,{}).get("name",area))
	var best: float = 150.0
	var near_name := ""
	for l: Dictionary in zone.landmarks:
		var lr: String = str(l.get("region","")) if l.get("region")!=null else zone.region_at(float(l.x),float(l.z))
		var d: float = Vector2(float(l.x)-player.pos.x,float(l.z)-player.pos.z).length()
		if l.has("name") and lr==area and d<best and str(l.name)!=name:
			best = d
			near_name = str(l.name)
	if near_name!="":
		name += " · "+near_name
	marks.append({"name":name,"map":str(zone.id),"zone":area,"x":snappedf(player.pos.x,0.01),"z":snappedf(player.pos.z,0.01)})
	slot.loadout.kiMarks = marks
	emit("notify",{"text":"Ki Mark placed: %s." % name})
	return null
func rename_ki_mark(i: int,new_name: String) -> Variant:
	var text: String = new_name.strip_edges().left(32)
	if i<0 or i>=ki_marks().size():
		return "That Ki Mark is gone."
	if text=="":
		return "Give the mark a name."
	slot.loadout.kiMarks[i].name = text
	return null
func delete_ki_mark(i: int) -> void:
	var marks: Array = ki_marks().duplicate(true)
	if i>=0 and i<marks.size():
		marks.remove_at(i)
	if marks.is_empty():
		slot.loadout.erase("kiMarks")
	else:
		slot.loadout.kiMarks = marks
## A standing spot near (x, z): outside every collider (free_position), on the floor you would walk on (ground_at
## with a step's reach, so never under a floor or on a roof), not in water, not inside a building.
func transfer_spot(x: float,z: float) -> Vector3:
	zone.ensure_landmark_collision()
	for r: float in [3.0,6.0,10.0,16.0,26.0]:
		for i: int in 8:
			var a: float = i*PI/4.0
			var p: Vector3 = zone.free_position({"x":x+sin(a)*r,"z":z+cos(a)*r})
			if zone.surface_at(p.x,p.z)=="water" or not zone.inside_building(p.x,p.z).is_empty():
				continue
			p.y = maxf(p.y,zone.ground_at(p.x,p.z,p.y))
			if zone.ceiling()<INF and p.y>zone.ceiling():
				continue
			return p
	var sp: Dictionary = zone.region_spawn(here())
	return zone.free_position({"x":float(sp.x),"z":float(sp.z)})
func distance(p: Dictionary) -> float:
	return Vector2(p.x-player.pos.x,p.z-player.pos.z).length()
const DOOR_RANGE := 2.6
## The building door within reach, or null.
func door_here() -> Variant:
	var best: Variant = null
	var bd: float = DOOR_RANGE
	if not zone.has_method("doors"):
		return null
	for d: Dictionary in zone.doors():
		var dist: float = distance(d)
		if dist<bd:
			bd = dist
			best = d
	return best
func interaction() -> Variant:
	var nearest: Variant = null
	var best: float = TALK_RANGE
	for n: Dictionary in npcs():
		var d: float = distance(n)
		if d<best and absf(n.y-player.pos.y)<4 and not n.boss:
			best = d
			nearest = {"id":n.id,"name":n.name,"action":"Travel" if n.get("guide",false) else "Quests" if n.marker=="!" else "Talk","distance":d}
	# a building door when nobody is near, or when you stand closer to the door than to anyone (in-game check
	# 2026-11-13: Master Roshu 3 m from Kama House's door took the key, so the house could not be entered)
	var door: Variant = door_here()
	if door!=null and (nearest==null or distance(door)<float(nearest.distance)):
		nearest = {"id":"door","name":str(door.name),"action":"Leave" if door.get("exit",false) else "Enter","distance":distance(door)}
	return nearest
func shop() -> Array:
	var out: Array = []
	for id: String in RuleTables.table("rpg").SHOP:
		var row: Dictionary = RuleTables.table("rpg").SHOP[id].duplicate()
		row.id = id
		out.append(row)
	for id: String in RuleTables.table("outfits"):
		var o: Dictionary = RuleTables.table("outfits")[id]
		if o.get("unlock")=="shop" and game().schema.outfit_allowed(id,slot.race):
			out.append({"id":id,"name":o.name,"price":o.price,"description":"Cosmetic outfit. Equip it from your fighter journal.","owned":id in slot.outfits})
	return out
func buy(id: String) -> Variant:
	var near_npc: Variant = interaction()
	if player.health<=0 or near_npc==null or not near_npc.id.begins_with("guide_"):
		return "Visit a nearby Training Guide to shop."
	var item: Dictionary = {}
	for row: Dictionary in shop():
		if row.id==id:
			item = row
	if item.is_empty() or item.get("owned",false):
		return "That item is unavailable or already owned."
	if slot.zeni<item.price:
		return "Not enough zeni. Complete patrols and story quests to earn more."
	game().add_zeni(-item.price)
	if RuleTables.table("rpg").SHOP.has(id):
		state.items[id] = state.items.get(id,0)+1
	else:
		slot.outfits.append(id)
	emit("notify",{"text":"Purchased %s." % item.name})
	return null
func use_item(id: String) -> bool:
	var item: Dictionary = RuleTables.table("rpg").SHOP.get(id,{})
	if player.health<=0 or item.is_empty() or state.items.get(id,0)<=0 or (player.health>=player.maxHealth and player.ki>=player.maxKi):
		return false
	state.items[id] -= 1
	player.health = minf(player.maxHealth,player.health+player.maxHealth*item.heal)
	player.ki = minf(player.maxKi,player.ki+player.maxKi*item.heal)
	emit("notify",{"text":"Used %s." % item.name})
	return true
func accept_quest(id: String) -> bool:
	if game().rift!=null and game().rift.active():return false
	var q: Dictionary = quest.get(id,{})
	var n: Dictionary = npc.get(q.get("giver",""),{})
	if player.health<=0 or q.is_empty() or n.is_empty() or not visible(n) or not can_accept(q):
		return false
	var p: Dictionary = npc_pos(n)
	if distance(p)>TALK_RANGE*1.1 or absf(p.y-player.pos.y)>4:
		return false
	accept(q)
	return true
func abandon_quest(id: String) -> bool:
	if not is_active(id):
		return false
	slot.quests[id].status = "abandoned"
	emit("notify",{"text":"Quest abandoned. Speak to its giver to start again."})
	return true
func enemy_defeated(enemy: String,defeated_zone: String = "") -> void:
	if game().rift!=null and game().rift.active():
		game().rift.enemy_defeated(enemy)
		return
	if defeated_zone!="" and defeated_zone!=zone.id and not zone.has_region(defeated_zone):
		return
	for q: Dictionary in active_quests():
		var s: Dictionary = step_of(q)
		if s.type=="defeat" and s.enemy==enemy and zone.has_region(s.zone):
			var st: Dictionary = slot.quests[q.id]
			st.count += 1
			emit("questProgress",{"id":q.id,"objective":s.text})
			if st.count>=s.get("count",1):
				advance(q)
## Enemies the active quests need on this map. A boss (one kill) is one enemy at its spot; a group fight (several
## kills, e.g. Saibamen or a hunt) puts at least GROUP_MIN of them spread around the quest's area (user request
## 2026-11-03). Each row has a unique "uid"; every kill of the key counts.
const GROUP_MIN := 10
func encounters() -> Array:
	if game().rift!=null and game().rift.active():return game().rift.encounters()
	var out: Array = []
	for q: Dictionary in active_quests():
		var s: Dictionary = step_of(q)
		if s.type!="defeat" or not zone.has_region(s.zone):
			continue
		var count: int = int(s.get("count",1))
		var n: Dictionary = npc.get(s.enemy,{})
		var c: Dictionary = characters[n.who] if not n.is_empty() else {}
		var name: String = c.get("name",s.enemy.replace("_"," ")) if not s.enemy.begins_with("patrol_") else "Hostile Trainee"
		var look: Variant = c.get("look") if not s.enemy.begins_with("patrol_") else game().schema.default_look("Human").merged({"outfit":"Wayfarer","outfitTint":3},true)
		var level: Variant = s.get("enemyLevel",q.get("level",1))
		if str(level)=="player": level = maxi(1,int(slot.level))   # event bosses fight at the player's level
		var row := {"key":s.enemy,"style":c.get("style","turtle"),"questId":q.id,"step":slot.quests[q.id].step,"name":name,"look":look,"scale":c.get("scale",1),"level":level}
		if count<=1:
			if s.enemy.begins_with("patrol_"):
				continue
			var p: Dictionary = npc_pos(n) if not n.is_empty() and visible(n) else at(s)
			var boss_row: Dictionary = row.merged({"uid":s.enemy,"x":p.x,"y":p.get("y",zone.height_at(p.x,p.z)),"z":p.z,"boss":true},true)
			if n.has("phases"):boss_row.phases = (n.phases as Array).duplicate(true)   # story boss phases (RuleCombat.boss_phase)
			out.append(boss_row)
			continue
		var total: int = maxi(GROUP_MIN,count)
		for i in total:
			var p: Dictionary = spread_point(s.zone,i,total)
			out.append(row.merged({"uid":"%s#%d" % [s.enemy,i],"index":i,"x":p.x,"z":p.z,"boss":false},true))
	return out

## Point i of n spread over an area (a sunflower spiral, so they never bunch up); on a road world, along the road.
func spread_point(zone_id: String,i: int,n: int) -> Dictionary:
	var region: RuleZone = (zone as RulePlanet).regions[zone_id].zone if zone is RulePlanet and (zone as RulePlanet).regions.has(zone_id) else zone
	if region.def.terrain.has("path"):
		var p: Dictionary = region.def.terrain.path
		return zone.place_in(zone_id,(1.6 if i%2==0 else -1.6),lerpf(float(p.from)+40.0,float(p.to)-20.0,(i+0.5)/n))
	var reach: float = float(region.size)*0.5*0.75
	if zone is RulePlanet:
		reach = minf(reach,float((zone as RulePlanet).regions[zone_id].radius)*0.85)
	if region.def.terrain.has("planetoid"):
		reach = float(region.def.terrain.planetoid.radius)*0.7
	var a: float = i*2.399963
	var d: float = reach*sqrt((i+0.5)/n)
	return zone.place_in(zone_id,cos(a)*d,sin(a)*d)
func radar() -> Dictionary:
	var here: Array = []
	var away: Dictionary = {}
	for q: Dictionary in active_quests():
		var s: Dictionary = step_of(q)
		if s.type!="collect" or not s.item.ends_with("_ball"):
			continue
		var got: Array = slot.quests[q.id].get("collected",[])
		for i: int in s.spots.size():
			if i in got:
				continue
			var p: Dictionary = s.spots[i]
			var z: String = p.get("zone",s.get("zone",""))
			if zone.has_region(z):
				var at_p: Dictionary = zone.place_in(z,p.x,p.z) if zone is RulePlanet else {"x":p.x,"z":p.z}
				here.append({"item":s.item,"x":at_p.x,"z":at_p.z})
			elif z!="":
				away[z] = away.get(z,0)+1
	var elsewhere: Array = []
	for z: String in away:
		elsewhere.append({"zone":z,"name":worlds.get(z,{}).get("name",z),"count":away[z]})
	return {"here":here,"elsewhere":elsewhere}
func pickups() -> Array:
	var out: Array = []
	for q: Dictionary in active_quests():
		var s: Dictionary = step_of(q)
		if s.type!="collect":
			continue
		for i: int in s.spots.size():
			var p: Dictionary = s.spots[i]
			if i in slot.quests[q.id].get("collected",[]) or not zone.has_region(str(p.get("zone",s.get("zone")))):
				continue
			var at_p: Dictionary = zone.place_in(str(p.get("zone",s.get("zone"))),p.x,p.z) if zone is RulePlanet else {"x":p.x,"z":p.z}
			out.append({"item":s.item,"questId":q.id,"index":i,"x":at_p.x,"y":zone.height_at(at_p.x,at_p.z)+0.6,"z":at_p.z})
	return out
func step_target(s: Dictionary) -> Variant:
	if s.type=="talk":
		var n: Dictionary = npc.get(s.npc,{})
		if n.is_empty():
			return null
		var out: Dictionary = npc_pos(n).duplicate() if zone.has_region(n.zone) and visible(n) else (zone.place_in(n.zone,n.x,n.z) if zone.has_region(n.zone) else {"x":n.x,"z":n.z})
		out.zone = n.zone
		return out
	if s.type=="defeat":
		var best: Variant = null
		var best_dist: float = INF
		for e: Dictionary in game().combat.enemies:
			if e.key==s.enemy and e.health>0 and zone.has_region(s.zone):
				var d: float = player.pos.distance_squared_to(e.pos)
				if d<best_dist:
					best = e
					best_dist = d
		if best!=null:
			var out: Dictionary = RuleRuntime.position(best.pos)
			out.zone = s.zone
			return out
		var n: Dictionary = npc.get(s.enemy,{})
		var out: Dictionary = npc_pos(n).duplicate() if not n.is_empty() and zone.has_region(n.zone) and visible(n) else at(s)
		out.zone = s.get("zone")
		return out
	if s.type=="reach" or (s.type=="train" and s.has("x")):
		var out: Dictionary = at(s)
		out.zone = s.get("zone")
		return out
	if s.type=="travel":
		return {"zone":s.zone}
	if s.type=="collect":
		var got: Array = []
		for q: Dictionary in active_quests():
			if step_of(q)==s:
				got = slot.quests[q.id].get("collected",[])
		var first: Variant = null
		for i: int in s.spots.size():
			if i in got:
				continue
			var p: Dictionary = s.spots[i]
			var z: Variant = p.get("zone",s.get("zone"))
			if first==null:
				first = {"zone":z}
			if zone.has_region(str(z)):
				var at_p: Dictionary = zone.place_in(str(z),p.x,p.z) if zone is RulePlanet else {"x":p.x,"z":p.z}
				return {"zone":z,"x":at_p.x,"z":at_p.z}
		return first
	return null
func navigation() -> Variant:
	if state.flags.has("eventGuide"):   # the Event Map's Go wins until the player reaches the event
		var ev_route: Variant = event_route()
		if ev_route!=null:
			return ev_route
	if tracked_id!="" and not is_active(tracked_id):
		tracked_id = ""
		state.flags.erase("trackedQuest")
	var order: Array = active_quests()
	order.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return (10 if a.id==tracked_id else 1 if is_main(a) else 0)>(10 if b.id==tracked_id else 1 if is_main(b) else 0))
	if not order.is_empty():
		var q: Dictionary = order[0]
		var step: Dictionary = step_of(q)
		var target: Variant = step_target(step)
		var out := {"questId":q.id,"title":q.title,"text":step.text,"kind":"objective","zone":step.get("zone",slot.zone)}
		if step.type=="level":
			out.kind = "training"
			out.text = "%s · Complete patrols or training to gain XP." % step.text
			return out
		if target==null and step.type=="train":
			if zone.has_region(step.zone):
				out.merge(zone.region_spawn(step.zone))
			else: target = {"zone":step.zone}
		if target!=null:
			out.zone = target.get("zone",slot.zone)
			if zone.has_region(str(out.zone)):
				if target.has("x"):
					out.merge(target,true)
				elif zone is RulePlanet:
					out.merge(zone.region_spawn(str(out.zone)))
				else: out.merge(zone.spawn)
			else:
				var guide: Variant = travel_guide()
				out.kind = "travel" if guide!=null else "blocked"
				var destination: String = worlds.get(str(out.zone),{}).get("name",str(out.zone))
				out.text = "Visit the travel pilot for %s · %s" % [destination,step.text] if guide!=null else "Finish local story tasks to reach %s · %s" % [destination,step.text]
				if guide!=null: out.merge({"x":guide.x,"y":guide.y,"z":guide.z})
		if out.has("x"):
			out.y = out.get("y",zone.height_at(out.x,out.z))
		return out
	for q: Dictionary in quests:
		if is_main(q) and can_accept(q):
			var n: Dictionary = npc[q.giver]
			if zone.has_region(n.zone) and visible(n):
				var out: Dictionary = npc_pos(n).duplicate()
				out.merge({"questId":q.id,"title":q.title,"text":"Talk to "+characters[n.who].name,"kind":"offer","zone":n.zone})
				return out
			break
	return null
func waypoint() -> Variant:
	var route: Variant = navigation()
	return route if route!=null and route.has("x") else null
func progress_text(q: Dictionary) -> String:
	var st: Dictionary = slot.quests[q.id]
	var s: Dictionary = step_of(q)
	match s.type:
		"train": return "%d / %s s" % [int(st.t),s.seconds]
		"collect": return ("%s %d/%d" % [s.counter,st.get("collected",[]).size(),s.spots.size()]) if s.has("counter") else "%d / %d" % [st.get("collected",[]).size(),s.spots.size()]
		"defeat": return "%d / %s" % [int(st.count),s.count] if s.get("count",1)>1 else ""
		"level": return "level %s / %s" % [slot.level,s.level]
	return ""
func tracker() -> Array:
	var out: Array = []
	for q: Dictionary in active_quests():
		var t: Variant = step_target(step_of(q))
		out.append({"id":q.id,"title":q.title,"saga":q.get("saga"),"main":is_main(q),"tracked":q.id==tracked_id,"objective":step_of(q).text,"progress":progress_text(q),"where":worlds.get(t.get("zone"),{}).get("name") if t!=null and t.get("zone")!=null else null})
	return out
func next_main() -> Variant:
	for q: Dictionary in quests:
		if is_main(q) and can_accept(q):
			var n: Dictionary = npc[q.giver]
			return {"title":q.title,"saga":q.get("saga"),"giver":characters[n.who].name,"zone":worlds[n.zone].name}
	for q: Dictionary in quests:
		if is_main(q) and not is_done(q.id) and not is_active(q.id):
			return {"title":q.title,"level":q.get("level",1),"locked":slot.level<q.get("level",1)}
	return null
func journal() -> Dictionary:
	return {"done":quests.filter(func(q: Dictionary) -> bool: return is_done(q.id)).map(func(q: Dictionary) -> String: return q.id),"unlocked":state.unlocked.duplicate(),"visited":state.visited.duplicate(),"moves":slot.moves.duplicate(),"forms":slot.forms.duplicate(),"items":state.items.duplicate()}
func priority(q: Dictionary) -> int:
	return 0 if is_main(q) else 1 if q.id.begins_with("Form_") else 3 if q.get("repeat",false) else 2
func interact(choose: bool = false) -> Variant:
	if game().rift!=null and game().rift.active():return null
	var recruiter: Variant=rift_recruiter()
	if recruiter!=null and distance(recruiter)<TALK_RANGE and player.health>0:
		say("Archivist Tem","The timelines are fracturing. Join Rift Patrol at the Time Nexus; your allies are waiting.","riftPatrol")
		game().enter_rift_hub()
		return "rift"
	if player.health<=0:
		return null
	var near: Variant = interaction()
	var door: Variant = door_here() if near is Dictionary and near.id=="door" else null
	if door!=null:
		var to: Variant = game().leave_building() if door.get("exit",false) else game().enter_building(door)
		if to is String and RuleTables.table("zones").has(to):
			emit("travel",{"zone":to})
			return "door"
		emit("notify",{"text":str(to)})
		return null
	var here: Array = npcs().filter(func(n: Dictionary) -> bool: return distance(n)<TALK_RANGE*maxf(1,n.scale*0.8) and absf(n.y-player.pos.y)<4+n.scale*2)
	here.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return distance(a)<distance(b))
	for n: Dictionary in here:
		for q: Dictionary in active_quests():
			var s: Dictionary = step_of(q)
			if s.type=="talk" and s.npc==n.id:
				if slot.quests[q.id].step<q.steps.size()-1 or (not q.get("dragonHunt",false) and n.id!=q.giver):
					say(n.name,s.get("reply",narrative.talk_replies.get(n.id,"Alright. Let's go.")),"progress",q.id)
				advance(q)
				return "talk"
	for n: Dictionary in here:
		var offers: Array = quests.filter(func(q: Dictionary) -> bool: return q.giver==n.id and can_accept(q))
		offers.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return priority(a)<priority(b))
		if not offers.is_empty():
			if choose:
				var choices: Array = offers.map(func(q: Dictionary) -> Dictionary: return {"id":q.id,"title":q.title,"text":q.offer,"level":q.get("level",1),"rewards":q.get("rewards",{}),"objective":q.steps[0].text})
				emit("dialogue",{"speaker":n.name,"text":"Choose a quest.","kind":"choice","npcId":n.id,"choices":choices})
				return "offer"
			accept(offers[0])
			return "accept"
	if not here.is_empty():
		var n: Dictionary = here[0]
		if n.get("guide",false):
			var options: Array = travel_options()
			var text: String = "The ship is ready. Where do you want to go?"
			for o: Dictionary in options:
				if o.story:
					text = "Your work on %s is done. The story continues on %s. Where to?" % [zone.name,o.name]
					break
			emit("dialogue",{"speaker":n.name,"kind":"travel","options":options,"text":text})
			return "travel"
		for q: Dictionary in quests:
			if q.giver!=n.id or is_done(q.id) or is_active(q.id) or (q.has("races") and slot.race not in q.races):
				continue
			var after_done: bool = true
			for id: String in required_after(q):
				after_done = after_done and is_done(id)
			if after_done:
				if slot.level<q.get("level",1):
					say(n.name,"Come back when you're stronger (level %s)." % q.level,"ambient")
					return "ambient"
				break
		say(n.name,"..." if n.boss else narrative.ambient.get(n.id,"Train hard!"),"ambient")
		return "ambient"
	return null
var _arrival_checked := false
func update(dt: float,intents: Dictionary = {}) -> void:
	if not _arrival_checked:   # the first frame on a freshly loaded map: finish a cross-map Instant Transfer
		_arrival_checked = true
		if slot.has("transferArrive"):
			_transfer_arrive()
	if game().rift!=null and game().rift.active():return
	if player.health<=0 or not is_finite(dt) or dt<=0:
		transfer_pending = {}
		return
	if not transfer_pending.is_empty() and game().time>=float(transfer_pending.at):
		_transfer_land(transfer_pending.row)
	if zone is RulePlanet:   # entering an area on the planet map for the first time discovers it
		var area: String = game().current_region()
		if area!="" and area not in state.visited:
			state.visited.append(area)
			if area not in state.unlocked:
				state.unlocked.append(area)
			emit("notify",{"text":"Discovered: "+str(worlds.get(area,{}).get("name",area))})
			emit("discovered",{"zone":area})
	_check_portals()
	if zone.kill_y!=null and player.pos.y<zone.kill_y:
		player.pos = Vector3(zone.spawn.x,zone.height_at(zone.spawn.x,zone.spawn.z)+0.5,zone.spawn.z)
		player.vel = Vector3.ZERO
		emit("notify",{"text":"You fell off Snake Way! King Yemma's ogres carry you back to the start." if zone.id=="snake_way" else "You fell off! Back to the start."})
	if intents.get("interact",false):
		interact(true)
	var speed: float = Vector2(player.vel.x,player.vel.z).length()
	for q: Dictionary in active_quests():
		var st: Dictionary = slot.quests[q.id]
		var s: Dictionary = step_of(q)
		if s.type=="reach" and zone.has_region(s.zone) and distance(at(s))<s.r:
			advance(q)
		elif (s.type=="travel" and here()==s.zone) or (s.type=="level" and slot.level>=s.level):
			advance(q)
		elif s.type=="train" and zone.has_region(s.zone):
			if s.has("requiredForms") and player.form not in s.requiredForms:
				continue
			if s.has("x") and distance(at(s))>s.r:
				continue
			var charging: bool = player.charging or (intents.get("charge",false) and speed<1.5)
			var valid: bool = true
			match s.get("mode",""):
				"move": valid = speed>1.5 or (player.flying and player.vel.length()>1.5)
				"charge": valid = charging
				"fly": valid = player.flying or not player.onGround
				"still": valid = speed<0.4 and not charging
			if not valid:
				continue
			var before: int = floori(st.t/10.0)
			st.t += dt
			if floori(st.t/10.0)>before and st.t<s.seconds:
				emit("notify",{"text":"%s: %d / %s s" % [s.text,int(st.t),s.seconds]})
			if st.t>=s.seconds:
				advance(q)
		elif s.type=="collect":
			if not st.has("collected"):
				st.collected = []
			for i: int in s.spots.size():
				var p: Dictionary = s.spots[i]
				if i in st.collected or not zone.has_region(str(p.get("zone",s.get("zone")))):
					continue
				var at_p: Dictionary = zone.place_in(str(p.get("zone",s.get("zone"))),p.x,p.z) if zone is RulePlanet else p
				if distance(at_p)<PICKUP_RANGE and absf(zone.height_at(at_p.x,at_p.z)-player.pos.y)<3.5:
					st.collected.append(i)
					emit("notify",{"text":"Found %s (%d / %d)" % [narrative.item_names.get(s.item,s.item),st.collected.size(),s.spots.size()]})
					if st.collected.size()>=s.spots.size():
						if s.has("summonFlag"):
							state.flags[s.summonFlag] = true
						elif s.item=="dragon_ball":
							state.flags.shenron = true
						advance(q)
						break

## Places in the sky you fly into to reach another area (King Kae's planet above Serpent Road's end).
var _portal_used := false
var _portal_told := 0.0
func _check_portals() -> void:
	if _portal_used:
		return
	for p: Dictionary in zone.def.get("portals",[]):
		var at: Dictionary = zone.place(float(p.x),float(p.z))
		if player.pos.distance_to(Vector3(at.x,float(p.y),at.z))>float(p.r):
			continue
		if str(p.zone) in state.unlocked and int(slot.level)<travel_level(str(p.zone)):
			if game().time-_portal_told>4.0:
				_portal_told = game().time
				emit("notify",{"text":"Reach Lv. %d to land on %s." % [travel_level(str(p.zone)),str(worlds.get(str(p.zone),{}).get("name",p.zone))]})
		elif str(p.zone) in state.unlocked:
			_portal_used = true
			emit("notify",{"text":"Landing on %s..." % str(worlds.get(str(p.zone),{}).get("name",p.zone))})
			emit("travel",{"zone":p.zone})
		elif game().time-_portal_told>4.0:
			_portal_told = game().time
			emit("notify",{"text":str(p.get("locked","You can't land there yet."))})

## The level you need to travel to an area (user request 2026-11-03): the area's own level (rpg ZONE_LEVELS);
## open-world towns have none. Walking or flying between areas on the same planet map is never gated.
func travel_level(zone_id: String) -> int:
	var need: int = int(RuleTables.table("rpg").get("ZONE_LEVELS",{}).get(zone_id,0))
	# Reused adult areas (especially Lv1900 Red Ribbon) must also admit their childhood story.
	# Only the current Origins destination gets this transport exception; patrol/difficulty data stay intact.
	for q: Dictionary in quests:
		if q.get("origins",false) and (is_active(q.id) or (is_main(q) and can_accept(q))) and quest_place(q)==zone_id:
			need = mini(need,int(q.level))
	return need

func rift_recruiter() -> Variant:
	if game().rift==null or not game().rift.available() or game().rift.active():return null
	var c: Dictionary=characters.archivist_tem
	var base: Variant=travel_guide()
	if base==null:
		var tp: Variant=zone.region_travel_point(here())
		base=tp if tp!=null else zone.region_spawn(here())
	var p: Dictionary=RuleRuntime.position(zone.free_position({"x":float(base.x)+5,"z":float(base.z)}))
	return p.merged({"id":"rift_recruiter","name":c.name,"look":c.look,"style":c.style,"scale":1,"rot":0,"boss":false,"main":false,"marker":"!","rift":true},true)
