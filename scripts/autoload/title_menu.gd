extends Node
## The title menu: the plate over the live town when the game starts, on
## the Sand Bar Visitor Guide, whose contents are the menu (MenuItem): Play,
## Character (the character creator), Settings (graphics, volume, the seat:
## GameSettingsPanel), Controls (every key and button, ControlsList; then
## the mouse, driving help and controller settings, AimSettingsPanel, and
## the keyboard page, KeyBindsPanel), Credits and Quit. Each page is the
## province's form, beside the guide (HudStyle.form_*). Esc during play
## brings it back as the pause menu: the glovebox (Glovebox), a tag on each
## thing in it (Resume, Map, Phone, Players, Character, Settings, Controls,
## Leave town, Quit), a page in its place when one's open. While it's up
## the player can't move, the game's HUD is hidden, and the mouse is free
## for clicking. docs/style.md, "The interface".
##
## Clicking the version number in the corner seven times turns developer
## mode on (DevMode); Settings can turn it off again.
##
## In a browser, clicking Play is also what lets the game take the mouse
## (browsers only allow that after a click). There's no Quit there.

const TITLE_ART := "res://branding/title.png"
## The visitor guide's contents, in order (what's not up is left out).
const GUIDE := ["play", "alone", "character", "settings", "controls", "credits", "quit"]
## Each page's form: [from, title, number, the line under it].
const FORMS := {
	"settings": ["Province of Prince Eddie Island", "Settings", "Form TCA-12", "Please print"],
	"controls": ["Province of Prince Eddie Island", "Controls", "Form TCA-13", "Please print"],
	"keys": ["Province of Prince Eddie Island", "Controls", "Form TCA-13B", "Keys, one at a time"],
	"credits": ["Sand Bar Visitor Guide", "Credits", "", "The back page"],
	"players": ["Sand Bar Visitor Guide", "Players", "", ""],
}
## The loading screens, drawn by tools/make_branding.py, shown in turn while
## the town is built. The first is the same picture as the boot splash, so
## the hand-over from the engine's splash doesn't jump. Imported compressed
## (BC7; their .import files are kept in git): 2 MB of graphics memory each
## instead of 8, with two or three up at once while the town loads, when
## the memory is at its fullest.
const LOADING_ART := [
	"res://branding/loading/01.jpg",
	"res://branding/loading/02.jpg",
	"res://branding/loading/03.jpg",
	"res://branding/loading/04.jpg",
	"res://branding/loading/05.jpg",
	"res://branding/loading/06.jpg",
]
## Seconds the first picture (the boot splash's) stays up, then each of the
## others, picked in a fresh shuffled order each launch; and the cross-fade.
const LOADING_FIRST := 2.5
const LOADING_HOLD := 5.0
const LOADING_FADE := 0.8
## The band along the bottom of the loading screen: its height, and the
## palette's plate green, paper and sticker gold (docs/style.md), in the
## brochure's faces.
const LOADING_BAND := 76
const LOADING_GREEN := Color("#1f6b45")
const LOADING_PAPER := Color("#f2efe6")
const LOADING_GOLD := Color("#f2c230")
const LOADING_HEAD_FONT := "res://branding/fonts/BebasNeue-Regular.ttf"
const LOADING_BODY_FONT := "res://branding/fonts/LiberationSans-Bold.ttf"
## Tips along the bottom of the loading screen, one per picture.
const LOADING_TIPS := [
	"Nobody on the Island locks their car. Walk up to a driver's door and press {interact} to find out.",
	"{handbrake} is the handbrake. The roundabouts were built for it, probably.",
	"Your phone ({phone}) has jobs, SpudDash and the garage. Rent's due either way.",
	"Level one is someone calling your mother. Level four is the federal government. Same news, bigger car.",
	"The red on the roads isn't paint. It's the dirt. It gets on everything.",
	"Graphics are in Settings: Low, Medium or High. Low is for laptops. It's still the Island.",
	"Tim Hardly's is open. Tim Hardly's is always open. Nobody knows who Tim is.",
	"Wanted? Lose the cruiser, or sit in a car wash until it blows over. Get the undercoat. It takes a while.",
	"Windows fogged up in Victoria Park? The police knock twice. They already know your father.",
]

## Loading tip `i`, with the keys as they're set now ({interact} and so
## on: the first keyboard key of that action, on this keyboard's layout).
func _tip(i: int) -> String:
	var tip := str(LOADING_TIPS[i % LOADING_TIPS.size()])
	for action: String in ["interact", "handbrake", "phone"]:
		var shown := InputSetup.key_text(action)
		tip = tip.replace("{%s}" % action, shown if shown != "" else action)
	return tip


## The first time Play is pressed: what the game is, and where the keys are.
const WELCOME := [
	"An open town to drive, work and get into trouble in: Charlottetown, built street by street from the real map.", # style-ok: charlatown (Joe approved the welcome; it names the real map)
	"",
	"Nobody locks their car. Jobs are on your phone. The police will notice you eventually; your aunt already has.",
	"",
	"The ones with names over their heads are other players. They can see you too.",
	"",
	"The keys are under Controls in this menu (Esc, any time). Graphics and sound are in Settings.",
]

