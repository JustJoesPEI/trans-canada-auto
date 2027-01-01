class_name GamePause
extends RefCounted
## The menus' pause (the pause menu, the phone, the map, field notes, a
## property's menu). Alone, the whole game stops. Online the town can't
## stop for one player: everyone else is still driving round in it. So
## online it's only this player who's held: their body stands, their car
## holds on its handbrake, and the keys go to the menu. The body and the car
## ask held() themselves (PlayerController.input_enabled, Car): a flag set
## on them and put back after was wrong whenever anything else happened
## under the menu (climbing in, being arrested: the town doesn't stop).

static var _held := false


## Pauses (or lets go) for a menu.
static func set_paused(tree: SceneTree, on: bool) -> void:
	if not OnlineState.online():
		_release()
		tree.paused = on
		return
	tree.paused = false
	if on:
		_hold(tree)
	else:
		_release()


## True while paused for a menu (alone: the game stopped; online: this
## player held).
static func is_paused(tree: SceneTree) -> bool:
	return tree.paused or _held


## True while this player is held for a menu online: the game's own keys
## (getting in and out, the weapon wheel) wait.
static func held() -> bool:
	return _held


static func _player(tree: SceneTree) -> PlayerController:
	var scene := tree.current_scene
	return scene.get("player") as PlayerController if scene != null else null


static func _hold(tree: SceneTree) -> void:
	if _held:
		return # (a menu over a menu: the first one's hold stands)
	_held = true
	var p := _player(tree)
	if p != null:
		p.bot_wish = Vector3.ZERO


static func _release() -> void:
	_held = false
