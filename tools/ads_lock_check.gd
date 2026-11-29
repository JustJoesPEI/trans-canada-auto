extends SceneTree
## The Riverside Drive freeze in miniature (Nov 2026; scripts/world/ads.gd,
## material()): the game stopped for good when a billboard's turn, on the
## main thread, waited for its fetched picture while holding the ads'
## lock, the fetch was queued behind the chunk builds (both low-priority
## tasks), and the chunk build on the worker was waiting for that lock to
## put up a shop's poster.
##
##   godot --headless --path . --script res://tools/ads_lock_check.gd
##
## Fills the worker pool with "chunk builds" that each put up a poster a
## moment later, fetches another ad (queued behind them) and takes it on
## the main thread as a billboard's turn does. Prints "ADS ok" and exits 0;
## if it's stuck after WATCHDOG_S it prints "ADS FAIL" and kills itself.

const WATCHDOG_S := 30
var _go := false
var _done := false
var _dog: Thread


func _initialize() -> void:
	_run.call_deferred()


func _watchdog() -> void:
	var t := Time.get_ticks_msec()
	while not _done:
		OS.delay_msec(100)
		if Time.get_ticks_msec() - t > WATCHDOG_S * 1000:
			printerr("ADS FAIL: stuck for %d s (a lock held while waiting for a picture?)" % WATCHDOG_S)
			OS.kill(OS.get_process_id())


func _builder(ad: String) -> void:
	while not _go:
		OS.delay_msec(1)
	OS.delay_msec(30) # the main thread is inside Ads.material by now
	Ads.material(ad)


func _run() -> void:
	_dog = Thread.new()
	_dog.start(_watchdog)
	var names := []
	for f in ResourceLoader.list_directory(Ads.DIR):
		if f.ends_with(".png"):
			names.append(f.trim_suffix(".png"))
	var ids := []
	for i in 6:
		ids.append(WorkerThreadPool.add_task(_builder.bind(names[i]), false, "chunk build"))
	OS.delay_msec(100)
	Ads.fetch(names[10])
	_go = true
	var t := Time.get_ticks_msec()
	var m := Ads.material(names[10])
	print("ADS main thread had %s after %d ms" % [m.albedo_texture.resource_path.get_file(), Time.get_ticks_msec() - t])
	for id: int in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	print("ADS ok: no deadlock")
	_done = true
	_dog.wait_to_finish()
	quit()
