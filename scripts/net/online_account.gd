class_name OnlineAccount
extends RefCounted
## This player's account while online (docs/online.md): GameState holds the
## server's copy of it instead of the save on this machine, which is left
## as it was for playing alone. Money changes go to the server, which
## answers with what the player really has; everything else in the save
## (cars, items, records) is sent to the server to keep in place of the
## file.


static func _state() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")


## Welcomed: the server's copy of this player's account takes the save's place.
static func welcome(account: Dictionary) -> void:
	var gs := _state()
	if gs != null:
		gs.call("go_online", account)


## Left: back to this machine's own save.
static func left() -> void:
	var gs := _state()
	if gs != null:
		gs.call("go_offline")


## The server's answer about this player's account.
static func told(what: String, args: Dictionary) -> void:
	var gs := _state()
	match what:
		"money":
			if gs != null:
				gs.call("set_money_from_server", int(args.get("money", 0)))
		"chat_slow":
			OnlineState.net().chat.emit(0, "", OnlineLines.CHAT_SLOW)
		"clock":
			GameClock.set_server_time(float(args.get("unix", Time.get_unix_time_from_system())))
		_:
			OnlineJobs.told(what, args)
