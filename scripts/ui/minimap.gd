class_name Minimap
extends Control
## The minimap, bottom left: a folded piece of the province's road map
## (docs/style.md, "The interface": real Island things, not the round
## disc every city game has). Paper land, the streets printed with their
## names, harbour water, a grid in the margin; north is up, as on paper,
## and you're a gold arrow in the middle that turns the way you face. Your
## route is in highlighter, the waypoint circled in green pen with its name
## written beside it; while you're wanted a ticket gets clipped to the
## corner and the search area is a dashed red pen circle. Every mark on it
## means something (Joe: a coffee ring would have players looking for what
## it marks). On it, through a small API:
##
##   Minimap.find(get_tree())          the one on the HUD (or null)
##   set_marker(id, kind, at)          a fixed icon at a world point; kinds:
##                                     "mission" (a full badge), "car_wash",
##                                     the street challenges (printed small
##                                     in ink), "police_station" (a badge,
##                                     and at the edge pointing the way,
##                                     while you're wanted)
##   remove_marker(id)
##   track(node, kind)                 an icon that follows a Node3D; kinds:
##                                     "police", "fip" (a unit; dropped when
##                                     the node goes), "player" (another
##                                     player, online: OnlineWorld)
##   untrack(node)
##   point_players(secs)               for a while, other players off the
##                                     sheet wait at its edge, pointing the
##                                     way (just come into town: OnlineArrival)
##   set_search_circle(centre, radius) the wanted level's search circle
##   clear_search_circle()             (WantedHud keeps these up to date)
##   set_caption(text)                 a line over the map ("" hides it)
##
## The waypoint (Gps) shows too: the route to it, and its circle, at the
## edge pointing the way while it's off the map.
##
## Drawing cost: the streets (RoadNetwork's centrelines, printed the way
## WorldMap prints them: WorldMap._draw_streets) and their names are drawn
## once, into cached 2D drawing split into TILE squares, so the renderer
## skips the ones off the sheet; each frame only their transform changes
## (where you are, the zoom), and the sheet's paper clips them. The names
## are one more cached item a tile, from a distance-field font so they stay
## sharp as the map zooms, and hidden zoomed right out. Only the icons,
## the arrow, the margin's grid, the folds and the ticket are drawn again
## each frame: a few dozen shapes, gathered into one mesh (ShapeBatch), one
## draw call, and the few words after it. tools/minimap_calls.gd counts
## them piece by piece (no more than the round disc it replaced).
## The water mask is built on a worker thread from the terrain's heights
## (ground below Terrain.WATER_Y), so loading doesn't stall.

## px at 1600 x 900 (scaled with the screen's height): the whole card, and
## the margin round the printed sheet.
const SIZE := Vector2(258, 190)
const FRAME := 13.0
## px from the screen's bottom left corner.
const MARGIN := Vector2(24, 24)
## Degrees the card sits off square: it's a piece of paper.
const TILT := 1.8
## m from the middle to the sheet's side on foot, and when driving fast.
const RANGE_FOOT := 180.0
const RANGE_FAST := 380.0
const FAST := 30.0 ## m/s at which it's zoomed right out
## m: streets are cut into squares this size for drawing (culled off the sheet).
const TILE := 400.0
## m per pixel of the water mask.
const WATER_CELL := 10.0
## m: the margin's grid, like the province's map (letters across, numbers down).
const GRID := 400.0
## The street names: px of font, and the range (m) past which they're hidden.
const NAME_SIZE := 11.0
const NAMES_UNTIL := 280.0

## The palette: the province's road map (WorldMap's), on a paper card.
const CARD := HudStyle.PAPER
const LAND := WorldMap.LAND
const WATER := WorldMap.WATER
const NAME_INK := Color("#55524b")
const HIGHLIGHT := Color("#e2ec2c", 0.62) ## the route, in highlighter
const PEN_GREEN := Color("#1f6b45", 0.92) ## the waypoint (navigation: plate green)
const PEN_RED := Color("#b5482e", 0.9) ## the search area (red clay: wanted)
const RED := HudStyle.WARN
const WASH := HudStyle.SEA_GLASS
const POLICE_BLUE := HudStyle.SLATE
const FIP := HudStyle.CREAM

## The person whose map this is (the player), and the town.
var player: Node3D
var world: Node
## m from the middle to the sheet's side now.
var range_m := RANGE_FOOT
## Markers: id -> {kind, at: Vector3}. Tracked: [{node, kind}].
var markers := {}
var tracked: Array[Dictionary] = []
var search_centre := Vector3.ZERO
var search_radius := 0.0
## True while you're wanted (the ticket's clipped on).
var alarm := false
## The wanted level on the ticket.
var level := 0

