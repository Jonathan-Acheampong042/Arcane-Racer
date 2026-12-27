class_name ArcaneTheme
extends RefCounted
## Central Arcane Racer visual identity — obsidian glass, chamfered rune edges,
## kinetic skews, mana-cyan & canyon-gold accents.

const BG_OBSIDIAN := Color("070A12")
const PANEL_GLASS := Color(0.045, 0.068, 0.125, 0.84)
const PANEL_SOLID := Color("0E1525")
const PANEL_HOVER := Color(0.08, 0.14, 0.24, 0.92)
const PANEL_ACTIVE := Color(0.04, 0.23, 0.32, 0.95)
const BORDER_DIM := Color(0.18, 0.27, 0.42, 0.72)
const BORDER_GLOW := Color("00E5FF")

const CYAN_MANA := Color("00E5FF")
const GOLD_RUNE := Color("FFB300")
const VIOLET_AETHER := Color("B36BFF")
const RUST_EMBER := Color("FF6B2B")
const OK_GREEN := Color("22E58B")
const WARN_AMBER := Color("FF9F1C")
const TEXT_BRIGHT := Color("EEF4FF")
const TEXT_MUTED := Color("94A8C9")


static func make_chamfer(
	bg: Color,
	border: Color,
	chamfer: int = 8,
	border_w: int = 1,
	pad_x: int = 14,
	pad_y: int = 10,
	skew_x: float = 0.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(chamfer)
	sb.corner_detail = 1 # 1 = straight beveled chamfer instead of rounded corner!
	sb.skew = Vector2(skew_x, 0.0)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return sb


static func make_card_style(accent: Color = BORDER_DIM, alpha: float = 0.86, skew_x: float = 0.0) -> StyleBoxFlat:
	var sb := make_chamfer(Color(0.045, 0.068, 0.125, alpha), accent, 10, 1, 16, 14, skew_x)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_tab_style(active: bool) -> StyleBoxFlat:
	if active:
		var sb := make_chamfer(PANEL_ACTIVE, CYAN_MANA, 8, 2, 20, 9, -0.16)
		sb.shadow_color = Color(0.0, 0.9, 1.0, 0.28)
		sb.shadow_size = 8
		return sb
	return make_chamfer(Color(0.05, 0.08, 0.14, 0.65), BORDER_DIM, 8, 1, 20, 9, -0.16)


static func create_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14

	# Buttons
	t.set_stylebox("normal", "Button", make_chamfer(Color(0.08, 0.12, 0.20, 0.88), BORDER_DIM, 7, 1, 14, 8))
	t.set_stylebox("hover", "Button", make_chamfer(PANEL_HOVER, CYAN_MANA, 7, 1, 14, 8))
	t.set_stylebox("focus", "Button", make_chamfer(PANEL_HOVER, GOLD_RUNE, 7, 2, 14, 8))
	t.set_stylebox("pressed", "Button", make_chamfer(PANEL_ACTIVE, CYAN_MANA, 7, 2, 14, 8))
	t.set_stylebox("disabled", "Button", make_chamfer(Color(0.05, 0.07, 0.11, 0.55), Color(0.14, 0.18, 0.26, 0.5), 7, 1, 14, 8))
	t.set_color("font_color", "Button", TEXT_BRIGHT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", GOLD_RUNE)
	t.set_color("font_pressed_color", "Button", CYAN_MANA)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.52, 0.64, 0.7))

	# Panels
	t.set_stylebox("panel", "PanelContainer", make_card_style(BORDER_DIM, 0.82))

	# Labels
	t.set_color("font_color", "Label", TEXT_BRIGHT)

	# TabContainer / TabBar
	t.set_stylebox("panel", "TabContainer", make_chamfer(Color(0.03, 0.048, 0.09, 0.72), BORDER_DIM, 8, 1, 14, 12))
	t.set_stylebox("tab_selected", "TabContainer", make_chamfer(PANEL_ACTIVE, CYAN_MANA, 6, 1, 12, 6))
	t.set_stylebox("tab_hovered", "TabContainer", make_chamfer(PANEL_HOVER, CYAN_MANA, 6, 1, 12, 6))
	t.set_stylebox("tab_unselected", "TabContainer", make_chamfer(Color(0.05, 0.08, 0.14, 0.65), BORDER_DIM, 6, 1, 12, 6))
	t.set_color("font_selected_color", "TabContainer", CYAN_MANA)
	t.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)
	t.set_color("font_hovered_color", "TabContainer", TEXT_BRIGHT)

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_chamfer(Color(0.04, 0.06, 0.11, 0.9), BORDER_DIM, 4, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_chamfer(CYAN_MANA, Color(0.4, 0.96, 1.0, 0.8), 4, 0, 0, 0))

	# HSlider
	t.set_stylebox("slider", "HSlider", make_chamfer(Color(0.07, 0.10, 0.17, 0.95), BORDER_DIM, 3, 1, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", make_chamfer(CYAN_MANA, CYAN_MANA, 3, 0, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_chamfer(GOLD_RUNE, GOLD_RUNE, 3, 0, 0, 4))

	# LineEdit
	t.set_stylebox("normal", "LineEdit", make_chamfer(Color(0.04, 0.06, 0.11, 0.92), BORDER_DIM, 6, 1, 10, 7))
	t.set_stylebox("focus", "LineEdit", make_chamfer(Color(0.05, 0.09, 0.16, 0.96), CYAN_MANA, 6, 2, 10, 7))
	t.set_color("font_color", "LineEdit", TEXT_BRIGHT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)

	# OptionButton / CheckButton
	t.set_color("font_color", "CheckButton", TEXT_BRIGHT)
	t.set_color("font_hover_color", "CheckButton", CYAN_MANA)
	t.set_color("font_pressed_color", "CheckButton", CYAN_MANA)

	return t
