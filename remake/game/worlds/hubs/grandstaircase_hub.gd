extends Node3D

## M4 Hub: `Grandstaircase_hub`
## Connects Entry Hall, Grounds, Great Hall, Skurge/Spongify lessons & challenges,
## Slytherin Infiltration, plus Vendor Desk, Cauldron Mixing Station, and Card-Locked Bean Bonus Room!

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var _economy_label: Label = null


func _ready() -> void:
	RoomKit.build_walled_hall(self, 32.0, 32.0, 8.0, Color(0.24, 0.22, 0.26), Color(0.30, 0.26, 0.34))
	# Grand central staircase tiers + Vendor desk + Cauldron primitive.
	var wood_mat := MaterialFactory.make_solid(Color(0.38, 0.25, 0.16), 0.72)
	RoomKit.add_box(self, "StairTier1", Vector3(0, 0.5, -5.0), Vector3(7.0, 1.0, 3.0), wood_mat)
	RoomKit.add_box(self, "StairTier2", Vector3(0, 1.4, -8.0), Vector3(7.0, 1.8, 3.0), wood_mat)
	RoomKit.add_box(self, "VendorDesk", Vector3(-6.5, 0.7, 6.0), Vector3(3.2, 1.4, 1.4), MaterialFactory.make_solid(Color(0.54, 0.36, 0.20), 0.65))
	RoomKit.add_box(self, "CauldronStation", Vector3(6.5, 0.6, 6.0), Vector3(1.5, 1.2, 1.5), MaterialFactory.make_solid(Color(0.15, 0.16, 0.18), 0.4, 0.7, Color(0.20, 0.85, 0.55), 0.55))

	player.activate_camera()
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("Grandstaircase_hub", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	_build_hub_economy_bar()
	SessionManager.set_flag_once("grandstaircase_visited")
	_refresh_economy_label()


func _build_hub_economy_bar() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.02
	panel.anchor_right = 0.68
	panel.anchor_top = 0.86
	panel.anchor_bottom = 0.96
	hud.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	_economy_label = Label.new()
	hbox.add_child(_economy_label)

	var brew_btn := Button.new()
	brew_btn.text = SessionManager.ui("potions.brew")
	brew_btn.pressed.connect(func(): brew_potion())
	hbox.add_child(brew_btn)

	var drink_btn := Button.new()
	drink_btn.text = SessionManager.ui("potions.drink")
	drink_btn.pressed.connect(func(): drink_potion())
	hbox.add_child(drink_btn)

	var bonus_btn := Button.new()
	bonus_btn.text = SessionManager.ui("bonus.enter")
	bonus_btn.pressed.connect(func(): enter_card_locked_bean_room())
	hbox.add_child(bonus_btn)


func _refresh_economy_label() -> void:
	if SessionManager.bridge == null or _economy_label == null:
		return
	var inv := _parse_dict(SessionManager.bridge.get_inventory_summary_json())
	_economy_label.text = SessionManager.ui("inventory.status") % [
		int(inv.get("potions", 0)),
		int(inv.get("mucus", 0)),
		int(inv.get("bark", 0)),
		int(inv.get("bronze_cards", 0)),
		int(inv.get("silver_cards", 0)),
		int(inv.get("gold_cards", 0)),
	]
	hud.refresh_status()


func buy_from_vendor(offer_id: String) -> Dictionary:
	if SessionManager.bridge == null:
		return {"ok": false}
	var res := _parse_dict(SessionManager.bridge.purchase_vendor_offer_json(offer_id))
	_refresh_economy_label()
	return res


func brew_potion() -> Dictionary:
	if SessionManager.bridge == null:
		return {"ok": false}
	var res := _parse_dict(SessionManager.bridge.brew_wiggenweld_json())
	_refresh_economy_label()
	return res


func drink_potion() -> Dictionary:
	if SessionManager.bridge == null:
		return {"ok": false}
	var res := _parse_dict(SessionManager.bridge.drink_wiggenweld_json())
	_refresh_economy_label()
	return res


func enter_card_locked_bean_room() -> bool:
	if SessionManager.bridge == null:
		return false
	if not SessionManager.bridge.meets_card_lock(2, 0, 0):
		hud.show_cast_feedback(SessionManager.ui("bonus.locked"))
		return false
	return SessionManager.transition_to_visit("BeanBonusRoom")


func get_portal(portal_name: String) -> PortalTrigger:
	return get_node_or_null("Portals/" + portal_name) as PortalTrigger


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
