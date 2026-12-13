class_name RuleCutsceneRules
extends RefCounted
const SCENE_RANGE := 24.0
var seen: Dictionary
var story_bosses: Dictionary = {}
var npcs: Dictionary = {}
func _init(slot: Dictionary) -> void:
	if not slot.has("story"):
		slot.story = {}
	if not slot.story.has("flags"):
		slot.story.flags = {}
	if not slot.story.flags.get("scenes") is Dictionary:
		slot.story.flags.scenes = {}
	seen = slot.story.flags.scenes
	for n: Dictionary in RuleTables.table("npcs"):
		npcs[n.id] = n
	for q: Dictionary in RuleTables.table("quests"):
		for s: Dictionary in q.steps:
			if s.type=="defeat" and s.get("count",1)==1 and not s.enemy.begins_with("patrol_"):
				story_bosses[s.enemy] = true
func speaker_name(id: String,boss_name: Variant) -> String:
	if id=="you":
		return "You"
	if id=="":
		return ""   # the narrator
	var n: Dictionary = npcs.get(id,{})
	var chars: Dictionary = RuleTables.table("characters")
	return chars[n.who].name if not n.is_empty() else str(boss_name) if boss_name!=null else str(chars[id].name) if chars.has(id) else id
func scene_lines(enemy: String,kind: String,boss_name: Variant = null) -> Array:
	var lines: Array = RuleTables.table("cutscenes").get(enemy,{}).get(kind,[])
	if lines.is_empty():
		var name: String = str(boss_name) if boss_name!=null else speaker_name(enemy,null)
		lines = [["boss","So, you're the one they sent? I am %s. Prepare yourself." % name],["you","Let's go."]] if kind=="before" else [["boss","How... how could I lose to you..."]]
	return _lines(lines,enemy,boss_name)
func _lines(lines: Array,enemy: String,boss_name: Variant) -> Array:
	var out: Array = []
	for line: Array in lines:
		var speaker: String = enemy if line[0]=="boss" else line[0]
		var row: Dictionary = {"speaker":speaker,"name":speaker_name(speaker,boss_name),"text":RuleRuntime.rename_text(line[1])}
		if line.size()>2 and line[2] is Dictionary:
			row.merge(line[2])   # staging per line: face, gesture, shot
		out.append(row)
	return out
func before_for(encounters: Array,pos: Vector3) -> Variant:
	for e: Dictionary in encounters:
		var key: String = "before:"+e.key
		if not e.get("boss",false) or not story_bosses.has(e.key) or seen.get(key,false) or Vector2(e.x-pos.x,e.z-pos.z).length()>SCENE_RANGE:
			continue
		seen[key] = true
		return {"kind":"before","stage":"fight","enemy":e.key,"lines":scene_lines(e.key,"before",e.get("name"))}
	return null
func after_for(enemy: String,boss_name: Variant = null) -> Variant:
	var key: String = "after:"+enemy
	if not story_bosses.has(enemy) or seen.get(key,false):
		return null
	seen[key] = true
	return {"kind":"after","stage":"after","enemy":enemy,"lines":scene_lines(enemy,"after",boss_name)}

# ---- Story scenes (Godot only: story_scenes.json from tools/story_scenes.mjs), each played once.
# Ids: "start:<quest>" / "done:<quest>" (main story, Winter Festival), "rift_intro", "rift_arc_start:<arc>",
# "rift_start:<mission>", "rift_boss:<mission>", "rift_end:<mission>", "rift_arc_end:<arc>", "rift_ending".
static func story_table() -> Dictionary:
	var t: Variant = RuleTables.table("story_scenes")
	return t if t is Dictionary else {}
## The scenes among `ids` that exist and were not seen yet (marked seen now), in order. `enemy` stands for "boss".
func story_chain(ids: Array,enemy: String = "",boss_name: Variant = null) -> Array:
	var table := story_table()
	var out: Array = []
	for id: String in ids:
		var key: String = "story:"+id
		if seen.get(key,false) or not table.has(id):
			continue
		seen[key] = true
		var row: Dictionary = table[id]
		var lines := _lines(row.get("lines",[]),enemy,boss_name)
		var speaker := enemy
		if speaker=="":
			for l: Dictionary in lines:
				if l.speaker!="you" and l.speaker!="":
					speaker = l.speaker; break
		var sc: Dictionary = {"kind":"story","id":id,"stage":str(row.get("stage","talk")),"enemy":speaker,"lines":lines}
		if row.has("steps"): sc.steps = row.steps
		out.append(sc)
	return out
