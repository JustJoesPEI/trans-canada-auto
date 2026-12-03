class_name BeatCard
extends Control
## A job or mission beat, said so you can't miss it: an order ticket that
## drops in top centre for a few seconds and goes again, without stopping
## the game. A coloured header with who it's for and the stop you're on,
## the headline in big letters (what's happening, or what to do now), a
## line under it (the address, the pay), what to do in print, and a note
## in pen (the customer, the kitchen). A beat that closes a step gets a
## rubber stamp coming down on it (ORDER UP, DELIVERED, CANCELLED), the
## same stamp as the road test sheet. While you hold still at a stop it
## shows a bar filling (they're bagging it) until it's done.
##
## Jobs says every beat of every job with it (start, holding, wrong way,
## stop reached, done, cancelled); a mission or event can say its own:
##
##   BeatCard.find(tree).show_beat({style, company, step, steps, head,
##       sub, body, quote, stamp, bad, warn, stars, secs})
##   card.progress(key, f, beat)   a holding card with a bar at f (0..1),
##                                 kept up while it's called
##   card.end_progress(key)
##
## The look per company or mission is a style in STYLES (header colour,
## the sound with each beat). The next kind of job gets its own entry and
## the card does the rest. Drawn in _draw, no textures.

const W := 470.0 ## at 1080 px tall
const TOP := 150.0 ## px from the top, under the HUD's titles
const SECS := 4.2 ## how long a beat holds, a little more for a long one
const MIN_SECS := 1.6 ## how long one holds when another is waiting
const IN := 0.22
const OUT := 0.28
const QUEUE := 4

const PAPER := ScoreSheet.PAPER
const PRINT := ScoreSheet.PRINT
const INK := Notepad.INK
const GREEN := ScoreSheet.GREEN
const RED := ScoreSheet.RED
const WARN_HEAD := HudStyle.CLAY
const STAR := HudStyle.GOLD

## A style: head (the header band's colour), sound (a MissionSounds
## function: "bell", "" for none) and done_stamp (the last beat's stamp,
## for a job that doesn't say its own). Header colours from the palette
## (HudStyle): a plain job in ink, a company in its own (SpudDash barn red,
## as its app; Delayed & Lost harbour blue); a warning is red clay.
const STYLES := {
	"job": {"head": HudStyle.INK, "sound": "beat_tick"},
	"spuddash": {"head": HudStyle.BARN, "sound": "bell", "done_stamp": "Delivered"},
	"Delayed & Lost": {"head": HudStyle.HARBOUR, "sound": "beat_tick", "done_stamp": "Signed for"},
	# The street challenges (Activities): plate green, the town's own.
	"challenge": {"head": HudStyle.PLATE, "sound": "beat_tick"},
	# Vern's chase jobs (ChaseJobs): clay, the wanted level's colour.
	"chase": {"head": HudStyle.CLAY, "sound": "beat_tick", "done_stamp": "Paid"},
	# The story (Story): gold, the mission icon's colour.
	"story": {"head": HudStyle.INK, "sound": "bell"},
}

var _cur := {} ## the beat up now ({} for none)
var _t := 0.0 ## s it's been up
var _queue: Array[Dictionary] = []
var _prog := {} ## the holding card wanted: {key, f, beat}
var _print: Font
var _pen: Font
var _head_font: Font
var _h := 200.0 ## the card's height, unscaled


static func find(tree: SceneTree) -> BeatCard:
	return tree.get_first_node_in_group("beat_card") as BeatCard if tree != null else null


static func style(id: String) -> Dictionary:
	return STYLES.get(id, STYLES["job"])


func _ready() -> void:
	add_to_group("beat_card")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print = load("res://branding/fonts/LiberationSans-Bold.ttf") as Font # style-ok: font (a printed slip's own type, as docs/style.md's interface rules allow)
	_pen = Notepad._weight(load(Notepad.PEN_FONT) as Font, 600)
	_head_font = load("res://branding/fonts/Anton-Regular.ttf") as Font # style-ok: font (a printed slip's own type, as docs/style.md's interface rules allow)


