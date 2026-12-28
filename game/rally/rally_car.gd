class_name RallyCar
extends Node3D
## A rally vehicle: one body, two axles on springs, everything locked to the plane of the track.
## Gas and reverse are the only controls. Gas lifts the nose, reverse drops it, on the ground and in the air.

signal broke(why: String)

const HARD_HIT := 4.2        ## How hard the roof may be hit, in metres per second lost at once.
const ON_ITS_ROOF := 0.8     ## Seconds upside down before the run is over.

const WHEEL_DENSITY := 0.13  ## Wheel weight as a part of the body's weight.

var throttle := 0.0          ## -1 reverse, 0 coast, 1 gas.
var broken := false
var chassis: RigidBody3D
var wheels: Array[RigidBody3D] = []
var spec := {}

var _joints: Array[Generic6DOFJoint3D] = []
var _grounded := 0
var _weight := 100.0
var _upside_down := 0.0
var _looks: Array[Node3D] = []
var _tick := 0


static func create(vehicle: Dictionary, at: Vector3, with_looks := true) -> RallyCar:
	var car := RallyCar.new()
	car.spec = vehicle
	car.position = at
	car._assemble(with_looks)
	return car


func _assemble(with_looks: bool) -> void:
	_weight = float(spec.get("weight", 100.0))
	var radius := float(spec["radius"])
	var travel := float(spec.get("travel", 0.16))
	chassis = RigidBody3D.new()
	chassis.mass = _weight
	chassis.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var middle: Array = spec["middle"]
	chassis.center_of_mass = Vector3(middle[0], middle[1], 0)
	_flat(chassis)
	chassis.collision_layer = 2
	chassis.collision_mask = 1 | 4
	chassis.contact_monitor = true
	chassis.max_contacts_reported = 6
	chassis.physics_material_override = _surface(0.35, 0.05)
	for box: Array in spec["boxes"]:
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(box[2], box[3], 1.3)
		solid.margin = 0.03
		shape.shape = solid
		shape.position = Vector3(box[0], box[1], 0)
		chassis.add_child(shape)
	add_child(chassis)
	for x: float in spec["axles"]:
		var wheel := RigidBody3D.new()
		wheel.mass = _weight * WHEEL_DENSITY
		_flat(wheel)
		wheel.collision_layer = 2
		wheel.collision_mask = 1 | 4
		wheel.contact_monitor = true
		wheel.max_contacts_reported = 4
		wheel.angular_damp = 0.4
		wheel.can_sleep = false
		wheel.physics_material_override = _surface(float(spec.get("grip", 1.5)), 0.0)
		var round_shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = radius
		round_shape.shape = ball
		wheel.add_child(round_shape)
		wheel.position = Vector3(x, radius, 0)
		add_child(wheel)
		wheels.append(wheel)
		var joint := Generic6DOFJoint3D.new()
		joint.position = wheel.position
		add_child(joint)
		joint.node_a = joint.get_path_to(chassis)
		joint.node_b = joint.get_path_to(wheel)
		_spring(joint, travel)
		_joints.append(joint)
	if with_looks:
		_dress(radius)


func _spring(joint: Generic6DOFJoint3D, travel: float) -> void:
	for axis: String in ["x", "y", "z"]:
		joint.set("linear_limit_%s/enabled" % axis, true)
		joint.set("linear_limit_%s/lower_distance" % axis, -travel if axis == "y" else 0.0)
		joint.set("linear_limit_%s/upper_distance" % axis, travel if axis == "y" else 0.0)
		joint.set("angular_limit_%s/enabled" % axis, false)
	var share := (_weight * 0.5) * Rally.GRAVITY
	joint.set("linear_spring_y/enabled", true)
	joint.set("linear_spring_y/stiffness", share / (travel * float(spec.get("sag", 0.45))))
	joint.set("linear_spring_y/damping", share * float(spec.get("damping", 0.16)))
	joint.set("linear_spring_y/equilibrium_point", 0.0)


func _flat(body: RigidBody3D) -> void:
	body.axis_lock_linear_z = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_y = true
	body.can_sleep = false


static func _surface(friction: float, bounce: float) -> PhysicsMaterial:
	var material := PhysicsMaterial.new()
	material.friction = friction
	material.rough = friction > 1.0
	material.bounce = bounce
	return material