static func _rift() -> Dictionary:
	var t: Variant = RuleTables.table("rift_missions")
	return t if t is Dictionary else {"missions":[]}
## Scene ids before a Rift mission: the intro (first mission), its arc's opening (first of the arc), the mission's own.
static func rift_start_ids(mission: String) -> Array:
	var ms: Array = _rift().missions
	var out: Array = []
	for i: int in ms.size():
		if ms[i].id!=mission: continue
		if i==0: out.append("rift_intro")
		if i==0 or ms[i-1].arc!=ms[i].arc: out.append("rift_arc_start:%d" % int(ms[i].arc))
		out.append("rift_start:"+mission)
	return out
## Scene ids after a cleared mission: its own, its arc's close (last of the arc), the ending (last mission).
static func rift_end_ids(mission: String) -> Array:
	var ms: Array = _rift().missions
	var out: Array = []
	for i: int in ms.size():
		if ms[i].id!=mission: continue
		out.append("rift_end:"+mission)
		if i==ms.size()-1 or ms[i+1].arc!=ms[i].arc: out.append("rift_arc_end:%d" % int(ms[i].arc))
		if i==ms.size()-1: out.append("rift_ending")
	return out

# ---- Staging (played by ui/scene_stage.gd). A scene may carry its own "steps"; otherwise its stage picks a template:
# "fight" (a boss "before" scene): wide shot, you walk up, low angle on the villain, the lines, then both power up,
# rush in and clash, trade beams, and the real fight starts. "after": the loser reels, then the lines. "talk": a wide
# establishing shot, then the lines. Ops: shot, line, face, move, dash, expr, gesture, aura, clash, beam, shake, wait, fight.
static func steps_for(sc: Dictionary) -> Array:
	if sc.get("steps") is Array:
		return sc.steps
	var boss := str(sc.get("enemy",""))
	var out: Array = []
	var stage := str(sc.get("stage","plain"))   # plain: just the lines, each framed over the listener's shoulder
	if stage=="fight":
		out.append_array([{"op":"shot","kind":"wide","on":"you","from":boss},{"op":"face","who":boss,"to":"you"},
			{"op":"move","who":"you","to":boss,"stop":5.5,"secs":1.3},{"op":"face","who":"you","to":boss},
			{"op":"shot","kind":"low","on":boss,"from":"you"},{"op":"expr","who":boss,"face":"fierce"},{"op":"wait","secs":0.9}])
	elif stage=="after":
		out.append_array([{"op":"shot","kind":"two","on":boss,"from":"you"},{"op":"expr","who":boss,"face":"hurt"},
			{"op":"gesture","who":boss,"clip":"flinch"},{"op":"wait","secs":0.8}])
	elif stage=="talk":
		var first := boss if boss!="" else "you"
		out.append_array([{"op":"shot","kind":"wide","on":first,"from":"you"},{"op":"face","who":first,"to":"you"},
			{"op":"move","who":"you","to":first,"stop":3.2,"secs":1.0},{"op":"face","who":"you","to":first},{"op":"wait","secs":0.4}])
	for l: Dictionary in sc.get("lines",[]):
		out.append({"op":"line","who":l.speaker,"name":l.name,"text":l.text,"face":l.get("face",""),"gesture":l.get("gesture",""),"shot":l.get("shot","")})
	if stage=="fight":
		out.append_array([{"op":"expr","who":"you","face":"determined"},{"op":"expr","who":boss,"face":"determined"},
			{"op":"shot","kind":"two","on":"you","from":boss},{"op":"aura","who":"you","on":true},{"op":"aura","who":boss,"on":true},
			{"op":"shake","amount":0.25},{"op":"wait","secs":1.1},
			{"op":"dash","who":"you","to":boss,"secs":0.3,"async":true},{"op":"dash","who":boss,"to":"you","secs":0.3},
			{"op":"clash","a":"you","b":boss},{"op":"wait","secs":0.6},
			{"op":"move","who":"you","away":boss,"dist":4.0,"secs":0.3,"async":true},{"op":"move","who":boss,"away":"you","dist":4.0,"secs":0.3},
			{"op":"shot","kind":"two","on":boss,"from":"you"},
			{"op":"beam","who":"you","to":boss,"secs":1.3,"async":true},{"op":"beam","who":boss,"to":"you","secs":1.3},
			{"op":"clash","a":"you","b":boss,"big":true,"strike":false},{"op":"aura","who":"you","on":false},{"op":"aura","who":boss,"on":false},
			{"op":"wait","secs":0.35},{"op":"fight","with":boss}])
	return out
