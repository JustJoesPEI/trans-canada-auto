class_name TrafficOccupants
extends RefCounted
## The people in traffic cars: a driver behind the wheel of every real
## traffic car near a player (TrafficManager._to_car), so the cars going by
## aren't empty. One of the people on foot's looks (the same mesh, shared),
## without the shopping, sat in the car's seat with their hands on the wheel
## and feet on the pedals, posed once and then held (no walk to work out
## every frame), drawn out to DRAW metres. Their face is their own and
## changes with what happens to them (HumanoidModel.react): a resting face,
## shocked then angry when they're hit, angry at a paintball. Nobody on a
## dedicated server, which draws nothing.

## How far off a driver is drawn (m): past this you can't make them out.
const DRAW := 45.0


## Sits a driver in `car` (its look one of Pedestrian.LOOKS), or null.
static func seat(car: Car, look: int, rest_face: String) -> HumanoidModel:
	if TrafficDensity.server or car == null or car.seat == null or not car.is_inside_tree():
		return null
	var r := RandomNumberGenerator.new()
	r.seed = 90210 + look * 7919 # as Pedestrian.make_model, so it's the same person
	var app := HumanoidModel.random_appearance(r)
	app.erase("carry") # the shopping's on the back seat
	var m := HumanoidModel.new()
	m.name = "Occupant"
	m.set_appearance(app)
	m.draw_distance = DRAW
	car.seat.add_child(m)
	# The seat marks the hip joint; the model's origin is at the feet.
	m.position = Vector3(0.0, -m.height / 1.75 * 0.93, 0.0)
	m.seated = true
	var to_model := m.global_transform.affine_inverse() * car.global_transform
	var grips: Array = []
	for p: Vector3 in car.steering_grips():
		grips.append(to_model * p)
	m.seated_grips = grips
	var feet: Array = []
	for p: Vector3 in car.pedal_points():
		feet.append(to_model * p)
	m.seated_feet = feet
	# Their shadow falls inside the car's own: not drawn again.
	if m.mesh_instance != null:
		m.mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.rest_face = rest_face
	m.set_expression(rest_face)
	# Posed now, then held: the seat moves with the car's body, and a face
	# changes without the pose. (Posed here, not left to its first frames:
	# a car seated out past DRAW was held standing, its driver's feet
	# through the floor and out under the car.)
	m.pose_seated()
	m.get_tree().create_timer(0.25, false).timeout.connect(func() -> void:
		if is_instance_valid(m):
			m.set_process(false))
	return m