var _layer: CanvasLayer
var _shade: ColorRect
## The title's left side: the plate and the visitor guide.
var _left: VBoxContainer
## The guide and the page beside it (paused, the page alone, in the middle).
var _row: HBoxContainer
## The guide's list (the MenuItems, on the title).
var _guide_list: VBoxContainer
## Down the left on the title, the town a shade darker.
var _fade: TextureRect
## Paused: the glovebox and "PAUSED", where you are under it.
var _pause: Control
var _glovebox: Glovebox
var _where: Label
## Every MenuItem, by what it's for.
var _items := {}
## The form's head: who it's from, what it is, its number, the line under.
var _form_from: Label
var _form_title: Label
var _form_number: Label
var _form_note: Label
## SAVED, stamped on the form when a change is saved.
var _stamp: Label
## The car you were last in: its registration's in the glovebox.
var _last_car: WeakRef
var _play: Button
## Leave town, in the pause menu while online. The game is online only
## (Joe, 2026-12-30): Play joins the server (scripts/net/, docs/online.md).
var _online: Button
## Play alone: developer mode only, for trying things without a server.
var _alone: Button
## Who's in town: a page of the pause menu while online (OnlinePlayers).
var _players_button: Button
var _players_page: OnlinePlayers
## How the town is, under the buttons on the title (Online.peek).
var _town: Label
var _peek_t := 0.0
var _connecting := false
var _map: Button
var _phone: Button
var _info: Label
var _game_settings: GameSettingsPanel
var _controls_page: VBoxContainer
var _controls_list: ControlsList
var _controls: AimSettingsPanel
var _keys: KeyBindsPanel
var _credits: VBoxContainer
## Clicks on the version number so far (DevMode.TAPS turns it on).
var _version_taps := 0
## Holds the settings pages beside the buttons, scrolling when they're taller
## than the room left under the title art.
var _settings: ScrollContainer
## The paper card the pages are on.
var _page_card: PanelContainer
## The menu buttons that open a page: page -> Button (focus goes back to it).
var _page_buttons := {}
var _menu: Control
var _character: Button
var _creator: CharacterCreator
var _started := false
var _open := false
## The loading screen, up until the town round the spawn is built.
var _loading: Control
var _loading_label: Label
var _loading_tip: Label
var _loading_spinner: Control
## Two pictures, bottom and top, for cross-fading between loading screens.
var _loading_art: Array[TextureRect] = []
var _loading_index := 0
var _loading_time := 0.0
var _loading_start_ms := 0
var _loading_tip_start := 0
var _loading_order: Array = []
## When the town was built (ms), for the most the loading screen waits on
## the shader warm-up after it.
var _built_ms := -1
const WARMUP_WAIT_MS := 10000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Online.is_server:
		return # the dedicated server shows nothing
	_build()
	_build_loading()
	_show(true)
	_layer.visible = false
	Online.joined_session.connect(_on_online_joined)
	Online.join_failed.connect(_on_online_failed)
	Online.left_session.connect(_on_online_left)
	Online.status_heard.connect(_on_status)


func _process(delta: float) -> void:
	if _loading == null:
		return # (the dedicated server)
	# On the title: how's the town? Asked now and then (a few bytes).
	if _open and not _started and not _connecting and not Online.online() and not _loading.visible:
		_peek_t -= delta
		if _peek_t <= 0.0:
			_peek_t = 20.0
			if _town.text == "":
				_town.text = OnlineLines.STATUS_ASKING
			Online.peek()
	if _loading.visible:
		_animate_loading()
		var scene := get_tree().current_scene
		var world := scene.get_node_or_null("World") if scene != null else null
		# Up until the town's built and its shaders are warmed up
		# (ShaderWarmup: a few frames; never more than WARMUP_WAIT).
		var built := world != null and bool(world.get("is_built"))
		if built and _built_ms < 0:
			_built_ms = Time.get_ticks_msec()
		var warm := ShaderWarmup.done or (_built_ms >= 0 and Time.get_ticks_msec() - _built_ms > WARMUP_WAIT_MS)
		if built and warm:
			_loading.visible = false
			_layer.visible = _open
			# The loading screen is only shown once: let go of its pictures
			# (full-screen, 2 MB of graphics memory each even compressed,
			# which counts on chips with a small slice of it).
			for art in _loading_art:
				art.texture = null
		elif built:
			# Built, the shaders still warming (up to WARMUP_WAIT_MS): not
			# "Ready", which reads as stuck for ten seconds.
			_loading_label.text = "WARMING IT UP\u2026"
		elif world != null:
			_loading_label.text = "%s\u2026" % str(world.get("loading_step")).to_upper()
	if not _open:
		var pl := _player()
		var v: Variant = pl.get("vehicle") if pl != null else null
		if v is Car:
			_last_car = weakref(v)
	# Keep the player still while the menu is up (the scene may have only
	# just loaded, or the player may have got into a car).
	if _open:
		# The scene may have only just loaded under the menu.
		_set_hud(false)
		var p := _player()
		if p != null and p.get("vehicle") == null:
			p.set("input_enabled", false)


