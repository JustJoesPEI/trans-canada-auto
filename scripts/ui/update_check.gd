class_name UpdateCheck
extends Node
## Is there a newer build than this one? On the title screen, once: asks
## playtca.ca's version.json (tools/build_site.sh writes it after every build
## on main) and, if it names a newer version, puts a second sticker over the
## version in the corner. Pressed, it offers to update: the zip is fetched
## from the build's GitHub Release, unpacked next to the game, and a small
## batch file swaps it in once the game has closed and starts it again.
##
## Not from the editor or a copy of the repository ("dev"), not on the web,
## and not where the itch app installed it (a ".itch" folder beside the
## game): the itch app updates those itself, and swapping files under it
## would confuse it. Anywhere the update can't be done in the game (not on
## Windows, a folder it can't write to, the download going wrong) the
## button opens the page instead.
##
## docs/website.md, "Updates".

const VERSION_URL := "https://playtca.ca/version.json"
const PAGE_URL := "https://playtca.ca/#install"
## Where the new files are unpacked, beside the game, until the swap.
const STAGING := ".update"
const SWAP_SCRIPT := "update.bat"
const CHECK_TIMEOUT := 8.0

var _corner: Control
var _layer: Node
var _sticker: Button
var _http: HTTPRequest
var _latest := ""
var _zip_url := ""
var _zip_path := ""
var _busy := false


## Starts the check for the title menu: `corner` is the version sticker the
## new one sits above, `layer` where the boxes go.
static func attach(layer: Node, corner: Control) -> UpdateCheck:
	var u := UpdateCheck.new()
	u.name = "UpdateCheck"
	u._layer = layer
	u._corner = corner
	layer.add_child(u)
	return u


## This build's number (0.1.N), or -1 for "dev" or anything unreadable.
static func build_number(version: String) -> int:
	var parts := version.strip_edges().split(".")
	if parts.size() != 3 or not parts[2].is_valid_int():
		return -1
	return parts[2].to_int()


## Whether `latest` is newer than `current` (both "0.1.N").
static func is_newer(latest: String, current: String) -> bool:
	var a := build_number(latest)
	var b := build_number(current)
	return a > 0 and b > 0 and a > b


## The folder the game runs from.
static func game_dir() -> String:
	return OS.get_executable_path().get_base_dir()


## Whether this copy is one to check at all.
static func should_check() -> bool:
	if BuildInfo.VERSION == "dev" or OS.has_feature("web") or OS.has_feature("editor"):
		return false
	# Installed by the itch app: it keeps its own receipt here and updates
	# the game before it starts.
	return not DirAccess.dir_exists_absolute(game_dir().path_join(".itch"))


func _ready() -> void:
	set_process(false)
	if not should_check():
		return
	_tidy_last_update()
	_http = HTTPRequest.new()
	_http.timeout = CHECK_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_version)
	if _http.request(VERSION_URL) != OK:
		_http.queue_free()


## A finished update leaves its zip in user://; a failed one its staging
## folder. Neither is any use now.
func _tidy_last_update() -> void:
	var zip := ProjectSettings.globalize_path("user://update.zip")
	if FileAccess.file_exists(zip):
		DirAccess.remove_absolute(zip)


