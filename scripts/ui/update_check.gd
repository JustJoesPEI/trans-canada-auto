class_name UpdateCheck
extends Node
## Keeps the game up to date with as little fuss as the itch app: on the
## title screen, once, it asks playtca.ca's version.json (tools/build_site.sh
## writes it after every build on main). If that names a newer version, it
## fetches it in the background, without asking: a patch from this version
## when the build made one (tools/make_patch.py: only what changed, a few
## MB, applied with the zstd.exe beside the game), or else the whole zip
## from the build's GitHub Release. Either way the new files are made
## beside the game on their own thread, so nothing stutters, and checked
## against the build's own fingerprints (SHA-256) before anything's swapped. Then it starts a small batch file, out of sight, that
## waits for the game to close and copies the new files over the old: the
## next time the player opens the game, it's the new one. Meanwhile a sticker
## over the version in the corner says it's ready, and offers to restart
## onto it now.
##
## Nothing is said while it downloads, or if anything goes wrong (no
## internet, the page down, a folder it can't write to): it tries again the
## next time the game starts.
##
## Not from the editor or a copy of the repository ("dev"), not on the web,
## and not where the itch app installed it (a ".itch" folder beside the
## game): the itch app updates those itself, and swapping files under it
## would confuse it. Where it can't update in place (not Windows, a folder
## it can't write to) the sticker offers the page instead.
##
## docs/website.md, "Downloads and updates".

const VERSION_URL := "https://playtca.ca/version.json"
const PAGE_URL := "https://playtca.ca/#install"
## Where the new files are unpacked, beside the game, until the swap.
const STAGING := ".update"
const SWAP_SCRIPT := "update.bat"
## Left beside the game by "Restart now": the swap starts the game again.
const RELAUNCH_FLAG := "update.relaunch"
## Lists the files the new version doesn't have, for the swap to delete.
const GONE_LIST := "update.gone"
const ZSTD := "zstd.exe"
const CHECK_TIMEOUT := 8.0

var _corner: Control
var _layer: Node
var _sticker: Button
var _http: HTTPRequest
var _latest := ""
var _zip_url := ""
var _patch_url := ""
var _zip_path := ""
var _patching := false
var _unpacking: Thread
var _unpack_result := ""
var _ready_to_swap := false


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
	# No screen: the online server, and the tools and checks (which run the
	# stamped build in CI, where a request out would only get in the way).
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		return false
	# Installed by the itch app: it keeps its own receipt here and updates
	# the game before it starts.
	return not DirAccess.dir_exists_absolute(game_dir().path_join(".itch"))


## Whether the game can swap its own files here: on Windows, in a folder it
## can write to (not Program Files).
static func can_update_here() -> bool:
	if not OS.has_feature("windows"):
		return false
	var probe := game_dir().path_join(".update_probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _ready() -> void:
	set_process(false)
	if not should_check():
		return
	_zip_path = ProjectSettings.globalize_path("user://update.zip")
	# What a swap that didn't finish left behind (the game was opened again
	# while it copied, or the computer went off): start clean.
	if FileAccess.file_exists(_zip_path):
		DirAccess.remove_absolute(_zip_path)
	_http = HTTPRequest.new()
	_http.use_threads = true # the TLS handshake off the game's thread
	_http.timeout = CHECK_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_version)
	if _http.request(VERSION_URL) != OK:
		_http.queue_free()