func _dress(radius: float) -> void:
	var body := City.scene(spec["model"])
	# Vehicles are modelled driving towards -Z. The track runs along +X.
	body.rotation.y = -PI / 2
	body.position.y = float(spec.get("lift", 0.3))
	chassis.add_child(body)
	for wheel in wheels:
		for side: float in [-1.0, 1.0]:
			var tyre := City.scene("rally_wheel")
			tyre.scale = Vector3(radius, radius, radius * side)
			tyre.position.z = side * float(spec.get("track", 0.86))
			wheel.add_child(tyre)
			_looks.append(tyre)


## Thrown upwards by something: the whole vehicle takes the new speed at once.
func kick(velocity: Vector3) -> void:
	for body: RigidBody3D in [chassis] + wheels:
		body.linear_velocity.y = maxf(body.linear_velocity.y, velocity.y)
	# Land the way you took off.
	chassis.angular_velocity.z *= 0.4


## Chillies: pushed forward until it goes this fast.
func hurry(top: float, delta: float) -> void:
	if chassis.linear_velocity.x < top:
		for body: RigidBody3D in [chassis] + wheels:
			body.linear_velocity.x += 46.0 * delta


## Fall apart. Funny the first forty times.
func fall_apart(why: String) -> void:
	if broken:
		return
	broken = true
	throttle = 0.0
	for joint in _joints:
		joint.queue_free()
	for i in wheels.size():
		wheels[i].collision_mask = 1 | 2 | 4
		wheels[i].linear_velocity += Vector3(randf_range(-3.0, 4.0), randf_range(3.0, 6.5), 0)
	chassis.linear_velocity += Vector3(0, 2.0, 0)
	broke.emit(why)


func _watch_the_roof(delta: float) -> void:
	var state := PhysicsServer3D.body_get_direct_state(chassis.get_rid())
	if state == null:
		return
	var touching := false
	for i in state.get_contact_count():
		var at := chassis.global_transform.affine_inverse() * (state.get_contact_local_position(i))
		if at.y > float(spec["roof"]):
			touching = true
			if state.get_contact_impulse(i).length() / _weight > HARD_HIT:
				fall_apart("crash")
				return
	_upside_down = _upside_down + delta if touching and chassis.global_basis.y.y < 0.35 and chassis.linear_velocity.length() < 3.0 else maxf(0.0, _upside_down - delta)
	if _upside_down > ON_ITS_ROOF:
		fall_apart("roof")


func _physics_process(delta: float) -> void:
	_tick += 1
	if broken:
		return
	# Contacts from before the first step are not real.
	if _tick > 3:
		_watch_the_roof(delta)
	if broken:
		return
	var top := float(spec.get("top_speed", 13.0)) / float(spec["radius"])
	var pull := float(spec.get("pull", 9.0)) * _weight * float(spec["radius"]) / wheels.size()
	_grounded = 0
	var given := 0.0
	for wheel in wheels:
		if wheel.get_contact_count() > 0:
			_grounded += 1
		# Rolling forward is a negative turn seen from the side.
		var spin := -wheel.angular_velocity.z
		var push := 0.0
		if throttle > 0.0:
			push = pull * throttle * clampf((1.0 - spin / top) * 3.0, 0.0, 1.0)
		elif throttle < 0.0:
			push = pull * throttle * (1.5 if spin > 1.0 else clampf((1.0 + spin / (top * 0.6)) * 3.0, 0.0, 1.0))
		else:
			push = -spin * pull * 0.012
		wheel.apply_torque(Vector3(0, 0, -push))
		given += push
	var lean := float(spec.get("lean", 0.55))
	if _grounded > 0:
		chassis.apply_torque(Vector3(0, 0, given * lean))
	else:
		var turn := throttle * float(spec.get("air", 3.0)) * chassis.get_inverse_inertia_tensor().z.z ** -1.0
		if signf(chassis.angular_velocity.z) != signf(throttle) or absf(chassis.angular_velocity.z) < 3.4:
			chassis.apply_torque(Vector3(0, 0, turn))


## Roll to a stop within a few metres: the road ends soon after the finish.
func settle() -> void:
	for body: RigidBody3D in [chassis] + wheels:
		body.linear_damp = 3.2
		body.angular_damp = 6.0


func speed() -> float:
	return chassis.linear_velocity.x


## Nose up is positive, in radians, -PI to PI.
func pitch() -> float:
	return chassis.global_basis.get_euler().z if chassis.global_basis.y.y >= 0.0 else atan2(chassis.global_basis.x.y, chassis.global_basis.x.x)


func grounded() -> bool:
	return _grounded > 0


func place_now() -> Vector3:
	return chassis.global_transform * chassis.center_of_mass