func _on_version(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return # No internet, or the page is down: say nothing.
	var info: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not info is Dictionary:
		return
	var latest := str((info as Dictionary).get("version", ""))
	if not is_newer(latest, BuildInfo.VERSION):
		return
	_latest = latest
	_zip_url = str((info as Dictionary).get("windows_zip", ""))
	_show_sticker()


func _show_sticker() -> void:
	_sticker = Button.new()
	_sticker.name = "UpdateSticker"
	_sticker.text = "v%s is out" % _latest
	_sticker.tooltip_text = "A newer version of the game"
	_sticker.focus_mode = Control.FOCUS_ALL
	var sb := HudStyle.keycap()
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 1
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_sticker.add_theme_stylebox_override(state, sb)
	_sticker.add_theme_color_override("font_color", HudStyle.INK)
	_sticker.add_theme_color_override("font_hover_color", HudStyle.INK)
	_sticker.add_theme_color_override("font_focus_color", HudStyle.INK)
	_sticker.add_theme_color_override("font_pressed_color", HudStyle.INK)
	_sticker.add_theme_color_override("font_disabled_color", HudStyle.INK)
	_sticker.add_theme_font_override("font", _corner.get_theme_font("font"))
	_sticker.add_theme_font_size_override("font_size", 17)
	_sticker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_sticker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sticker.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(_sticker)
	_place_sticker.call_deferred()
	_sticker.pressed.connect(_offer)


## Just above the version sticker, right edges lined up.
func _place_sticker() -> void:
	if _sticker == null or _corner == null:
		return
	_sticker.offset_bottom = _corner.offset_top - 6
	_sticker.offset_top = _sticker.offset_bottom - _sticker.get_combined_minimum_size().y


func _can_update_here() -> bool:
	if not OS.has_feature("windows") or _zip_url == "":
		return false
	# The game's own folder has to take new files (not Program Files).
	var probe := game_dir().path_join(".update_probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _offer() -> void:
	if _busy:
		return
	if not _can_update_here():
		ConfirmBox.ask(_layer, "Version %s is out" % _latest,
			"You're on %s. The new one's on playtca.ca, same as last time." % BuildInfo.VERSION,
			"Open the page", "Later", func() -> void: OS.shell_open(PAGE_URL))
		return
	ConfirmBox.ask(_layer, "Version %s is out" % _latest,
		"You're on %s. It downloads here, then the game closes and opens again on the new one. Your saves stay put." % BuildInfo.VERSION,
		"Update", "Later", _download)


func _download() -> void:
	_busy = true
	_sticker.disabled = true
	_sticker.text = "Downloading"
	_zip_path = ProjectSettings.globalize_path("user://update.zip")
	_http = HTTPRequest.new()
	_http.download_file = _zip_path
	_http.download_chunk_size = 1 << 20
	add_child(_http)
	_http.request_completed.connect(_on_zip)
	if _http.request(_zip_url) != OK:
		_failed("The download wouldn't start.")
		return
	set_process(true)


func _process(_delta: float) -> void:
	if not _busy or _http == null or _sticker == null:
		return
	var total := _http.get_body_size()
	if total > 0:
		_sticker.text = "Downloading %d%%" % int(100.0 * _http.get_downloaded_bytes() / total)


func _on_zip(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	set_process(false)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_failed("The download didn't finish.")
		return
	_sticker.text = "Unpacking"
	# A frame to show it before the unpacking holds things up.
	await get_tree().process_frame
	var err := unpack(_zip_path, game_dir().path_join(STAGING))
	if err != "":
		_failed(err)
		return
	if not _start_swap():
		_failed("Windows wouldn't start the swap.")
		return
	_sticker.text = "Restarting"
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()


## Unpacks `zip` into `into` (emptied first). "" when it worked, or what
## went wrong. The zip must hold the game's exe, or it isn't this game.
static func unpack(zip: String, into: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return "The download wasn't a zip."
	var files := reader.get_files()
	var exe := OS.get_executable_path().get_file()
	if exe == "" or not exe.ends_with(".exe"):
		exe = "TransCanadaAuto.exe"
	if not files.has(exe):
		reader.close()
		return "The download didn't have the game in it."
	_remove_tree(into)
	DirAccess.make_dir_recursive_absolute(into)
	for name in files:
		if name.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(into.path_join(name))
			continue
		DirAccess.make_dir_recursive_absolute(into.path_join(name).get_base_dir())
		var out := FileAccess.open(into.path_join(name), FileAccess.WRITE)
		if out == null:
			reader.close()
			return "Couldn't write the new files."
		out.store_buffer(reader.read_file(name))
		out.close()
	reader.close()
	return ""


## The batch file that waits for this game to close, copies the new files
## over the old, tidies up and starts the game again. It runs from the
## game's folder, with no window.
func _start_swap() -> bool:
	var dir := game_dir()
	var exe := OS.get_executable_path().get_file()
	var pid := OS.get_process_id()
	var bat := dir.path_join(SWAP_SCRIPT)
	var f := FileAccess.open(bat, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(swap_script(pid, exe))
	f.close()
	# No console window (open_console false): it runs out of sight.
	return OS.create_process("cmd.exe", ["/c", bat.replace("/", "\\")], false) > 0


## The swap, as a Windows batch file (CRLF line ends).
static func swap_script(pid: int, exe: String) -> String:
	var lines := [
		"@echo off",
		"cd /d \"%~dp0\"",
		":wait",
		"tasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
		"xcopy /E /Y /Q /I \"%s\\*\" \".\\\" >nul" % STAGING,
		"if errorlevel 1 (timeout /t 2 /nobreak >nul & xcopy /E /Y /Q /I \"%s\\*\" \".\\\" >nul)" % STAGING,
		"rmdir /S /Q \"%s\"" % STAGING,
		"start \"\" \"%s\"" % exe,
		"(goto) 2>nul & del \"%~f0\"",
	]
	return "\r\n".join(lines) + "\r\n"


func _failed(why: String) -> void:
	_busy = false
	set_process(false)
	_remove_tree(game_dir().path_join(STAGING))
	if FileAccess.file_exists(_zip_path):
		DirAccess.remove_absolute(_zip_path)
	if _sticker != null:
		_sticker.disabled = false
		_sticker.text = "v%s is out" % _latest
	ConfirmBox.ask(_layer, "The update didn't work",
		"%s The page has the new version as a zip, same as the first time." % why,
		"Open the page", "Later", func() -> void: OS.shell_open(PAGE_URL))


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for sub in d.get_directories():
		_remove_tree(path.path_join(sub))
	for file in d.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
