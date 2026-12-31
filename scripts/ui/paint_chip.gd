class_name PaintChip
extends Control
## The weapon in hand, bottom right, as a hardware store's paint chip (Joe,
## Dec 2026, the quiet mock): a swatch of your paint colour that empties
## from the top as the hopper does, the balls left beside it. For a few
## seconds after you change weapons (or colour) the weapon's name is on it
## too, then it's just the chip.
##
## Shapes in a ShapeBatch (one draw call), then its strings.

const H := 46.0
const STUB_W := 116.0
## How long the name stays on after a change (s).
const NAME_HOLD := 3.0
const CARD := Color("#fcfbf7")

var _colour := Color(0.0, 0.8, 0.72)
var _ammo := 0
var _hopper := 40
var _carried := false
var _name := ""
var _name_hold := 0.0
var _batch: ShapeBatch


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	custom_minimum_size = Vector2(STUB_W, H)
	_batch = ShapeBatch.new(self)


func set_weapon(weapon_name: String, ammo: int, hopper: int, carried: bool, colour: Color) -> void:
	if weapon_name != _name or not colour.is_equal_approx(_colour):
		_name_hold = NAME_HOLD
		_name = weapon_name
		_colour = colour
		custom_minimum_size = Vector2(STUB_W + _name_width() + 14.0, H)
	_ammo = ammo
	_hopper = maxi(1, hopper)
	_carried = carried
	queue_redraw()


func _name_width() -> float:
	return HudStyle.heading_font().get_string_size(_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x


func _process(delta: float) -> void:
	if _name_hold > 0.0:
		_name_hold -= delta
		if _name_hold <= 0.0:
			custom_minimum_size = Vector2(STUB_W, H)
			queue_redraw()


func _draw() -> void:
	var w := custom_minimum_size.x
	var x0 := size.x - w
	_batch.begin()
	_batch.draw_rect(Rect2(x0 + 3, 4, w, H), Color(0, 0, 0, 0.28))
	_batch.draw_rect(Rect2(x0, 0, w, H), CARD)
	# The swatch: pale where the paint's gone, full colour below.
	var sw := Rect2(x0 + 6, 6, 28, H - 12)
	_batch.draw_rect(sw, _colour.lerp(Color.WHITE, 0.72))
	var level := clampf(float(_ammo) / float(_hopper), 0.0, 1.0) if not _carried else 1.0
	_batch.draw_rect(Rect2(sw.position.x, sw.end.y - sw.size.y * level, sw.size.x, sw.size.y * level), _colour)
	_batch.draw_rect(sw, Color(0, 0, 0, 0.18), false, 1.0)
	_batch.flush()
	var head := HudStyle.heading_font()
	var bold := HudStyle.body_font()
	var low := _ammo <= maxi(1, _hopper / 8)
	var n := str(_ammo)
	draw_string(head, Vector2(x0 + 44, 36), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("#b5482e") if low else HudStyle.INK)
	var nw := head.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(bold, Vector2(x0 + 48 + nw, 34), "left" if _carried else "/ %d" % _hopper, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HudStyle.INK_DIM)
	if _name_hold > 0.0:
		draw_string(head, Vector2(x0 + STUB_W, 33), _name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, HudStyle.INK)