var _sheet: Control ## the printed map, inside the margin
var _map: Node2D ## scaled about the sheet's middle
var _shift: Node2D ## moves the world so the player is at the middle
## Until this (ms, Time.get_ticks_msec), other players off the sheet show at its edge.
var _point_players_until := 0
var _search: Node2D
var _icons: Control
## The icons, your arrow, the margin and the ticket, as one mesh a frame.
var _batch: ShapeBatch
var _card_batch: ShapeBatch
var _search_batch: ShapeBatch
var _caption: Label
var _font: Font
var _pen: Font
var _water_task := -1
var _water_image: Image
var _water_rect := Rect2()
var _t := 0.0
var _route: Node2D
## The street tiles: [{node, names, box}], box their streets' extent in metres.
var _tiles: Array[Dictionary] = []
var _names_on := true
## When the ticket went on (for its slap), -1 while it's off.
var _ticket_at := -1.0
## The water mask once it's made (WorldMap draws it too), and where it lies.
var water_texture: ImageTexture
var water_rect := Rect2()


## The minimap on the HUD, or null.
static func find(tree: SceneTree) -> Minimap:
	return tree.get_first_node_in_group("minimap") as Minimap if tree != null else null


func _ready() -> void:
	add_to_group("minimap")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = HudStyle.heading_font()
	_pen = HudStyle.pen_font()
	_sheet = Control.new()
	_sheet.name = "Sheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	# Also clipped to its box, so the street tiles outside it aren't drawn
	# at all (the paper's mask alone doesn't stop them being processed).
	_sheet.clip_contents = true
	_sheet.draw.connect(func() -> void: _sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), LAND))
	add_child(_sheet)
	_map = Node2D.new()
	_map.name = "Map"
	_sheet.add_child(_map)
	_shift = Node2D.new()
	_shift.name = "World"
	_map.add_child(_shift)
	_search = Node2D.new()
	_search.name = "Search"
	_search.draw.connect(_draw_search)
	_route = Node2D.new()
	_route.name = "Route"
	_route.draw.connect(_draw_route)
	_icons = Control.new()
	_icons.name = "Icons"
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_batch = ShapeBatch.new(_icons)
	_icons.draw.connect(_draw_icons)
	add_child(_icons)
	_caption = Label.new()
	_caption.add_theme_font_override("font", _font)
	_caption.add_theme_font_size_override("font_size", 20)
	_caption.add_theme_color_override("font_color", HudStyle.TEXT)
	_caption.add_theme_color_override("font_outline_color", HudStyle.OUTLINE)
	_caption.add_theme_constant_override("outline_size", 5)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.visible = false
	add_child(_caption)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	# The search circle joins the map once the streets are drawn; if the
	# game ends before that, it's freed here.
	if _search != null and not _search.is_inside_tree() and _search.get_parent() == null:
		_search.free()
		_search = null
	if _route != null and _route.get_parent() == null:
		_route.free()
		_route = null


## Hook it to the town and the player. The streets are drawn once the town
## is built (WorldBuilder.network).
func setup(w: Node, who: Node3D) -> void:
	world = w
	player = who
	if w != null and bool(w.get("is_built")):
		_build_map()
	elif w != null and w.has_signal("built"):
		w.connect("built", _build_map, CONNECT_ONE_SHOT)


func set_marker(id: String, kind: String, at: Vector3) -> void:
	markers[id] = {"kind": kind, "at": at}


func remove_marker(id: String) -> void:
	markers.erase(id)


func track(node: Node3D, kind: String) -> void:
	untrack(node)
	tracked.append({"node": node, "kind": kind})


func untrack(node: Node3D) -> void:
	for i in range(tracked.size() - 1, -1, -1):
		if tracked[i]["node"] == node:
			tracked.remove_at(i)


## For `secs`, other players off the sheet wait at its edge, pointing the way.
func point_players(secs: float) -> void:
	_point_players_until = Time.get_ticks_msec() + int(secs * 1000.0)


func set_search_circle(centre: Vector3, radius: float) -> void:
	if centre.is_equal_approx(search_centre) and is_equal_approx(radius, search_radius):
		return
	search_centre = centre
	search_radius = radius
	if _search != null:
		_search.queue_redraw()


func clear_search_circle() -> void:
	if search_radius <= 0.0:
		return
	search_radius = 0.0
	if _search != null:
		_search.queue_redraw()


