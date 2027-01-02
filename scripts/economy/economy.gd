class_name Economy
extends Node
## Money in the town (docs/design.md section 6½, "Money: jobs, stores and
## property"): one node, a child of Main, holding the shared pieces every
## money feature builds on, and the features themselves as modules.
##
##   Economy.find(tree)
##   owned_cars   OwnedCars: the vehicles you own, kept between sessions
##   counters     Counters: places to buy things or pick up work
##   jobs         Jobs: the job under way, and where jobs come from
##   addresses    Addresses: real street addresses to deliver to
##   world, main, player, hud
##
## A feature (SpudDash, Delayed & Lost, the stores, the custom shop,
## property...) is a script in scripts/economy/ with
##     extends Node
##     func setup(economy: Economy) -> void
## listed in MODULES: it's made, added as a child of this node and set up
## once the town is built, after the shared pieces. It registers its
## counters, job sources and map tabs there, and keeps to its own files.

## The feature modules, in the order they're set up.
## The kinds of job (jobs_done) as you'd write them on the tally.
const JOB_NAMES := {"spuddash": "SpudDash", "tow": "Tows", "freight": "Freight", "recovery": "Pulled out", "chase": "Vern's chases"}

const MODULES: Array[String] = [
	"res://scripts/economy/delayed_lost.gd",
	"res://scripts/economy/supplies.gd",
	"res://scripts/economy/spuddash.gd",
	"res://scripts/economy/stores.gd",
	"res://scripts/economy/properties.gd",
	# Real houses for sale, one owner each (docs/persistent_town.md).
	"res://scripts/economy/houses.gd",
	"res://scripts/economy/custom_shop.gd",
	"res://scripts/economy/used_lot.gd",
	# Missions (scripts/missions/): The Garage, Tenner's driving test.
	"res://scripts/missions/garage_test.gd",
	# Things to do round town (scripts/activities/, docs/design.md 8½):
	# speed displays, jumps, street runs and races.
	"res://scripts/activities/activities.gd",
	# Vern's chase jobs: a load nobody's meant to see, the police on you.
	"res://scripts/activities/chase_jobs.gd",
	# The story after the Garage (StoryLines): one mission at a time.
	"res://scripts/missions/story.gd",
]

var world: WorldBuilder
var main: Node
var player: Node3D
var hud: Node
var owned_cars: OwnedCars
var counters: Counters
var jobs: Jobs
var addresses: Addresses


static func find(tree: SceneTree) -> Economy:
	return tree.get_first_node_in_group("economy") as Economy if tree != null else null


func _ready() -> void:
	add_to_group("economy")


func setup(w: WorldBuilder, m: Node, p: Node3D, h: Node) -> void:
	world = w
	main = m
	player = p
	hud = h
	addresses = Addresses.load_for(w)
	owned_cars = OwnedCars.new()
	owned_cars.name = "OwnedCars"
	add_child(owned_cars)
	owned_cars.setup(m, p)
	counters = Counters.new()
	counters.name = "Counters"
	add_child(counters)
	counters.setup(p, h)
	jobs = Jobs.new()
	jobs.name = "Jobs"
	add_child(jobs)
	jobs.setup(p, h)
	_add_jobs_tab()
	for path in MODULES:
		var script := load(path) as Script
		if script == null:
			push_warning("Economy: can't load module %s" % path)
			continue
		var mod: Node = script.new()
		mod.name = path.get_file().get_basename().to_pascal_case()
		add_child(mod)
		if mod.has_method("setup"):
			mod.call("setup", self)


## The phone's Jobs app: the job under way (with Cancel), and how many of
## each kind you've done.
func _add_jobs_tab() -> void:
	var phone := Phone.find(get_tree())
	if phone == null:
		return
	phone.add_app("jobs", "Jobs", HudStyle.BUTTER, _build_jobs.bind(phone), {"head": PhoneKit.CORK_EDGE, "cork": true, "gap": 22.0})


## A corkboard: the job under way on a slip, the ride fares' poster with
## its tabs, and your tally in pen.
func _build_jobs(box: VBoxContainer, phone: Phone) -> void:
	var s := PhoneKit.slip(phone, HudStyle.PAPER, HudStyle.BARN, -0.018)
	box.add_child(s["panel"])
	var col: VBoxContainer = s["col"]
	if jobs.active.is_empty():
		col.add_child(PhoneKit.words(phone, "No job under way", 30, HudStyle.INK, HudStyle.heading_font()))
		col.add_child(PhoneKit.words(phone, "Pick one up at a job board, or on your phone." if not OnlineFeatures.online()
			else "SpudDash is on your phone. It's always hiring; that should tell you something.", 14, HudStyle.INK_DIM))
	else:
		var job := jobs.active
		var who := str(job.get("company", ""))
		col.add_child(PhoneKit.words(phone, ((who + "  ·  ") if who != "" else "").to_upper() + "UNDER WAY", 12, HudStyle.BARN.darkened(0.2)))
		var head := PhoneKit.words(phone, str(job.get("title", "Job")), 29, HudStyle.INK, HudStyle.heading_font())
		head.add_theme_constant_override("line_spacing", -2)
		col.add_child(head)
		var stop := jobs.stop()
		col.add_child(PhoneKit.words(phone, ("Next: %s, %s" % [str(stop.get("name", "")), str(stop.get("address", ""))]).trim_suffix(", "), 14, HudStyle.INK_DIM))
		col.add_child(PhoneKit.words(phone, "Pays %s if you finish now" % CarModels.dollars(int(jobs.pay_now().get("pay", 0))), 24, PhoneKit.PEN, HudStyle.pen_font()))
		col.add_child(PhoneKit.asking(phone, "Cancel the job", "Keep at it", "Cancel it, no pay", func() -> void:
			jobs.cancel()
			phone.refresh()))
	# People waving for a ride while you drive: on or off.
	var on := RideFares.is_enabled()
	s = PhoneKit.slip(phone, HudStyle.BUTTER, HudStyle.HARBOUR, 0.022, "RIDE", [2, 5])
	box.add_child(s["panel"])
	col = s["col"]
	var big := PhoneKit.words(phone, "RIDES GIVEN", 35, HudStyle.INK, HudStyle.marker_font())
	var small := PhoneKit.words(phone, "People wave, you stop, they pay.", 14, HudStyle.INK)
	for l: Label in [big, small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var b := PhoneKit.button(phone, "Ride fares: %s" % ("on" if on else "off"), func() -> void:
		RideFares.set_enabled(not RideFares.is_enabled())
		phone.refresh(), not on)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	var done: Dictionary = get_tree().root.get_node("GameState").get("jobs_done")
	if done.is_empty():
		return
	s = PhoneKit.slip(phone, HudStyle.FORM, Color("#4f8a3a"), -0.03)
	var panel := s["panel"] as Control
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size.x = phone.u(232)
	box.add_child(panel)
	col = s["col"]
	col.add_theme_constant_override("separation", 0)
	col.add_child(PhoneKit.words(phone, "Done so far:", 25, PhoneKit.PEN, HudStyle.pen_font()))
	for k: String in done:
		col.add_child(PhoneKit.pair(PhoneKit.words(phone, str(JOB_NAMES.get(k, k.capitalize())), 24, PhoneKit.PEN, HudStyle.pen_font()),
			PhoneKit.words(phone, str(int(done[k])), 24, PhoneKit.PEN, HudStyle.pen_font())))