## Queues a beat. Keys (all optional but head):
##   style    a STYLES id ("spuddash"); company  the header's words
##   step, steps   "STOP 1 OF 2" in the header (steps 0: none)
##   head     the headline; sub  a line under it in the header's colour
##   body     what to do, in print; quote  a note in pen, in quotes
##   stamp    words for the stamp; bad  a red stamp (else green)
##   warn     the header in warning orange (you're doing it wrong)
##   stars    1-5 drawn by the headline (a rating); secs  how long
func show_beat(b: Dictionary) -> void:
	if _cur.is_empty() or _cur.has("_progress"):
		_begin(b)
		return
	_queue.append(b)
	while _queue.size() > QUEUE:
		_queue.pop_front()


## The beat up now ({} for none) and how many are waiting; for the checks.
func current() -> Dictionary:
	return _cur


func waiting() -> int:
	return _queue.size()


## A card with a bar at `f`, for as long as it keeps being called.
func progress(key: String, f: float, b: Dictionary) -> void:
	_prog = {"key": key, "f": clampf(f, 0.0, 1.0), "beat": b}
	if _cur.has("_progress") and str(_cur["_progress"]) == key:
		_cur["_f"] = _prog["f"]
		_t = minf(_t, IN + 0.5) # keep it up
	elif _cur.is_empty() or (_queue.is_empty() and _t >= MIN_SECS):
		_begin_progress()


func end_progress(key: String) -> void:
	if _prog.is_empty() or str(_prog["key"]) != key:
		return
	_prog = {}
	if _cur.has("_progress"):
		_t = maxf(_t, _hold() + IN) # go now


func _begin_progress() -> void:
	var b: Dictionary = (_prog["beat"] as Dictionary).duplicate()
	b["_progress"] = _prog["key"]
	b["_f"] = _prog["f"]
	_begin(b, false)


func _begin(b: Dictionary, sound := true) -> void:
	_cur = b
	_t = 0.0
	_measure()
	if sound:
		var s := str(style(str(b.get("style", "job"))).get("sound", ""))
		if bool(b.get("warn", false)):
			s = "beat_warn"
		var stream := MissionSounds.named(s)
		if stream != null:
			MissionSounds.play(self, stream, -9.0)
	queue_redraw()


func _hold() -> float:
	if _cur.has("_progress"):
		return 0.6 # kept up by progress()
	var base := float(_cur.get("secs", 0.0))
	if base <= 0.0:
		var words := (str(_cur.get("body", "")) + " " + str(_cur.get("quote", ""))).split(" ", false).size()
		base = SECS + clampf((words - 12) * 0.12, 0.0, 2.0)
	return minf(base, MIN_SECS) if not _queue.is_empty() else base


func _process(delta: float) -> void:
	if _cur.is_empty():
		if not _queue.is_empty():
			_begin(_queue.pop_front())
		elif not _prog.is_empty():
			_begin_progress()
		return
	_t += delta
	if _cur.has("_progress") and (_prog.is_empty() or str(_prog["key"]) != str(_cur["_progress"])):
		_t = maxf(_t, IN + _hold()) # its stop is done or left: go
	# Something waiting cuts a progress card short at once.
	if _cur.has("_progress") and not _queue.is_empty():
		_cur = {}
		return
	if _t >= IN + _hold() + OUT:
		_cur = {}
		queue_redraw()
		return
	if _cur.has("stamp") and not _cur.has("_stamped") and _t > IN + 0.2:
		_cur["_stamped"] = true
		MissionSounds.play(self, MissionSounds.stamp(), -6.0)
	queue_redraw()


# --- drawing -----------------------------------------------------------------------------------

const PAD := 22.0
const HEAD_BAND := 38.0
const HEAD_SIZE := 40
const SUB_SIZE := 19
const BODY_SIZE := 19
const QUOTE_SIZE := 27
const STAMP_SIZE := 40
const STAMP_ROOM := 60.0 ## the strip at the bottom the stamp lands in


func _text_w() -> float:
	return W - PAD * 2.0


func _lines(font: Font, text: String, size: int, width: float) -> int:
	if text == "":
		return 0
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
	return maxi(1, roundi(h / font.get_height(size)))