func set_caption(text: String) -> void:
	_caption.text = text
	_caption.visible = text != ""


## Where a world point is on the minimap now (px, in this control, before
## the card's tilt).
func to_map(p: Vector3) -> Vector2:
	return _sheet.position + _map.transform * _shift.transform * Vector2(p.x, p.z)


## The printed sheet, in this control (px).
func sheet_rect() -> Rect2:
	return Rect2(_sheet.position, _sheet.size)


func _layout() -> void:
	var k := get_viewport_rect().size.y / 900.0
	size = SIZE * k
	position = Vector2(MARGIN.x * k, get_viewport_rect().size.y - MARGIN.y * k - size.y)
	pivot_offset = size * 0.5
	rotation_degrees = TILT
	_sheet.position = Vector2(FRAME, FRAME) * k
	_sheet.size = size - Vector2(FRAME, FRAME) * 2.0 * k
	_icons.size = size
	_caption.size = Vector2(size.x + 80.0, 26.0)
	_caption.position = Vector2(-40.0, -30.0 * k)
	queue_redraw()


## The card itself: a soft shadow, the paper, the line round the print
## (one mesh: each outline drawn on its own was a draw call).
func _draw() -> void:
	if _card_batch == null:
		_card_batch = ShapeBatch.new(self)
	var b := _card_batch
	b.begin()
	var k := size.y / SIZE.y
	var card := Rect2(Vector2.ZERO, size)
	for i in 3:
		var g := (3.0 - i) * 2.0 * k
		b.draw_rect(Rect2(card.position + Vector2(2.0, 4.0) * k, card.size).grow(g), Color(0, 0, 0, 0.07 + 0.05 * i))
	b.draw_rect(card, HudStyle.PAPER_EDGE)
	b.draw_rect(card.grow(-1.0 * k), CARD)
	b.draw_rect(sheet_rect().grow(1.5 * k), HudStyle.INK)
	b.flush()


func _process(delta: float) -> void:
	_t += delta
	_poll_water()
	if player == null or not is_instance_valid(player) or not is_visible_in_tree():
		return
	var p := player.global_position
	var speed := 0.0
	var car: Variant = player.get("vehicle")
	if car is RigidBody3D:
		speed = (car as RigidBody3D).linear_velocity.length()
	var want := lerpf(RANGE_FOOT, RANGE_FAST, smoothstep(4.0, FAST, speed))
	range_m = lerpf(range_m, want, 1.0 - exp(-1.5 * delta))
	# North is up, as on paper: only your arrow turns.
	var half := _sheet.size * 0.5
	_map.position = half
	_map.rotation = 0.0
	_map.scale = Vector2.ONE * (half.x / range_m)
	_shift.position = -Vector2(p.x, p.z)
	_cull_tiles(Vector2(p.x, p.z))
	var wanted := get_tree().root.get_node_or_null("Wanted")
	level = int(wanted.get("level")) if wanted != null else 0
	var was := alarm
	alarm = level > 0
	if alarm and not was:
		_ticket_at = _t
	_icons.queue_redraw()
	var gps := Gps.find(get_tree())
	if _route != null and gps != null and (gps.active or _route.has_meta("drawn")):
		# It's drawn in town coordinates (it moves with the map by itself):
		# again a few times a second as the way ahead shortens, or at once
		# when the zoom changes the line's width.
		_route_t -= delta
		if _route_t <= 0.0 or absf(range_m - _route_range) > _route_range * 0.03 or not _route.has_meta("drawn"):
			_route_t = 0.2
			_route_range = range_m
			_route.queue_redraw()


## Only the street tiles that reach the sheet are drawn (its clip culls to
## the screen, not to the sheet), and their names only zoomed in.
func _cull_tiles(here: Vector2) -> void:
	var reach := Vector2(range_m, range_m * _sheet.size.y / maxf(_sheet.size.x, 1.0)) * 1.05
	var view := Rect2(here - reach, reach * 2.0)
	var names := range_m < NAMES_UNTIL
	for t: Dictionary in _tiles:
		var on := view.intersects(t["box"])
		var node: Node2D = t["node"]
		if node.visible != on:
			node.visible = on
		var n: Node2D = t["names"]
		if n != null and n.visible != (on and names):
			n.visible = on and names


# --- the map, drawn once ----------------------------------------------------------------------

