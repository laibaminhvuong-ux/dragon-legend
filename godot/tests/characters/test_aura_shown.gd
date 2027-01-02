extends TestCase
# Fighter.set_aura_shown (the key that hides the aura of the form): looks only, holds after a form change.

func test_hidden_aura_stays_hidden_in_every_later_form() -> void:
	var f := Fighter.create({"race": "Saiyan"})
	f.set_form("SSJ2")
	ok(f.form_aura.visible, "shown by default")
	var rim: Variant = f.material.get_shader_parameter("rim_color")
	f.set_aura_shown(false)
	ok(not f.form_aura.visible, "hidden with everything in it")
	ok(f.material.get_shader_parameter("rim_color") != rim, "no aura light on the body either")
	f.set_form("SSJ3")
	f.update(0.1, {"charging": true, "kaioken": true})
	ok(not f.form_aura.visible, "still hidden after a form change")
	ok(f.material.get_shader_parameter("rim_color") == null, "and no rim light")
	ok(not f.kaioken_aura.visible, "Kaiyoken's aura too")
	ok(f.charge_aura.visible, "charging still shows its own aura")
	f.set_aura_shown(true)
	f.update(0.1, {"kaioken": true})
	ok(f.form_aura.visible and f.kaioken_aura.visible and f.material.get_shader_parameter("rim_color") != null, "shown again")
	f.set_form("")
	eq(f.material.get_shader_parameter("rim_color"), null, "base form: rim back to default")
	f.dispose()
