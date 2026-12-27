extends Control
class_name Phase5Screens

## Standalone UI builder for Phase 5: Garage, Grimoire (3-slot Rune Mods + Spell Deck),
## and Codex (visual spell counterplay chart). Can be mounted inside MainMenu or run solo.

signal selection_changed(category: String, value: String)

var selected_car: String = "interceptor"
var selected_paint: String = "obsidian_cyan"
var equipped_runes: Array[String] = ["overclock_coil", "obsidian_plating", "slipstream_vane"]
var active_tab: String = "GARAGE"

var _body_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	root.add_child(tab_row)
	for t in ["GARAGE", "GRIMOIRE", "CODEX"]:
		var btn := Button.new()
		btn.text = t
		btn.pressed.connect(func() -> void: _switch_tab(t))
		tab_row.add_child(btn)

	_body_box = VBoxContainer.new()
	_body_box.add_theme_constant_override("separation", 8)
	root.add_child(_body_box)
	_refresh()

func _switch_tab(tab_name: String) -> void:
	active_tab = tab_name
	_refresh()

func _refresh() -> void:
	if _body_box == null:
		return
	for c in _body_box.get_children():
		c.queue_free()

	if active_tab == "GARAGE":
		_build_garage()
	elif active_tab == "GRIMOIRE":
		_build_grimoire()
	else:
		_build_codex()

func _build_garage() -> void:
	var header := Label.new()
	header.text = "GARAGE — Chassis & Chrome/Rust Paint Swaps"
	_body_box.add_child(header)

	for car in Phase5Catalog.CARS:
		var row := HBoxContainer.new()
		var btn := Button.new()
		btn.text = "%s (%s) — %s" % [car["name"], car["class"], car["mastery"]]
		btn.pressed.connect(func() -> void:
			selected_car = str(car["id"])
			selection_changed.emit("car", selected_car)
		)
		row.add_child(btn)
		_body_box.add_child(row)

	var p_header := Label.new()
	p_header.text = "Paint Finish (Roughness / Metallic):"
	_body_box.add_child(p_header)
	var p_row := HBoxContainer.new()
	for p in Phase5Catalog.PAINT_SWAPS:
		var pbtn := Button.new()
		pbtn.text = "%s (R:%.2f)" % [p["name"], float(p["roughness"])]
		pbtn.pressed.connect(func() -> void:
			selected_paint = str(p["id"])
			selection_changed.emit("paint", selected_paint)
		)
		p_row.add_child(pbtn)
	_body_box.add_child(p_row)

func _build_grimoire() -> void:
	var header := Label.new()
	header.text = "GRIMOIRE — 3-Slot Passive Rune Mods & Spell Deck"
	_body_box.add_child(header)

	for rune in Phase5Catalog.RUNE_MODS:
		var r_lbl := Label.new()
		var eq := " [EQUIPPED]" if equipped_runes.has(str(rune["id"])) else ""
		r_lbl.text = "[%s] %s — %s%s" % [rune["slot"], rune["name"], rune["effect"], eq]
		_body_box.add_child(r_lbl)

	var s_header := Label.new()
	s_header.text = "Spell Deck:"
	_body_box.add_child(s_header)
	for sp in Phase5Catalog.SPELL_DECK:
		var s_lbl := Label.new()
		s_lbl.text = "• %s (%s): %s" % [sp["name"], sp["type"], sp["summary"]]
		_body_box.add_child(s_lbl)

func _build_codex() -> void:
	var header := Label.new()
	header.text = "CODEX — Spell Counterplay Chart"
	_body_box.add_child(header)
	for row in Phase5Catalog.get_counterplay_rows():
		var c_lbl := Label.new()
		c_lbl.text = "%s  >>>  BEATS  >>>  %s   (%s)" % [row["attacker"], row["beats"], row["note"]]
		_body_box.add_child(c_lbl)