func _build_map() -> void:
	var net: RoadNetwork = world.get("network") if world != null else null
	if net == null:
		return
	var tiles := {} # Vector2i -> Array[RoadEdge]
	for e in net.edges:
		var c := e.bounds.get_center()
		var key := Vector2i(floori(c.x / TILE), floori(c.y / TILE))
		if not tiles.has(key):
			tiles[key] = []
		(tiles[key] as Array).append(e)
	# m per px on foot: the streets' least width and soft edge.
	var px := RANGE_FOOT / (SIZE.x * 0.5 - FRAME)
	var name_nodes: Array[Node2D] = []
	for key: Vector2i in tiles:
		var node := Node2D.new()
		node.name = "Streets_%d_%d" % [key.x, key.y]
		var list: Array = tiles[key]
		list.sort_custom(func(a: RoadNetwork.RoadEdge, b: RoadNetwork.RoadEdge) -> bool: return WorldMap._rank(a) < WorldMap._rank(b))
		node.draw.connect(func() -> void: WorldMap._draw_streets(node, list, px))
		_shift.add_child(node)
		var box := Rect2()
		for e: RoadNetwork.RoadEdge in list:
			box = e.bounds if box.size == Vector2.ZERO else box.merge(e.bounds)
		var labels := street_labels(list, px * NAME_SIZE)
		var names: Node2D = null
		if not labels.is_empty():
			names = Node2D.new()
			names.name = "Names_%d_%d" % [key.x, key.y]
			names.draw.connect(_draw_names.bind(names, labels, px))
			name_nodes.append(names)
		_tiles.append({"node": node, "names": names, "box": box.grow(20.0)})
	_shift.add_child(_route)
	# The names over the streets and the route, under the search area.
	for n in name_nodes:
		_shift.add_child(n)
	_shift.add_child(_search)
	var terrain: Terrain = world.get("terrain")
	if terrain != null and terrain.nx > 0:
		_water_task = WorkerThreadPool.add_task(_make_water.bind(terrain))


## Where the street names go in a tile: each named street once, along its
## longest straight stretch there, if the name fits on it, upright.
## `em` is the font's size in metres. [{text, at, angle}].
static func street_labels(edges: Array, em: float) -> Array[Dictionary]:
	var font := HudStyle.map_print_font()
	var best := {} # name -> [length, a, b]
	for e: RoadNetwork.RoadEdge in edges:
		if e.name == "" or e.minor:
			continue
		for i in e.points.size() - 1:
			var a := e.points[i]
			var b := e.points[i + 1]
			var l := a.distance_to(b)
			if not best.has(e.name) or l > float(best[e.name][0]):
				best[e.name] = [l, a, b]
	var out: Array[Dictionary] = []
	for n: String in best:
		var text := short_name(n)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(NAME_SIZE)).x * em / NAME_SIZE
		var l: float = best[n][0]
		if width * 1.2 > l:
			continue
		var a: Vector2 = best[n][1]
		var b: Vector2 = best[n][2]
		var angle := (b - a).angle()
		if angle > PI * 0.5:
			angle -= PI
		elif angle <= -PI * 0.5:
			angle += PI
		out.append({"text": text, "at": (a + b) * 0.5, "angle": angle})
	return out


## A street's name as the map prints it: capitals, the usual short forms.
static func short_name(n: String) -> String:
	var words := n.split(" ")
	var last := words[words.size() - 1]
	var short := {"Street": "St", "Avenue": "Ave", "Road": "Rd", "Drive": "Dr", "Boulevard": "Blvd", "Lane": "Ln", "Crescent": "Cres", "Court": "Ct", "Highway": "Hwy", "Place": "Pl"}
	if words.size() > 1 and short.has(last):
		words[words.size() - 1] = short[last]
	return " ".join(words).to_upper()


