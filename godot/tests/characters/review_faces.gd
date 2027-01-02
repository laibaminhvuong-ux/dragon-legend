# -s res://tests/characters/review_faces.gd -- --out=C:/Users/Public/forms/new/faces3_ --phase=after
# Optional --only=compare|forms|collars|builds and --sex=female|male
extends "res://tests/characters/people_sheet.gd"

const COLLARS := {
	"Human": [""],
	"HalfSaiyan": ["", "SSJGod", "SSJGrade2", "SSJGrade3", "SSJ4", "LegendarySSJ", "UITrue", "UltraEgo", "Wrathful", "SSJBlueEvolved"],
	"Saiyan": ["", "SSJGod", "SSJGrade2", "SSJGrade3", "SSJ4", "LegendarySSJ", "UITrue", "UltraEgo", "Wrathful", "SSJBlueEvolved"],
	"Namekian": ["", "NamekFusion", "Giant", "Orange"],
	"FrostDemon": ["", "SecondForm", "ThirdForm", "FinalForm", "FullPower", "Golden", "Black"],
	"Slim": ["", "SuperMajin", "KidForm", "PureMajin"],
	"Fat": ["", "SuperMajin", "KidForm", "PureMajin"],
}

func _pages() -> void:
	title.add_theme_font_size_override("font_size", 16)
	for sex: String in ["male","female"]:
		if args.has("sex") and args.sex != sex: continue
		var only: String = args.get("only","")
		if only in ["", "compare"]:
			env.adjustment_enabled = true
			env.adjustment_saturation = 0.0
			await _compare(sex, POSES, "compare")
			env.adjustment_enabled = false
		if only in ["", "forms"]: await _forms("HalfSaiyan", sex)
		if only in ["", "builds"]: await _builds(sex)
		if only in ["", "collars"]:
			await _necklines(sex, PEOPLE + ["Namekian"], true)
			for group: String in ["Namekian", "Saiyan", "HalfSaiyan", "FrostDemon", "Majin"]:
				await _necklines(sex, ["Slim","Fat"] if group == "Majin" else [group], false)

func _necklines(sex: String, groups: Array, base: bool) -> void:
	var entries := []
	for group: String in groups:
		for id: String in COLLARS[group]:
			if not base or id == "": entries.append([group, id])
	var prefix := "base" if base else ("Majin" if groups.size() == 2 else str(groups[0]))
	for start in range(0,entries.size(),5):
		var page := entries.slice(start,start+5)
		var img := Image.create(CELL*page.size(),CELL*OutfitMesh.IDS.size(),false,Image.FORMAT_RGBA8)
		for row in OutfitMesh.IDS.size():
			var outfit: String = OutfitMesh.IDS.keys()[row]
			for col in page.size():
				var group: String = page[col][0]
				var id: String = page[col][1]
				var f := _fighter(group,sex,outfit)
				if id != "": f.set_form(id)
				var label := group if id == "" else str(Fighter.Tables().forms[id].name)
				if group in ["Fat","Slim"] and id != "": label = group + " " + label
				await _cell(f,img,Vector2i(col,row),outfit + "  /  " + label,"Collar")
				f.free()
		_save(img, "%s_collar_%s%d" % [sex,prefix,1+start/5])

func _fighter(race: String, sex: String, outfit := "", reroll := false) -> Fighter:
	if race not in ["Slim","Fat"]: return super._fighter(race,sex,outfit,reroll)
	var l := RuleSchema.new().default_look("Majin")
	l.merge({"majinBody":race,"faceSeed":"face:1234","female":sex=="female","face":"Calm","outfit":outfit},true)
	seed(42)
	var f := Fighter.create(l)
	stage.add_child(f)
	f.set_aura_shown(false)
	return f

func _builds(sex: String) -> void:
	var img := Image.create(CELL*BodySculpt.BUILDS.size(),CELL*OutfitMesh.IDS.size(),false,Image.FORMAT_RGBA8)
	for row in OutfitMesh.IDS.size():
		var outfit: String = OutfitMesh.IDS.keys()[row]
		for col in BodySculpt.BUILDS.size():
			var build: String = BodySculpt.BUILDS.keys()[col]
			var l := RuleSchema.new().default_look("Saiyan")
			l.merge({"build":build,"faceSeed":"face:1234","female":sex=="female","face":"Calm","outfit":outfit},true)
			seed(42)
			var f := Fighter.create(l)
			stage.add_child(f)
			f.set_aura_shown(false)
			await _cell(f,img,Vector2i(col,row),outfit + "  /  " + build,"Collar")
			f.free()
	_save(img, sex + "_collar_builds")
