extends RigidBody3D
## Kart physics: four raycast wheels with spring, damper and tire forces.

const REST := 0.04
const RADIUS := 0.13
const SPRING := 20000.0
const DAMPER := 900.0
const ENGINE := 750.0
const BRAKE := 1100.0
const TOP_SPEED := 25.0
const WHEELS: Array[Vector3] = [Vector3(-0.6, 0, -0.52), Vector3(0.6, 0, -0.52), Vector3(-0.6, 0, 0.52), Vector3(0.6, 0, 0.52)]

var throttle := 0.0
var brake := 0.0
var steer := 0.0
var color := Color.RED

func _ready() -> void:
	mass = 160.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.03, 0)
	can_sleep = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 0.2, 1.5)
	shape.shape = box
	shape.position.y = 0.05
	add_child(shape)
	_box(Vector3(0.8, 0.12, 1.5), Vector3(0, 0.02, 0), color)
	_box(Vector3(0.4, 0.45, 0.35), Vector3(0, 0.3, 0.2), color.darkened(0.3))
	_box(Vector3(0.28, 0.28, 0.28), Vector3(0, 0.66, 0.2), Color.WHITE)
	for w in WHEELS:
		_box(Vector3(0.18, 0.26, 0.26), w + Vector3(0, -0.02, 0), Color(0.08, 0.08, 0.08))

func _box(size: Vector3, pos: Vector3, c: Color) -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	bm.material = mat
	mesh.mesh = bm
	mesh.position = pos
	add_child(mesh)

func speed() -> float:
	return -global_basis.z.dot(linear_velocity)

func max_steer() -> float:
	return 0.45 / (1.0 + absf(speed()) * 0.06)

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	for i in 4:
		var from := global_transform * WHEELS[i]
		var query := PhysicsRayQueryParameters3D.create(from, from - up * (REST + RADIUS), 1, [get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var point: Vector3 = hit.position
		var offset := point - global_position
		var vel := linear_velocity + angular_velocity.cross(offset - global_basis * center_of_mass)
		var squeeze := REST + RADIUS - from.distance_to(point)
		var load_force := maxf(0.0, SPRING * squeeze - DAMPER * vel.dot(up))
		var front := i < 2
		var forward := -global_basis.z
		if front:
			forward = forward.rotated(up, -steer * max_steer())
		var side := forward.cross(up).normalized()
		var v_long := vel.dot(forward)
		var v_side := vel.dot(side)
		var grip := (1.35 if front else 1.5) * load_force
		var slip := atan2(v_side, maxf(absf(v_long), 3.0))
		var lat := -grip * clampf(slip / 0.14, -1.0, 1.0)
		var lon := 0.0
		if not front:
			lon += throttle * ENGINE * 0.5 * clampf(1.0 - v_long / TOP_SPEED, 0.0, 1.0)
		if brake > 0.0:
			if v_long > 0.5:
				lon -= brake * BRAKE * 0.25
			elif not front and v_long > -5.0:
				lon -= brake * 150.0
		var tire := Vector2(lon, lat).limit_length(grip)
		apply_force(forward * tire.x + side * tire.y + up * load_force, offset)
	apply_central_force(-linear_velocity * linear_velocity.length() * 0.5)