func _draw_names(node: Node2D, labels: Array[Dictionary], px: float) -> void:
	var font := HudStyle.map_print_font()
	var fs := int(NAME_SIZE)
	for l: Dictionary in labels:
		var text: String = l["text"]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		node.draw_set_transform(l["at"], l["angle"], Vector2.ONE * px)
		node.draw_string(font, Vector2(-w * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAME_INK)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The water: a small mask, one pixel per WATER_CELL metres, of where the
## ground is below the water line (on a worker thread).
func _make_water(terrain: Terrain) -> void:
	var w := int(float(terrain.nx - 1) * terrain.spacing / WATER_CELL)
	var h := int(float(terrain.nz - 1) * terrain.spacing / WATER_CELL)
	var img := Image.create(w, h, false, Image.FORMAT_LA8)
	for y in h:
		for x in w:
			var gx := terrain.origin.x + (x + 0.5) * WATER_CELL
			var gz := terrain.origin.y + (y + 0.5) * WATER_CELL
			if terrain.height_at(gx, gz) < Terrain.WATER_Y:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	_water_image = img
	_water_rect = Rect2(terrain.origin, Vector2(w, h) * WATER_CELL)


func _poll_water() -> void:
	if _water_task < 0 or not WorkerThreadPool.is_task_completed(_water_task):
		return
	WorkerThreadPool.wait_for_task_completion(_water_task)
	_water_task = -1
	if _water_image == null:
		return
	var tex := ImageTexture.create_from_image(_water_image)
	water_texture = tex
	water_rect = _water_rect
	var water := Node2D.new()
	water.name = "Water"
	# Smoothed between its 10 m cells, so the shore isn't stairs.
	water.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	water.draw.connect(func() -> void: water.draw_texture_rect(tex, _water_rect, false, WATER))
	_shift.add_child(water)
	_shift.move_child(water, 0) # under the streets
	_water_image = null


# --- drawn each frame --------------------------------------------------------------------------

## The search area, in world space (so it moves and clips with the map): a
## dashed red pen circle with the faintest wash inside.
func _draw_search() -> void:
	if search_radius <= 0.0:
		return
	# One mesh: the dashes drawn one by one were a draw call each, about
	# a hundred (tools/minimap_calls.gd).
	if _search_batch == null:
		_search_batch = ShapeBatch.new(_search)
	var b := _search_batch
	b.begin()
	var c := Vector2(search_centre.x, search_centre.z)
	b.draw_circle(c, search_radius, Color(HudStyle.CLAY, 0.08))
	var px := RANGE_FOOT / (SIZE.x * 0.5 - FRAME) # metres per pixel on foot
	var dashes := clampi(int(TAU * search_radius / (14.0 * px)), 12, 72)
	for i in dashes:
		var a0 := TAU * i / dashes
		b.draw_arc(c, search_radius, a0, a0 + TAU / dashes * 0.6, 4, PEN_RED, 2.2 * px)
	b.flush()


var _route_t := 0.0
var _route_range := 0.0


## The way to the waypoint, in highlighter, in world space like the streets.
func _draw_route() -> void:
	var gps := Gps.find(get_tree())
	_route.set_meta("drawn", gps != null and gps.shows_route())
	if gps == null or not gps.shows_route():
		return
	var pts := gps.route_ahead()
	if pts.size() < 2:
		return
	var px := range_m / (_sheet.size.x * 0.5)
	# The course on past the waypoint (a race's next leg), fainter.
	if gps.beyond.size() > 1:
		_route.draw_polyline(gps.beyond, Color(HIGHLIGHT, HIGHLIGHT.a * 0.5), 6.0 * px)
	_route.draw_polyline(pts, HIGHLIGHT, 8.0 * px)


func _draw_icons() -> void:
	_batch.begin()
	var k := size.y / SIZE.y
	var sheet := sheet_rect()
	var mid := sheet.get_center()
	var inner := sheet.grow(-9.0 * k)
	var words: Array[Array] = [] # [font, at, text, size, colour], drawn after the shapes
	_draw_folds(k)
	_draw_margin(k, words)
	# Fixed markers. Only what matters now is a full-size badge: a mission
	# to start, and the police station while you're wanted (that one also
	# waits at the edge, pointing the way, when it's off the sheet). The
	# rest (the street challenges, the car washes, the station otherwise)
	# are printed small in ink, like a road map's legend, and only where
	# they are on the sheet; one that would sit on another is left off. A
	# row of badges along the edge was the minimap's biggest mess (Joe).
	var badges: Array[Array] = []
	var printed: Array[Vector2] = []
	for id: String in markers:
		if not OnlineFeatures.marker_on(id):
			continue # not in the online game yet
		var m: Dictionary = markers[id]
		var kind := str(m["kind"])
		var at := to_map(m["at"])
		var big := kind == "mission" or (kind == "police_station" and alarm)
		if not inner.has_point(at):
			if kind == "police_station" and alarm:
				badges.append([kind, _to_edge(mid, at, inner), true])
			continue
		if big:
			badges.append([kind, at, false])
			continue
		var clear := true
		for q in printed:
			if q.distance_to(at) < 11.0 * k:
				clear = false
				break
		if clear:
			printed.append(at)
			_batch.draw_circle(at, 6.0 * k, Color(LAND, 0.85))
			MapIcons.glyph(_batch, kind, at, k * 0.8, Color(HudStyle.INK, 0.8), _font)
	for bd: Array in badges:
		_icon(bd[0], bd[1], k * (0.85 if bd[2] else 1.0), bd[2])
	for i in range(tracked.size() - 1, -1, -1):
		var t: Dictionary = tracked[i]
		if not is_instance_valid(t["node"]):
			tracked.remove_at(i)
			continue
		var at := to_map((t["node"] as Node3D).global_position)
		if sheet.grow(-4.0 * k).has_point(at):
			_icon(str(t["kind"]), at, k, false)
		elif str(t["kind"]) == "player" and Time.get_ticks_msec() < _point_players_until and (t["node"] as Node3D).visible:
			# Just come into town: the others, at the edge, pointing the way.
			_icon("player", _to_edge(mid, at, inner), k * 0.85, true)
	# The waypoint: circled in green pen with its name beside it; at the
	# edge, pointing the way, while it's off the sheet.
	var gps := Gps.find(get_tree())
	if gps != null and gps.shows_pin():
		var at := to_map(gps.target)
		if not inner.has_point(at):
			var tip := _to_edge(mid, at, sheet.grow(-3.0 * k))
			var dir := (at - mid).normalized()
			var side := dir.orthogonal()
			_batch.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 12.0 * k + side * 7.0 * k, tip - dir * 12.0 * k - side * 7.0 * k]), HudStyle.WAYPOINT)
			_batch.draw_circle(tip - dir * 16.0 * k, 5.5 * k, HudStyle.PAPER)
			_batch.draw_circle(tip - dir * 16.0 * k, 3.5 * k, HudStyle.WAYPOINT)
		else:
			_pen_loop(at, 10.0 * k, k)
			var label := gps.place
			if label.length() > 18:
				label = label.substr(0, 17) + "…"
			if label != "":
				var fs := maxi(1, int(17 * k))
				var w := _pen.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				# Beside the circle, on whichever side has room.
				var x := at.x + 13.0 * k
				if x + w > sheet.end.x - 2.0 * k:
					x = at.x - 13.0 * k - w
				words.append([_pen, Vector2(x, at.y + 5.0 * k), label, fs, PEN_GREEN])
	# You: an arrow the way you face (north is up).
	if player != null:
		var face := -player.global_basis.z
		var car: Variant = player.get("vehicle")
		if car is Node3D:
			face = -(car as Node3D).global_basis.z
		MapIcons.arrow(_batch, mid, Vector2(face.x, face.z).angle() + PI * 0.5, k * 1.15)
	if alarm:
		_draw_ticket(k, words)
	_batch.flush()
	for w: Array in words:
		_icons.draw_string(w[0], w[1], w[2], HORIZONTAL_ALIGNMENT_LEFT, -1, w[3], w[4])


