extends Node
## The dedicated server's scene (scenes/net/server.tscn): no town, no
## drawing, just Online listening (docs/online.md). Run it with
## tools/run_server.sh, or an exported server build with `--headless`.
##
##   -- --server [--port=24680] [--players=16]


func _ready() -> void:
	var port := Online.PORT
	var players := Online.MAX_PLAYERS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--players="):
			players = clampi(int(a.trim_prefix("--players=")), 1, 64)
	# A server needs no more than its sends a second; it sleeps between.
	Engine.max_fps = 60
	var err := Online.host(port, players)
	if err != OK:
		push_error("ONLINE couldn't listen on UDP %d (%s)" % [port, error_string(err)])
		get_tree().quit(1)