## The headline's size: smaller if it won't fit on one line.
func _head_size() -> int:
	var text := str(_cur.get("head", "")).to_upper()
	var room := _text_w() - (_stars_w() if int(_cur.get("stars", 0)) > 0 else 0.0)
	var size := HEAD_SIZE
	while size > 24 and _head_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 2
	return size


func _stars_w() -> float:
	return 5 * 26.0 + 10.0


func _measure() -> void:
	var h := HEAD_BAND + 16.0
	h += _head_font.get_height(_head_size()) * 0.95
	if str(_cur.get("sub", "")) != "":
		h += mini(2, _lines(_print, str(_cur["sub"]), SUB_SIZE, _text_w())) * _print.get_height(SUB_SIZE) + 2.0
	if str(_cur.get("body", "")) != "":
		h += 8.0 + _lines(_print, str(_cur["body"]), BODY_SIZE, _text_w()) * _print.get_height(BODY_SIZE)
	if str(_cur.get("quote", "")) != "":
		h += 6.0 + _lines(_pen, _quoted(), QUOTE_SIZE, _text_w()) * _pen.get_height(QUOTE_SIZE) * 0.92
	if _cur.has("_progress"):
		h += 26.0
	if _cur.has("stamp"):
		h += STAMP_ROOM
	_h = h + 22.0


func _quoted() -> String:
	var q := str(_cur.get("quote", ""))
	return q if q.begins_with("\"") else "\"%s\"" % q