## From the middle toward `at`, the point where that line leaves `box`.
func _to_edge(mid: Vector2, at: Vector2, box: Rect2) -> Vector2:
	var d := at - mid
	var half := box.size * 0.5
	var s := 1.0
	if absf(d.x) > 0.001:
		s = minf(s, half.x / absf(d.x))
	if absf(d.y) > 0.001:
		s = minf(s, half.y / absf(d.y))
	return box.get_center() + d * s


## The creases from being folded in three and in half: a shade and a
## highlight, faint, fixed to the paper.
func _draw_folds(k: float) -> void:
	var dark := Color(0, 0, 0, 0.12)
	var light := Color(1, 1, 1, 0.22)
	for f: float in [1.0 / 3.0, 2.0 / 3.0]:
		var x := size.x * f
		_batch.draw_line(Vector2(x, 0), Vector2(x, size.y), dark, 1.2 * k)
		_batch.draw_line(Vector2(x + 1.2 * k, 0), Vector2(x + 1.2 * k, size.y), light, 1.2 * k)
	var y := size.y * 0.5
	_batch.draw_line(Vector2(0, y), Vector2(size.x, y), dark, 1.2 * k)
	_batch.draw_line(Vector2(0, y + 1.2 * k), Vector2(size.x, y + 1.2 * k), light, 1.2 * k)
	# The panels between the folds lie a little differently to the light.
	for i in 3:
		for j in 2:
			if (i + j) % 2 == 1:
				_batch.draw_rect(Rect2(Vector2(size.x * i / 3.0, size.y * j * 0.5), Vector2(size.x / 3.0, size.y * 0.5)), Color(0.24, 0.16, 0.04, 0.035))