func _unhandled_input(event: InputEvent) -> void:
	var notes := get_tree().root.get_node_or_null("FieldNotes")
	if notes != null and notes.get("_panel") != null and (notes.get("_panel") as Control).visible:
		return # Esc closes the note box first
	if _creator != null and _creator.visible:
		return # the creator handles its own Esc
	# A page up (Settings, Controls, Credits): Esc or B goes back to the
	# menu's buttons, not straight into the game.
	if _open and _page_card.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		var back: Button = _page_buttons.get(_page_shown(), _play)
		if _keys.visible:
			_settings_page("controls") # the keyboard page is under Controls
			_controls.first().grab_focus.call_deferred()
		else:
			_settings_page("")
			back.grab_focus.call_deferred()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and _started:
		if _open:
			_resume()
		else:
			_show(false)
		get_viewport().set_input_as_handled()


func _show(first: bool) -> void:
	_open = true
	_layer.visible = true
	_play.text = "Play" if first else "Resume"
	_map.visible = not first
	_phone.visible = not first
	# Credits on the title only: in town the menu has Players and Leave
	# town, and needs the room.
	_page_buttons["credits"].visible = first
	_alone.visible = first and DevMode.on()
	_lay_out(first)
	_peek_t = 0.0 # (asks how the town is straight away, on the title)
	_refresh_online()
	_info.text = ""
	_settings_page("")
	_set_hud(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Paused, in the game (not under the title, where the town is the
	# backdrop): the arrows and the stick that move round the menu are the
	# car's throttle and steering too, and the police, the meter and the
	# traffic would carry on without you.
	if not first:
		GamePause.set_paused(get_tree(), true)
	_play.grab_focus.call_deferred()


func _resume() -> void:
	_open = false
	_started = true
	_layer.visible = false
	_set_hud(true)
	GamePause.set_paused(get_tree(), false)
	var p := _player()
	if p != null and p.get("vehicle") == null:
		p.set("input_enabled", true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Play: into town on the server (the game is online only), or Resume.
func _play_pressed() -> void:
	if _started:
		_resume()
		return
	if Online.online():
		_into_town()
		return
	_join()


## Play alone (developer mode): the town without a server.
func _alone_pressed() -> void:
	if Online.online():
		Online.leave("")
	_into_town()


## Into town: the first time ever, a word of welcome first.
func _into_town() -> void:
	if _welcomed():
		_resume()
		return
	var cfg := ConfigFile.new()
	cfg.load(DevMode.SAVE_PATH)
	cfg.set_value("welcome", "seen", true)
	cfg.save(DevMode.SAVE_PATH)
	_settings_page("")
	var net := OnlineState.net()
	ConfirmBox.ask(_layer, "Welcome to Sand Bar", "\n".join(WELCOME), "Let's go", "Controls", _resume,
		func() -> void: _settings_page("controls"), true, "postcard", str(net.my_name) if net != null else "")


## The name to go by (and, under it, the server's address, blank for the
## town's own), then into town once the server's welcomed us.
## (The first time only: after that Play goes straight in, and the name's
## changed in Settings, Online. The server's address is asked for in
## developer mode only.)
func _join() -> void:
	var last := Online.last_join()
	if str(last["name"]) != "":
		_connect_now(str(last["address"]), str(last["name"]))
		return
	var fields := [["Name", "", OnlineLines.NAME_HINT]]
	if DevMode.on():
		fields.append(["Server (leave it blank for the town's own)", last["address"], Online.DEFAULT_HOST])
	ConfirmBox.ask_fields(_layer, OnlineLines.JOIN_TITLE, OnlineLines.JOIN_BODY, fields, "Go", "Not now",
		func(values: Array[String]) -> void:
			var n := values[0].strip_edges()
			if not OnlineFilter.name_ok(n):
				_info.text = OnlineLines.NAME_REFUSED
				return
			_connect_now(values[1] if values.size() > 1 else str(last["address"]), n))


func _connect_now(to: String, who: String) -> void:
	_info.text = OnlineLines.CONNECTING
	_play.disabled = true
	_connecting = true
	Online.join(to, who)


## The town's line under the buttons (the answer to Online.peek).
func _on_status(status: Dictionary) -> void:
	if _started or _connecting:
		return
	if status.is_empty():
		_town.text = OnlineLines.STATUS_DOWN
	elif int(status.get("protocol", 0)) != Online.PROTOCOL:
		_town.text = OnlineLines.STATUS_UPDATE
	else:
		_town.text = OnlineLines.status(int(status.get("players", 0)), int(status.get("max", Online.MAX_PLAYERS)))


## Leave town (the pause menu): back to the title, money kept on the server.
func _online_pressed() -> void:
	if not Online.online():
		return
	ConfirmBox.ask(_layer, OnlineLines.LEAVE_TITLE, OnlineLines.LEAVE_BODY, OnlineLines.LEAVE_ONLINE, "Stay",
		func() -> void: Online.leave(""), Callable(), false, "toll")


func _on_online_joined() -> void:
	_connecting = false
	_play.disabled = false
	_info.text = ""
	_refresh_online()
	if _open and not _started:
		_into_town()


func _on_online_failed(reason: String) -> void:
	_connecting = false
	_peek_t = 20.0
	_play.disabled = false
	_refresh_online()
	if _open:
		_info.text = reason


## Left the server (chose to, or it hung up): back to the title. There's no
## town without it, so the game stops under the menu until Play joins again.
func _on_online_left(reason: String) -> void:
	_connecting = false
	_play.disabled = false
	if not _started:
		_refresh_online()
		return
	_started = false
	_put_screens_away()
	_show(true)
	GamePause.set_paused(get_tree(), true)
	_info.text = reason


## Whatever was up when the server went (the phone, the map, a shop's
## card, the wardrobe, the jail's page), put away: the title's next, and
## one of them closing later would start the town again under it.
func _put_screens_away() -> void:
	var tree := get_tree()
	var phone := Phone.find(tree)
	if phone != null:
		phone.close()
	var map := WorldMap.find(tree)
	if map != null:
		map.close()
	var counters := Counters.find(tree)
	if counters != null and counters.menu.visible:
		counters.menu.close()
	var places := Properties.find(tree)
	if places != null:
		places.close_wardrobe()
	for n in tree.root.get_children():
		if n is JailPanels:
			(n as JailPanels).put_away()


func _refresh_online() -> void:
	if _online != null:
		_online.visible = Online.online() and _started
		_players_button.visible = Online.online() and _started
		_town.visible = not _started


func _welcomed() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(DevMode.SAVE_PATH) == OK and bool(cfg.get_value("welcome", "seen", false))


## The game's HUD (street, hints, minimap, money) is hidden under the menu.
func _set_hud(show: bool) -> void:
	var scene := get_tree().current_scene
	var hud := scene.get_node_or_null("HUD") as CanvasLayer if scene != null else null
	if hud != null:
		hud.visible = show


## The town map (WorldMap), from the pause menu: back to the game, with
## the map open over it.
func _open_map() -> void:
	_resume()
	var map := WorldMap.find(get_tree())
	if map != null:
		map.open()


## Your phone (Phone), from the pause menu: back to the game, with the
## phone out over it.
func _open_phone() -> void:
	_resume()
	var phone := Phone.find(get_tree())
	if phone != null:
		phone.open()


## The character creator, over the town in place of the menu.
func _open_creator() -> void:
	var p := _player()
	var model: HumanoidModel = p.get("model") if p != null else null
	if _creator == null:
		_creator = CharacterCreator.new()
		_creator.closed.connect(_creator_closed)
		_layer.add_child(_creator)
	_menu.visible = false
	_shade.visible = false
	_info.text = ""
	var look := PlayerLook.load_look() if model == null else _look_of(model)
	if p != null and p.get("paint_colour") is Color:
		look["paint"] = p.get("paint_colour")
	_creator.open(look)


func _creator_closed(saved: bool) -> void:
	_menu.visible = true
	_shade.visible = true
	if saved:
		var p := _player()
		if p != null:
			(p.get("model") as HumanoidModel).set_look(PlayerLook.copy(_creator.look))
			p.set("paint_colour", _creator.look.get("paint", p.get("paint_colour")))
	_character.grab_focus.call_deferred()


## The look a person is wearing now, as PlayerLook keeps it.
static func _look_of(model: HumanoidModel) -> Dictionary:
	return {"skin": model.skin, "hair": model.hair, "hair_style": model.hair_style, "height": model.height,
		"build": model.build, "outfit": Outfit.complete(model.outfit)}.merged(model.face_extras)


func _player() -> Node:
	return get_tree().get_first_node_in_group(PlayerController.GROUP)


## Which page is up beside the buttons: "settings", "controls", "keys",
## "credits" or "" (none).
func _settings_page(page: String) -> void:
	_page_card.visible = page != ""
	# Paused, a page is up in the glovebox's place.
	_pause.visible = page == "" and _left != null and not _left.visible
	if FORMS.has(page):
		var form: Array = FORMS[page]
		_form_from.text = str(form[0]).to_upper()
		_form_title.text = str(form[1]).to_upper()
		_form_number.text = str(form[2]).to_upper()
		_form_note.text = str(form[3])
	if page != _page_shown() or page == "":
		_stamp.visible = false
	_game_settings.visible = page == "settings"
	_controls_page.visible = page == "controls"
	_keys.visible = page == "keys"
	_credits.visible = page == "credits"
	_players_page.visible = page == "players"
	if page == "players":
		_players_page.refresh()
		var f := _players_page.first()
		if f != null:
			f.grab_focus.call_deferred()
	if page == "settings":
		_game_settings.refresh()
		_game_settings.first().grab_focus.call_deferred()
	elif page == "controls":
		_controls_list.refresh()
		_controls.refresh()
		_controls.first().grab_focus.call_deferred()
	elif page == "keys":
		_keys.refresh()
		_keys.first().grab_focus.call_deferred()
	_settings.scroll_vertical = 0
	# And again once the focus is in (the scroll follows it there: on
	# Controls, past the list of what everything does).
	_top_of_page.call_deferred()


func _top_of_page() -> void:
	await get_tree().process_frame
	_settings.scroll_vertical = 0


## The page up now ("" for none).
func _page_shown() -> String:
	if _game_settings.visible:
		return "settings"
	if _controls_page.visible or _keys.visible:
		return "controls"
	if _credits.visible:
		return "credits"
	if _players_page.visible:
		return "players"
	return ""


## A page's button: opens it, or closes it if it's the one up.
func _toggle_page(page: String, shown: Control) -> void:
	_info.text = ""
	_settings_page("" if _page_card.visible and shown.visible else page)


func _build_credits() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	var lines := [
		["Trans-Canada Auto", 34, true],
		["%s. Made on Prince Edward Island." % ("Dev build" if BuildInfo.VERSION == "dev" else "Version " + BuildInfo.VERSION), 19, false],
		["Map", 28, true],
		["Map data © OpenStreetMap contributors, under the Open Database License.", 19, false],
		["Elevation, building heights and trees: Natural Resources Canada, HRDEM. Contains information licensed under the Open Government Licence – Canada.", 19, false],
		["Sound and pictures", 28, true],
		["The Pony GT's starter motor: Bryan Gold, from the Sonniss #GameAudioGDC bundle.", 19, false],
		["Bark texture: Poly Haven (polyhaven.com), CC0.", 19, false],
		["Made with the Godot Engine (godotengine.org).", 19, false],
		["The fine print", 28, true],
		["Every business in the game is made up. Any likeness to a real one is a joke, and they know what they did.", 19, false],
	]
	for l: Array in lines:
		var label := HudStyle.menu_heading(str(l[0]), int(l[1])) if bool(l[2]) else HudStyle.menu_label(str(l[0]), int(l[1]))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(560, 0)
		if bool(l[2]) and page.get_child_count() > 0:
			label.custom_minimum_size.y = 44
			label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		page.add_child(label)
	return page


## The version number: seven clicks turn developer mode on (DevMode).
func _version_clicked(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or DevMode.on():
		return
	_version_taps += 1
	if _version_taps >= DevMode.TAPS:
		_version_taps = 0
		ConfirmBox.ask(_layer, "Turn developer mode on?",
			"The tools for making the game: cheats, debug keys, the frame rate overlay. Handy for testing, no fun to play with.",
			"Turn on", "Cancel", func() -> void:
				DevMode.set_on(true)
				_info.text = "Developer mode on. The keys are under Controls; Settings turns it off."
				if _game_settings.visible:
					_game_settings.refresh())


func _build_loading() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 81
	add_child(layer)
	_loading = Control.new()
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color("#161819")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	for i in 2:
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_loading.add_child(art)
		_loading_art.append(art)
	_loading_art[0].texture = load(LOADING_ART[0]) as Texture2D
	_loading_start_ms = Time.get_ticks_msec()
	_loading_order = range(1, LOADING_ART.size())
	_loading_order.shuffle()
	_loading_art[1].modulate.a = 0.0
	# A plate-green band along the bottom for the tip and the spinner, with a
	# paper rule along its top: the brochure's footer (docs/style.md).
	var band := ColorRect.new()
	band.color = LOADING_GREEN
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -LOADING_BAND
	_loading.add_child(band)
	var rule := ColorRect.new()
	rule.color = LOADING_PAPER
	rule.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rule.offset_top = -LOADING_BAND - 4
	rule.offset_bottom = -LOADING_BAND
	_loading.add_child(rule)
	# The tip, bottom left.
	_loading_tip_start = randi() % LOADING_TIPS.size()
	_loading_tip = _loading_text(20, LOADING_PAPER, LOADING_BODY_FONT)
	_loading_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_loading_tip.offset_left = 48
	_loading_tip.offset_right = -420
	_loading_tip.offset_top = -LOADING_BAND + 6
	_loading_tip.offset_bottom = -6
	_loading_tip.text = "TIP: " + _tip(_loading_tip_start)
	_loading.add_child(_loading_tip)
	# What's being built, and a spinner, bottom right.
	_loading_label = _loading_text(30, LOADING_GOLD, LOADING_HEAD_FONT)
	_loading_label.text = "STARTING\u2026"
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loading_label.offset_left = -440
	_loading_label.offset_right = -96
	_loading_label.offset_top = -LOADING_BAND
	_loading_label.offset_bottom = 0
	_loading.add_child(_loading_label)
	_loading_spinner = Control.new()
	_loading_spinner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loading_spinner.offset_left = -78
	_loading_spinner.offset_right = -46
	_loading_spinner.offset_top = -LOADING_BAND * 0.5 - 16.0
	_loading_spinner.offset_bottom = -LOADING_BAND * 0.5 + 16.0
	_loading_spinner.draw.connect(_draw_spinner)
	_loading.add_child(_loading_spinner)


func _loading_text(size: int, colour: Color, face: String) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load(face) as Font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


## A ring with a gap in it, turning, like every loading screen ever.
func _draw_spinner() -> void:
	var c := _loading_spinner.size / 2.0
	var r := minf(c.x, c.y) - 3.0
	var a := _loading_time * TAU * 0.9
	_loading_spinner.draw_arc(c, r, 0.0, TAU, 48, Color(LOADING_PAPER, 0.22), 5.0, true)
	_loading_spinner.draw_arc(c, r, a, a + TAU * 0.7, 40, LOADING_PAPER, 5.0, true)


## Turn the spinner, and every few seconds fade to the next loading picture
## and tip.
func _animate_loading() -> void:
	# Wall-clock time, not frame delta: building the town makes for long
	# frames, and the engine clamps delta on those.
	_loading_time = (Time.get_ticks_msec() - _loading_start_ms) / 1000.0
	_loading_spinner.queue_redraw()
	var slot := 0
	var into := _loading_time
	if _loading_time >= LOADING_FIRST:
		slot = 1 + int((_loading_time - LOADING_FIRST) / LOADING_HOLD)
		into = fmod(_loading_time - LOADING_FIRST, LOADING_HOLD)
	var bottom := _loading_art[0]
	var top := _loading_art[1]
	if slot != _loading_index:
		_loading_index = slot
		# The picture that was showing goes underneath; the next fades in over it.
		bottom.texture = top.texture if top.modulate.a > 0.5 else bottom.texture
		top.texture = load(LOADING_ART[_loading_order[(slot - 1) % _loading_order.size()]]) as Texture2D
		top.modulate.a = 0.0
		_loading_tip.text = "TIP: " + _tip(_loading_tip_start + slot)
	if slot > 0:
		top.modulate.a = clampf(into / LOADING_FADE, 0.0, 1.0)


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 80
	add_child(_layer)
	_shade = ColorRect.new()
	# Paused, the town under the glovebox, dimmed; on the title it shows
	# as it is (the colour's set in _show).
	_shade.color = Color(HudStyle.INK, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_shade)
	# On the title, the town a shade darker down the left, where the guide
	# lies: one gradient, not a dimmed screen.
	var grad := Gradient.new()
	grad.set_color(0, Color(HudStyle.INK, 0.5))
	grad.set_color(1, Color(HudStyle.INK, 0.0))
	var fall := GradientTexture2D.new()
	fall.gradient = grad
	fall.width = 256
	fall.height = 4
	_fade = TextureRect.new()
	_fade.texture = fall
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.anchor_bottom = 1.0
	_fade.anchor_right = 0.6
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.theme = HudStyle.menu_theme()
	_layer.add_child(margin)
	_menu = margin
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	margin.add_child(row)
	_row = row
	# The title: the plate, and the visitor guide lying under it.
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", -26)
	row.add_child(_left)
	var art := TextureRect.new()
	art.texture = load(TITLE_ART) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	art.custom_minimum_size = Vector2(420, 228)
	art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	art.z_index = 1
	_left.add_child(art)
	_left.add_child(_build_guide())
	# Paused: the glovebox, and what it says at the top.
	_pause = Control.new()
	_pause.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_pause)
	var paused := HudStyle.label(72, true)
	paused.text = "PAUSED"
	_pause.add_child(paused)
	_where = HudStyle.label(22)
	_where.position = Vector2(2, 84)
	_pause.add_child(_where)
	_glovebox = Glovebox.new()
	_pause.add_child(_glovebox)
	_pause.resized.connect(_fit_glovebox)
	# The pages are a form from the province, beside the guide (or, paused,
	# in the glovebox's place).
	_page_card = PanelContainer.new()
	_page_card.add_theme_stylebox_override("panel", HudStyle.form_card(30))
	_page_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_card.theme = HudStyle.form_theme()
	_page_card.visible = false
	row.add_child(_page_card)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 14)
	_page_card.add_child(sheet)
	sheet.add_child(_build_form_head())
	_settings = ScrollContainer.new()
	_settings.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.follow_focus = true
	sheet.add_child(_settings)
	var pages := MarginContainer.new()
	pages.add_theme_constant_override("margin_right", 14) # room for the scroll bar
	_settings.add_child(pages)
	_game_settings = GameSettingsPanel.new()
	_game_settings.visible = false
	pages.add_child(_game_settings)
	_controls_page = VBoxContainer.new()
	_controls_page.add_theme_constant_override("separation", 18)
	_controls_page.visible = false
	pages.add_child(_controls_page)
	_controls_list = ControlsList.new()
	_controls_page.add_child(_controls_list)
	_controls = AimSettingsPanel.new()
	_controls.keys_requested.connect(func() -> void: _settings_page("keys"))
	_controls_page.add_child(_controls)
	_credits = _build_credits()
	_credits.visible = false
	pages.add_child(_credits)
	_players_page = OnlinePlayers.new(true)
	_players_page.visible = false
	_players_page.found.connect(_resume)
	pages.add_child(_players_page)
	_keys = KeyBindsPanel.new()
	_keys.visible = false
	_keys.closed.connect(func() -> void:
		_settings_page("controls")
		_controls.first().grab_focus.call_deferred())
	pages.add_child(_keys)
	# A change saved on the form gets the stamp.
	_stamp_on_change(_game_settings)
	_game_settings.saved.connect(_stamp_it)
	_stamp_on_change(_controls)
	# What there is to pick: [what it's for, name, in the guide, on the tag].
	_play = _button("play", "Play", "Into town", "Shut the glovebox")
	_alone = _button("alone", "Play alone", "No server (developer)", "")
	_map = _button("map", "Map", "", "")
	_phone = _button("phone", "Phone", "", "")
	_players_button = _button("players", "Players", "", "Who's in town")
	_players_button.visible = false
	_character = _button("character", "Character", "Who you are", "Your papers")
	_page_buttons["settings"] = _button("settings", "Settings", "Graphics, sound, the seat", "Graphics, sound")
	_page_buttons["controls"] = _button("controls", "Controls", "Keys and pad", "Keys and pad")
	_page_buttons["credits"] = _button("credits", "Credits", "Who made it", "")
	_page_buttons["players"] = _players_button
	_online = _button("leave", OnlineLines.LEAVE_ONLINE, "", "Back to the title")
	_online.visible = false
	_play.pressed.connect(_play_pressed)
	_alone.pressed.connect(_alone_pressed)
	_map.pressed.connect(_open_map)
	_phone.pressed.connect(_open_phone)
	_players_button.pressed.connect(func() -> void: _toggle_page("players", _players_page))
	_character.pressed.connect(_open_creator)
	_page_buttons["settings"].pressed.connect(func() -> void: _toggle_page("settings", _game_settings))
	_page_buttons["controls"].pressed.connect(func() -> void: _toggle_page("controls", _controls_page))
	_page_buttons["credits"].pressed.connect(func() -> void: _toggle_page("credits", _credits))
	_online.pressed.connect(_online_pressed)
	if not OS.has_feature("web"):
		_button("quit", "Quit", "Close the game", "Close the game").pressed.connect(func() -> void:
			ConfirmBox.ask(_layer, "Quit the game?", "The bridge only charges on the way off.", "Quit", "Stay",
				get_tree().quit, Callable(), false, "toll"))
	# Which build this is, small in the bottom-right corner: the plate's
	# renewal sticker.
	var version := HudStyle.label(17, true, HudStyle.INK, false)
	version.text = BuildInfo.label()
	var sticker := HudStyle.keycap()
	sticker.content_margin_left = 10
	sticker.content_margin_right = 10
	sticker.content_margin_top = 2
	sticker.content_margin_bottom = 1
	version.add_theme_stylebox_override("normal", sticker)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.mouse_filter = Control.MOUSE_FILTER_STOP
	version.gui_input.connect(_version_clicked)
	_layer.add_child(version)
	# A newer build on playtca.ca: a second sticker above this one (UpdateCheck).
	UpdateCheck.attach(_layer, version)


## The Sand Bar Visitor Guide: its green cover band, "What's inside", the
## list (the MenuItems, on the title), and at its foot how the town is.
func _build_guide() -> Control:
	var guide := PanelContainer.new()
	var paper := HudStyle.paper_card(0)
	paper.bg_color = Color("#f8f4ea")
	paper.border_width_left = 0
	paper.border_width_top = 0
	paper.border_width_right = 0
	paper.border_width_bottom = 0
	paper.set_corner_radius_all(1)
	guide.add_theme_stylebox_override("panel", paper)
	guide.custom_minimum_size = Vector2(560, 0)
	guide.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	guide.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	guide.rotation = deg_to_rad(-1.2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	guide.add_child(col)
	var band := PanelContainer.new()
	var green := HudStyle.sign_panel(0)
	green.set_corner_radius_all(0)
	green.shadow_size = 0
	green.content_margin_left = 28
	green.content_margin_right = 28
	green.content_margin_top = 40
	green.content_margin_bottom = 14
	band.add_theme_stylebox_override("panel", green)
	col.add_child(band)
	var head := HBoxContainer.new()
	band.add_child(head)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -6)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(HudStyle.label(48, true, HudStyle.PAPER, false))
	(names.get_child(0) as Label).text = "SAND BAR VISITOR GUIDE"
	var area := HudStyle.label(18, false, HudStyle.SEA_GLASS, false)
	area.text = "Charlatown and area"
	names.add_child(area)
	var inner := MarginContainer.new()
	for side in ["left", "right"]:
		inner.add_theme_constant_override("margin_" + side, 28)
	inner.add_theme_constant_override("margin_top", 16)
	inner.add_theme_constant_override("margin_bottom", 18)
	col.add_child(inner)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	inner.add_child(body)
	body.add_child(HudStyle.menu_heading("WHAT'S INSIDE", 28))
	var rule := ColorRect.new()
	rule.color = HudStyle.PLATE
	rule.custom_minimum_size = Vector2(0, 3)
	body.add_child(rule)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	body.add_child(gap)
	_guide_list = VBoxContainer.new()
	_guide_list.add_theme_constant_override("separation", 4)
	body.add_child(_guide_list)
	var foot := ColorRect.new()
	foot.color = Color(HudStyle.INK, 0.15)
	foot.custom_minimum_size = Vector2(0, 2)
	body.add_child(foot)
	_town = HudStyle.menu_label("", 17, HudStyle.INK_DIM)
	_town.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_town.custom_minimum_size = Vector2(0, 34)
	_town.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	body.add_child(_town)
	_info = HudStyle.menu_label("", 17, HudStyle.CLAY)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_info)
	return guide


## The top of the form: who it's from, what it is, its number; and the
## stamp that lands on it when a change is saved.
func _build_form_head() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	box.add_child(head)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", -4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(left)
	_form_from = HudStyle.menu_label("", 16, HudStyle.INK_DIM, true)
	left.add_child(_form_from)
	_form_title = HudStyle.menu_label("", 58, HudStyle.INK)
	_form_title.add_theme_font_override("font", HudStyle.heading_font())
	left.add_child(_form_title)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", -2)
	head.add_child(right)
	_form_number = HudStyle.menu_label("", 28, HudStyle.INK)
	_form_number.add_theme_font_override("font", HudStyle.heading_font())
	_form_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_form_number)
	_form_note = HudStyle.menu_label("", 15, HudStyle.INK_DIM)
	_form_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_form_note)
	var hold := Control.new()
	head.add_child(hold)
	_stamp = Label.new()
	_stamp.text = "SAVED"
	_stamp.add_theme_font_override("font", HudStyle.stamp_font())
	_stamp.add_theme_font_size_override("font_size", 34)
	_stamp.add_theme_color_override("font_color", Color(HudStyle.CLAY, 0.85))
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(HudStyle.CLAY, 0.85)
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(7)
	ring.content_margin_left = 14
	ring.content_margin_right = 14
	ring.content_margin_top = 0
	ring.content_margin_bottom = 0
	_stamp.add_theme_stylebox_override("normal", ring)
	_stamp.position = Vector2(-330, 36)
	_stamp.rotation = deg_to_rad(-8.0)
	_stamp.visible = false
	hold.add_child(_stamp)
	var rule := ColorRect.new()
	rule.color = HudStyle.INK
	rule.custom_minimum_size = Vector2(0, 3)
	box.add_child(rule)
	return box