func _draw() -> void:
	if _cur.is_empty():
		return
	var vs := get_viewport_rect().size
	var k := maxf(0.55, vs.y / 1080.0)
	var w := minf(W * k, vs.x - 32.0)
	k = w / W
	var come := 1.0 - pow(1.0 - clampf(_t / IN, 0.0, 1.0), 3.0)
	var go := clampf((_t - IN - _hold()) / OUT, 0.0, 1.0)
	var a := come * (1.0 - go)
	var pos := Vector2((vs.x - w) * 0.5, TOP * k + lerpf(-40.0, 0.0, come) * k - go * 30.0 * k)
	draw_set_transform(pos, deg_to_rad(-0.8), Vector2(k, k))
	var st := style(str(_cur.get("style", "job")))
	var band: Color = WARN_HEAD if bool(_cur.get("warn", false)) else st["head"]
	# The ticket: a shadow, the paper with a torn (zigzag) bottom edge.
	_ticket(Vector2(6, 8), Color(0, 0, 0, 0.32 * a))
	_ticket(Vector2.ZERO, Color(PAPER, a))
	draw_rect(Rect2(0, 0, W, HEAD_BAND), Color(band, a))
	var company := str(_cur.get("company", "")).to_upper()
	draw_string(_print, Vector2(PAD, 26), company, HORIZONTAL_ALIGNMENT_LEFT, W * 0.6, 18, Color(1, 1, 1, a))
	var steps := int(_cur.get("steps", 0))
	if steps > 1:
		var step := clampi(int(_cur.get("step", 1)), 1, steps)
		var pip := 11.0
		var px := W - PAD - steps * (pip + 5.0) + 5.0
		for i in steps:
			var r := Rect2(px + i * (pip + 5.0), 14, pip, pip)
			if i < step:
				draw_rect(r, Color(1, 1, 1, 0.95 * a))
			else:
				draw_rect(r, Color(1, 1, 1, 0.8 * a), false, 1.6)
		var lab := "STOP %d OF %d" % [step, steps] if not bool(_cur.get("_all_done", false)) else "ALL STOPS"
		var lw := _print.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(_print, Vector2(px - 10.0 - lw, 25), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85 * a))
	# The headline, and the stars by it.
	var y := HEAD_BAND + 16.0
	var hs := _head_size()
	y += _head_font.get_ascent(hs) * 0.95
	var head := str(_cur.get("head", "")).to_upper()
	draw_string(_head_font, Vector2(PAD, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(PRINT, a))
	var stars := int(_cur.get("stars", 0))
	if stars > 0:
		var hx := PAD + _head_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x + 14.0
		for i in 5:
			_star(Vector2(hx + i * 26.0 + 11.0, y - hs * 0.36), 11.0, Color(STAR, a) if i < stars else Color(PRINT, 0.25 * a))
	y += _head_font.get_descent(hs) * 0.4
	if str(_cur.get("sub", "")) != "":
		y += _print.get_ascent(SUB_SIZE) + 2.0
		var sub_c: Color = GREEN if bool(_cur.get("sub_good", false)) else band.darkened(0.15)
		draw_multiline_string(_print, Vector2(PAD, y), str(_cur["sub"]), HORIZONTAL_ALIGNMENT_LEFT, _text_w(), SUB_SIZE, 2, Color(sub_c, a))
		y += (mini(2, _lines(_print, str(_cur["sub"]), SUB_SIZE, _text_w())) - 1) * _print.get_height(SUB_SIZE) + _print.get_descent(SUB_SIZE)
	if str(_cur.get("body", "")) != "":
		y += 8.0 + _print.get_ascent(BODY_SIZE)
		draw_multiline_string(_print, Vector2(PAD, y), str(_cur["body"]), HORIZONTAL_ALIGNMENT_LEFT, _text_w(), BODY_SIZE, -1, Color(PRINT, 0.9 * a))
		y += (_lines(_print, str(_cur["body"]), BODY_SIZE, _text_w()) - 1) * _print.get_height(BODY_SIZE) + _print.get_descent(BODY_SIZE)
	if str(_cur.get("quote", "")) != "":
		y += 6.0 + _pen.get_ascent(QUOTE_SIZE) * 0.92
		draw_multiline_string(_pen, Vector2(PAD, y), _quoted(), HORIZONTAL_ALIGNMENT_LEFT, _text_w(), QUOTE_SIZE, -1, Color(INK, a))
		y += (_lines(_pen, _quoted(), QUOTE_SIZE, _text_w()) - 1) * _pen.get_height(QUOTE_SIZE) * 0.92
	# The bar while you hold still: dashes filling, like a progress punch.
	if _cur.has("_progress"):
		y += 16.0
		var f := float(_cur.get("_f", 0.0))
		var n := 20
		var dw := (_text_w() - (n - 1) * 4.0) / n
		for i in n:
			var r := Rect2(PAD + i * (dw + 4.0), y, dw, 12)
			if (i + 0.5) / n <= f:
				draw_rect(r, Color(band, a))
			else:
				draw_rect(r, Color(PRINT, 0.18 * a), false, 1.5)
	# The stamp, coming down hard on the right.
	if _cur.has("stamp") and _t > IN:
		var s := clampf((_t - IN) / 0.2, 0.0, 1.0)
		var sc := lerpf(2.2, 1.0, s * s)
		var col: Color = RED if bool(_cur.get("bad", false)) else GREEN
		col.a = 0.82 * s * a
		var text := str(_cur["stamp"]).to_upper()
		var size := STAMP_SIZE
		var tw := _head_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var centre := Vector2(W - tw * 0.5 - 38.0, _h - 18.0 - STAMP_ROOM * 0.5)
		var xf := Transform2D(deg_to_rad(-13.0), Vector2(sc, sc), 0.0, pos + centre.rotated(deg_to_rad(-0.8)) * k)
		draw_set_transform_matrix(xf.scaled_local(Vector2(k, k)))
		var box := Rect2(-tw * 0.5 - 14, -size * 0.5 - 8, tw + 28, size + 12)
		draw_rect(box, col, false, 5.0)
		draw_rect(box.grow(-7), Color(col, col.a * 0.6), false, 2.0)
		draw_string(_head_font, Vector2(-tw * 0.5, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ticket(off: Vector2, c: Color) -> void:
	var pts := PackedVector2Array([off + Vector2(0, 0), off + Vector2(W, 0)])
	var teeth := 24
	var tw := W / teeth
	for i in range(teeth, -1, -1):
		pts.append(off + Vector2(i * tw, _h - (6.0 if i % 2 == 1 else 0.0)))
	draw_colored_polygon(pts, c)


func _star(at: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI * 0.5 + i * PI / 5.0
		pts.append(at + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, c)