## The margin's grid, as the province's map has it: a tick where each grid
## line meets the edge, and the square's letter (across) or number (down)
## between, moving with the map.
func _draw_margin(k: float, words: Array[Array]) -> void:
	if player == null:
		return
	var sheet := sheet_rect()
	var p := player.global_position
	var mpp := range_m / (sheet.size.x * 0.5) # m per px
	var fs := maxi(1, int(12 * k))
	var ink := Color(HudStyle.INK, 0.85)
	# Across: letters in the top margin.
	var x0 := p.x - sheet.size.x * 0.5 * mpp
	var x1 := p.x + sheet.size.x * 0.5 * mpp
	for c in range(floori(x0 / GRID), floori(x1 / GRID) + 1):
		var gx := c * GRID
		var sx := sheet.position.x + (gx - x0) / mpp
		if sx > sheet.position.x and sx < sheet.end.x:
			_batch.draw_line(Vector2(sx, sheet.position.y - 5.0 * k), Vector2(sx, sheet.position.y), ink, 1.0 * k)
		var a := maxf(sheet.position.x + (gx - x0) / mpp, sheet.position.x)
		var b := minf(sheet.position.x + (gx + GRID - x0) / mpp, sheet.end.x)
		if b - a < 14.0 * k:
			continue
		var letter := char(65 + posmod(c + 13, 26))
		var lw := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if alarm and (a + b) * 0.5 > size.x * 0.55:
			continue # under the ticket
		words.append([_font, Vector2((a + b) * 0.5 - lw * 0.5, sheet.position.y - 2.5 * k), letter, fs, ink])
	# Down: numbers in the left margin.
	var z0 := p.z - sheet.size.y * 0.5 * mpp
	var z1 := p.z + sheet.size.y * 0.5 * mpp
	for r in range(floori(z0 / GRID), floori(z1 / GRID) + 1):
		var gz := r * GRID
		var sy := sheet.position.y + (gz - z0) / mpp
		if sy > sheet.position.y and sy < sheet.end.y:
			_batch.draw_line(Vector2(sheet.position.x - 5.0 * k, sy), Vector2(sheet.position.x, sy), ink, 1.0 * k)
		var a := maxf(sheet.position.y + (gz - z0) / mpp, sheet.position.y)
		var b := minf(sheet.position.y + (gz + GRID - z0) / mpp, sheet.end.y)
		if b - a < 14.0 * k:
			continue
		var num := str(posmod(r + 20, 30) + 1)
		var nw := _font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		words.append([_font, Vector2(sheet.position.x * 0.5 - nw * 0.5, (a + b) * 0.5 + fs * 0.35), num, fs, ink])


## A loop of pen round a point, the way you'd circle something on a map:
## a bit more than once round, not quite round.
func _pen_loop(at: Vector2, r: float, k: float) -> void:
	var pts := PackedVector2Array()
	var n := 28
	for i in n + 4:
		var a := -2.2 + TAU * i / n
		var rr := r * (1.0 + 0.1 * sin(a * 3.0 + 1.0)) + 1.2 * k * float(i) / n
		pts.append(at + Vector2(cos(a) * rr * 1.15, sin(a) * rr * 0.92))
	_batch.draw_polyline(pts, PEN_GREEN, 2.0 * k, true)