## The stamp lands when something on this page is changed (a box ticked,
## a slider moved), not when it's only looked at.
func _stamp_on_change(page: Node) -> void:
	for c in page.get_children():
		if c is HSlider:
			(c as HSlider).value_changed.connect(func(_v: float) -> void: _stamp_it())
		elif c is Button and not (c as Button).has_meta("no_stamp"):
			(c as Button).pressed.connect(_stamp_it)
		elif c is LineEdit:
			(c as LineEdit).text_submitted.connect(func(_t: String) -> void: _stamp_it())
		_stamp_on_change(c)


func _stamp_it() -> void:
	if _stamp.visible:
		return
	_stamp.visible = true
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.scale = Vector2(1.5, 1.5)
	_stamp.modulate.a = 0.0
	var tw := _stamp.create_tween().set_parallel()
	tw.tween_property(_stamp, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_property(_stamp, "modulate:a", 1.0, 0.08)


## The registration for the car you're in, or were last in ({} if none).
func _permit() -> Dictionary:
	var p := _player()
	var car: Car = p.get("vehicle") if p != null and p.get("vehicle") is Car else null
	if car == null and _last_car != null:
		car = _last_car.get_ref() as Car
	if car == null or not CarModels.MODELS.has(car.model_id):
		return {}
	var m := CarModels.get_model(car.model_id)
	return {"plate": car.plate, "year": int(m.get("year", 0)), "make": str(m["brand"]),
		"model": str(m["model"]), "colour": colour_code(car.paint),
		"kg": roundi(float((m.get("real", {}) as Dictionary).get("kg", 0.0)))}


## A colour as the province's printer writes it: "BLU", "RED", "WHT".
static func colour_code(c: Color) -> String:
	if c.s < 0.2:
		return "WHT" if c.v > 0.8 else ("BLK" if c.v < 0.22 else "SIL")
	var h := c.h
	if h < 0.04 or h > 0.93:
		return "RED" if c.v > 0.3 else "MAR"
	if h < 0.11:
		return "ORG" if c.v > 0.6 else "BRN"
	if h < 0.18:
		return "YEL" if c.v > 0.55 else "BRN"
	if h < 0.45:
		return "GRN"
	if h < 0.72:
		return "BLU"
	return "PUR"


## The glovebox under "PAUSED", as big as there's room for.
func _fit_glovebox() -> void:
	_glovebox.fit(_pause.size - Vector2(0, 120))
	_glovebox.position.y += 120.0


## The title or the pause menu: the guide with its list, or the glovebox
## with the tags on what's in it. The same buttons move between the two.
func _lay_out(title: bool) -> void:
	_left.visible = title
	_pause.visible = not title
	_fade.visible = title
	_shade.color = Color(HudStyle.INK, 0.0 if title else 0.55)
	_row.alignment = BoxContainer.ALIGNMENT_BEGIN if title else BoxContainer.ALIGNMENT_CENTER
	_page_card.custom_minimum_size = Vector2(680, 0)
	if title:
		var i := 0
		for kind: String in GUIDE:
			var item: MenuItem = _items.get(kind)
			if item == null:
				continue
			if item.get_parent() != _guide_list:
				if item.get_parent() != null:
					item.get_parent().remove_child(item)
				_guide_list.add_child(item)
			item.mode = "guide"
			_guide_list.move_child(item, i)
			i += 1
		return
	for kind: String in _items:
		if kind == "play":
			continue
		if Glovebox.TAGS.has(kind):
			_glovebox.hold(kind, _items[kind])
		else:
			(_items[kind] as MenuItem).visible = false
	_glovebox.hold("resume", _items["play"])
	var net := OnlineState.net()
	_glovebox.owner_name = str(net.my_name) if net != null else ""
	_glovebox.permit = _permit()
	var pl := _player()
	var model: Variant = pl.get("model") if pl != null else null
	_glovebox.look = _look_of(model) if model is HumanoidModel else PlayerLook.load_look()
	_glovebox.queue_redraw()
	var scene := get_tree().current_scene
	var hud := scene.get_node_or_null("HUD") if scene != null else null
	var street := str(hud.get("_street_name")) if hud != null else ""
	var p := _player()
	var driving := p != null and p.get("vehicle") != null
	if street == "":
		_where.text = ""
	else:
		_where.text = ("Pulled over on %s." if driving else "Stopped on %s.") % street


## One thing to pick (MenuItem): what it's for (`kind`, its place in the
## guide's list and the glovebox), its name, what the guide says it is,
## and what its tag in the glovebox says.
func _button(kind: String, text: String, desc: String, sub: String) -> MenuItem:
	var b := MenuItem.new(text, desc, sub)
	_items[kind] = b
	_guide_list.add_child(b)
	return b
