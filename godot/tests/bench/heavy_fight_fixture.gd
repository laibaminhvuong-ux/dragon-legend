extends RefCounted
## Shared deterministic workload for timings and the pre-optimization replay oracle.
const DT := 1.0 / 60.0
const SEED := 731991
# Dedicated maps keep the oracle independent of other tests' mutable world caches.
static var worlds: Dictionary = {}

class Recorder extends RefCounted:
	var log: Array = []
	func emit_named(event: String, value: Dictionary = {}) -> void:
		log.append({"event": event, "value": value.duplicate(true)})

static func make_game(active_count := 10, area := "earth_plains", level := 80) -> RuleGame:
	seed(SEED)
	RuleSeason.force = false
	var schema := RuleSchema.new()
	var slot := schema.new_slot(schema.default_look("Human"), 1000)
	slot.zone = area
	slot.level = level
	var previous_worlds: Dictionary = RuleGame._zones
	RuleGame._zones = worlds
	var world := RuleGame.get_zone(area)
	world.props() # initialize collision before spawning, including on the first trial
	world.ensure_landmark_collision()
	var g := RuleGame.new(0, slot, Recorder.new())
	RuleGame._zones = previous_worlds
	var p: Dictionary = g.player
	p.yaw = 0.0
	for i in mini(active_count, g.combat.enemies.size()):
		var e: Dictionary = g.combat.enemies[i]
		var angle := float(i) * TAU / active_count
		var at: Vector3 = p.pos + Vector3(sin(angle), 0, cos(angle)) * (3.0 + (i % 3) * 1.6)
		e.pos = Vector3(at.x, g.zone.height_at(at.x, at.z), at.z)
		e.home = e.pos
		e.provoked = true
		e.aggro = true
	g.combat.sync_at = 1e20 # no story source: keep the fixture's authored opponents
	g.events.log.clear()
	return g

static func intents(frame: int) -> Dictionary:
	return {"melee": frame % 24 == 0, "ki_blast": frame % 37 == 0,
		"beam": frame % 240 >= 150 and frame % 240 < 210,
		"block": frame % 180 >= 90 and frame % 180 < 115,
		"lock_on": frame == 0, "cam_yaw": 0.0,
		"move_x": sin(frame * 0.017) * 0.3, "move_z": cos(frame * 0.013) * 0.3}

static func sustain(g: RuleGame, count := 10) -> void:
	g.player.health = g.player.maxHealth
	g.player.ki = g.player.maxKi
	for i in mini(count, g.combat.enemies.size()):
		var e: Dictionary = g.combat.enemies[i]
		e.health = e.maxHealth

static func state(g: RuleGame) -> Dictionary:
	var c: RuleCombat = g.combat
	return {"slot": g.slot, "entities": g.entities, "events": g.events.log,
		"time": g.time, "combat": {"clock": c.clock, "serial": c.serial, "sync_at": c.sync_at,
		"skill": c.skill, "impact_context": c.impact_context, "avatar_context": c.avatar_context,
		"avatar": c.avatar, "projectiles": c.projectiles, "combo": c.combo,
		"last_swing": c.last_swing, "melee_cd": c.melee_cd, "blast_cd": c.blast_cd,
		"beam_cd": c.beam_cd, "beam_held": c.beam_held, "beam_time": c.beam_time,
		"respawn_at": c.respawn_at, "last_damage": c.last_damage, "lock_fought": c.lock_fought,
		"lock_region": c.lock_region, "action_sequence": c.action_sequence, "event_sequence": c.event_sequence}}

static func digest(g: RuleGame) -> String:
	# Runtime object IDs are allocation identities, not fight results. Preserve all
	# other event-ID fields, including time and sequence; preserve every numeric bit.
	var snapshot: Dictionary = state(g).duplicate(true)
	_normalize_ids(snapshot)
	return var_to_bytes(snapshot).hex_encode().sha256_text()

static func _normalize_ids(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value:
			if key == "event_id" and value[key] is String:
				var parts: PackedStringArray = value[key].split(":")
				if parts.size() == 5:
					parts[2] = "combat"
					value[key] = ":".join(parts)
			else: _normalize_ids(value[key])
	elif value is Array:
		for item: Variant in value: _normalize_ids(item)