func _on_version(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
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
	var patches: Variant = (info as Dictionary).get("patches", {})
	if patches is Dictionary:
		_patch_url = str((patches as Dictionary).get(BuildInfo.VERSION, ""))
	if _zip_url == "" or not can_update_here():
		_show_sticker("v%s is out" % _latest, _offer_page)
		return
	# The patch if there's one from this version (and the zstd that applies
	# it), or the whole thing.
	_download(_patch_url != "" and FileAccess.file_exists(game_dir().path_join(ZSTD)))


## Fetched quietly, on its own thread, while the player gets on with it.
func _download(patch: bool) -> void:
	_patching = patch
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_file = _zip_path
	_http.download_chunk_size = 1 << 20
	add_child(_http)
	_http.request_completed.connect(_on_zip)
	if _http.request(_patch_url if patch else _zip_url) != OK:
		_give_up()


func _on_zip(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_give_up()
		return
	_unpacking = Thread.new()
	var patch := _patching
	_unpacking.start(func() -> void:
		if patch:
			_unpack_result = apply_patch(_zip_path, game_dir(), game_dir().path_join(STAGING))
		else:
			_unpack_result = unpack(_zip_path, game_dir().path_join(STAGING)))
	set_process(true)


func _process(_delta: float) -> void:
	if _unpacking == null or _unpacking.is_alive():
		return
	_unpacking.wait_to_finish()
	_unpacking = null
	set_process(false)
	DirAccess.remove_absolute(_zip_path)
	if _unpack_result != "" and _patching:
		# The patch didn't take (this copy wasn't quite the one it was made
		# from, say): the whole thing instead, still quietly.
		_give_up()
		_download(false)
		return
	if _unpack_result != "" or not _start_swap():
		_give_up()
		return
	_ready_to_swap = true
	_show_sticker("v%s ready" % _latest, _offer_restart)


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


## Makes the new version's changed files in `staging` from a patch zip
## (tools/make_patch.py) and the game's own files in `dir`. "" when it
## worked, or what went wrong. Every file made is checked against the
## build's SHA-256 before it counts; the files the new version drops are
## listed in GONE_LIST for the swap.
static func apply_patch(patch_zip: String, dir: String, staging: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(patch_zip) != OK:
		return "The patch wasn't a zip."
	var manifest: Variant = JSON.parse_string(reader.read_file("patch.json").get_string_from_utf8())
	if not manifest is Dictionary or str((manifest as Dictionary).get("from", "")) != BuildInfo.VERSION:
		reader.close()
		return "The patch wasn't for this version."
	_remove_tree(staging)
	DirAccess.make_dir_recursive_absolute(staging)
	var m := manifest as Dictionary
	for entry: Dictionary in m.get("whole", []):
		var name := str(entry.get("name", ""))
		var out_path := staging.path_join(name)
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		var out := FileAccess.open(out_path, FileAccess.WRITE)
		if out == null:
			reader.close()
			return "Couldn't write the new files."
		out.store_buffer(reader.read_file("whole/" + name))
		out.close()
		if FileAccess.get_sha256(out_path) != str(entry.get("sha256", "")):
			reader.close()
			return "A new file didn't come out right."
	var zstd := dir.path_join(ZSTD)
	for entry: Dictionary in m.get("patched", []):
		var name := str(entry.get("name", ""))
		var diff := staging.path_join(name + ".zst")
		var out_path := staging.path_join(name)
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		var f := FileAccess.open(diff, FileAccess.WRITE)
		if f == null:
			reader.close()
			return "Couldn't write the patch."
		f.store_buffer(reader.read_file("patched/" + name + ".zst"))
		f.close()
		# zstd rebuilds the new file from the old one and the difference
		# (--long=31 allows the game's whole exe as the reference).
		var code := OS.execute(zstd, ["-d", "-q", "-f", "--long=31",
			"--patch-from=" + dir.path_join(name), diff, "-o", out_path])
		DirAccess.remove_absolute(diff)
		if code != 0 or FileAccess.get_sha256(out_path) != str(entry.get("sha256", "")):
			reader.close()
			return "The patch didn't fit this copy."
	reader.close()
	var gone: Array = m.get("gone", [])
	var list := dir.path_join(GONE_LIST)
	if gone.is_empty():
		DirAccess.remove_absolute(list)
	else:
		var g := FileAccess.open(list, FileAccess.WRITE)
		if g != null:
			for name: String in gone:
				g.store_string(name.replace("/", "\\") + "\r\n")
			g.close()
	return ""


## Starts the batch file now: it waits, out of sight, for this game to
## close (however it closes), then swaps the new files in.
func _start_swap() -> bool:
	var dir := game_dir()
	DirAccess.remove_absolute(dir.path_join(RELAUNCH_FLAG))
	var bat := dir.path_join(SWAP_SCRIPT)
	var f := FileAccess.open(bat, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(swap_script(OS.get_process_id(), OS.get_executable_path().get_file()))
	f.close()
	# No console window (open_console false): it runs out of sight.
	return OS.create_process("cmd.exe", ["/c", bat.replace("/", "\\")], false) > 0


## The swap, as a Windows batch file (CRLF line ends): wait for the game to
## close, copy the new files over (twice, in case Windows was slow letting
## go of the old ones), tidy up, and start the game again only if the player
## asked to ("Restart now" leaves RELAUNCH_FLAG).
static func swap_script(pid: int, exe: String) -> String:
	var lines := [
		"@echo off",
		"cd /d \"%~dp0\"",
		":wait",
		"tasklist /FI \"PID eq %d\" 2>nul | find \" %d \" >nul && (timeout /t 2 /nobreak >nul & goto wait)" % [pid, pid],
		"xcopy /E /Y /Q /I \"%s\\*\" \".\\\" >nul" % STAGING,
		"if errorlevel 1 (timeout /t 3 /nobreak >nul & xcopy /E /Y /Q /I \"%s\\*\" \".\\\" >nul)" % STAGING,
		"rmdir /S /Q \"%s\"" % STAGING,
		"if exist \"%s\" (for /f \"usebackq delims=\" %%%%f in (\"%s\") do del /q \"%%%%f\" 2>nul)" % [GONE_LIST, GONE_LIST],
		"if exist \"%s\" del \"%s\"" % [GONE_LIST, GONE_LIST],
		"if exist \"%s\" (del \"%s\" & start \"\" \"%s\")" % [RELAUNCH_FLAG, RELAUNCH_FLAG, exe],
		"(goto) 2>nul & del \"%~f0\"",
	]
	return "\r\n".join(lines) + "\r\n"


## Something went wrong: tidy up and say nothing. Next time, again.
func _give_up() -> void:
	set_process(false)
	_remove_tree(game_dir().path_join(STAGING))
	if FileAccess.file_exists(_zip_path):
		DirAccess.remove_absolute(_zip_path)


func _offer_restart() -> void:
	ConfirmBox.ask(_layer, "Version %s is ready" % _latest,
		"It goes in when you quit, and you're on it next time. Or now: the game closes and opens again on it. Your saves stay put.",
		"Restart now", "Later", _restart)


func _restart() -> void:
	if not _ready_to_swap:
		return
	var f := FileAccess.open(game_dir().path_join(RELAUNCH_FLAG), FileAccess.WRITE)
	if f != null:
		f.store_string(_latest)
		f.close()
	get_tree().quit()


func _offer_page() -> void:
	ConfirmBox.ask(_layer, "Version %s is out" % _latest,
		"You're on %s. The new one's on playtca.ca, same as last time." % BuildInfo.VERSION,
		"Open the page", "Later", func() -> void: OS.shell_open(PAGE_URL))


func _show_sticker(text: String, on_press: Callable) -> void:
	_sticker = Button.new()
	_sticker.name = "UpdateSticker"
	_sticker.text = text
	_sticker.tooltip_text = "A newer version of the game"
	_sticker.focus_mode = Control.FOCUS_ALL
	var sb := HudStyle.keycap()
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 1
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_sticker.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_disabled_color"]:
		_sticker.add_theme_color_override(c, HudStyle.INK)
	if _corner != null:
		_sticker.add_theme_font_override("font", _corner.get_theme_font("font"))
	_sticker.add_theme_font_size_override("font_size", 17)
	_sticker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_sticker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sticker.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(_sticker)
	_place_sticker.call_deferred()
	_sticker.pressed.connect(on_press)


## Just above the version sticker, right edges lined up.
func _place_sticker() -> void:
	if _sticker == null or _corner == null:
		return
	_sticker.offset_bottom = _corner.offset_top - 6
	_sticker.offset_top = _sticker.offset_bottom - _sticker.get_combined_minimum_size().y


func _exit_tree() -> void:
	if _unpacking != null:
		_unpacking.wait_to_finish()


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