## Wanted: a ticket clipped to the top right corner, the level in clay
## shields, slapped on when it starts.
func _draw_ticket(k: float, words: Array[Array]) -> void:
	var slap := 1.0
	if _ticket_at >= 0.0:
		var e := _t - _ticket_at
		slap = 1.0 + 0.35 * maxf(0.0, 1.0 - e / 0.18)
	var w := 92.0 * k
	var h := 50.0 * k
	var xf := Transform2D(-0.14, Vector2(size.x - w * 0.5 + 6.0 * k, h * 0.5 - 6.0 * k)) * Transform2D(0.0, Vector2.ONE * slap, 0.0, Vector2.ZERO)
	var box := func(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([xf * r.position, xf * Vector2(r.end.x, r.position.y), xf * r.end, xf * Vector2(r.position.x, r.end.y)])
	var o := Vector2(-w, -h) * 0.5
	_batch.draw_colored_polygon(box.call(Rect2(o + Vector2(2, 3) * k, Vector2(w, h))), Color(0, 0, 0, 0.22))
	_batch.draw_colored_polygon(box.call(Rect2(o, Vector2(w, h))), Color("#fffaeb"))
	_batch.draw_colored_polygon(box.call(Rect2(o, Vector2(w, h * 0.34))), HudStyle.CLAY)
	var outline: PackedVector2Array = box.call(Rect2(o, Vector2(w, h)))
	outline.append(outline[0])
	_batch.draw_polyline(outline, HudStyle.PAPER_EDGE, 1.0 * k, true)
	# The shields: the level, out of the most there is.
	var most := 4
	var sw := 13.0 * k
	for i in most:
		var c := o + Vector2(w * (i + 0.5) / most, h * 0.68)
		var s := PackedVector2Array([c + Vector2(-sw * 0.5, -sw * 0.45), c + Vector2(sw * 0.5, -sw * 0.45), c + Vector2(sw * 0.5, sw * 0.1),
			c + Vector2(0, sw * 0.55), c + Vector2(-sw * 0.5, sw * 0.1)])
		for q in s.size():
			s[q] = xf * s[q]
		_batch.draw_colored_polygon(s, HudStyle.CLAY if i < level else Color("#ddd3c4"))
	# The clip: a loop of wire over the corner.
	var clip := xf * (o + Vector2(8.0 * k, 0))
	_batch.draw_rect(Rect2(clip - Vector2(3, 8) * k, Vector2(6, 14) * k), Color("#9aa0a6"), false, 1.6 * k, true)
	var fs := maxi(1, int(17 * k))
	var t := "WANTED"
	var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# The word is drawn level (text can't tilt in the batch); the ticket's
	# turn is small enough that it sits in the band.
	words.append([_font, xf * (o + Vector2(w * 0.5 + 6.0 * k, h * 0.17)) + Vector2(-tw * 0.5, fs * 0.36), t, fs, HudStyle.PAPER])


func _icon(kind: String, at: Vector2, k: float, on_edge: bool) -> void:
	var dark := Color(0, 0, 0, 0.75)
	match kind:
		"car_wash":
			# A droplet.
			var drop := PackedVector2Array([at + Vector2(0, -8.5 * k)])
			for s in 13:
				# Round the bottom from just right of the top to just left of it.
				var a := -PI * 0.5 + 0.6 + (TAU - 1.2) * s / 12.0
				drop.append(at + Vector2(cos(a), sin(a)) * 5.5 * k + Vector2(0, 1.5 * k))
			_batch.draw_circle(at + Vector2(0, 1.5 * k), 7.5 * k, dark)
			_batch.draw_colored_polygon(drop, WASH)
		"police_station":
			# A shield.
			var w := 12.0 * k
			var h := 14.0 * k
			var o := at - Vector2(w, h) * 0.5
			var shield := PackedVector2Array([o + Vector2(w * 0.5, 0), o + Vector2(w, h * 0.12), o + Vector2(w, h * 0.5),
				o + Vector2(w * 0.5, h), o + Vector2(0, h * 0.5), o + Vector2(0, h * 0.12)])
			_batch.draw_circle(at, 9.5 * k, dark)
			_batch.draw_colored_polygon(shield, POLICE_BLUE)
			_batch.draw_circle(at + Vector2(0, -0.5 * k), 2.0 * k, Color.WHITE)
		"police":
			# A unit: flashing red and blue.
			var c := RED if fmod(_t, 0.5) < 0.25 else POLICE_BLUE
			_batch.draw_circle(at, 6.0 * k, dark)
			_batch.draw_circle(at, 4.5 * k, c)
		"mission":
			# The map's steering wheel, a little bigger than a dot.
			MapIcons.draw(_batch, kind, at, k * 1.1, _font)
		"speed_trap", "jump", "street_run", "race", "mud_run":
			MapIcons.draw(_batch, kind, at, k * 0.9, _font)
		"player":
			# Another player, online: plate green with a paper middle.
			_batch.draw_circle(at, 7.0 * k, dark)
			_batch.draw_circle(at, 5.5 * k, HudStyle.PLATE)
			_batch.draw_circle(at, 2.5 * k, HudStyle.PAPER)
		"fip":
			_batch.draw_rect(Rect2(at - Vector2(6, 6) * k, Vector2(12, 12) * k), dark)
			_batch.draw_rect(Rect2(at - Vector2(4.5, 4.5) * k, Vector2(9, 9) * k), FIP)
		_:
			_batch.draw_circle(at, 5.0 * k, dark)
			_batch.draw_circle(at, 3.5 * k, Color.WHITE)
	if on_edge:
		_batch.draw_arc(at, 10.5 * k, 0.0, TAU, 16, Color(HudStyle.INK, 0.45), 1.0 * k)
