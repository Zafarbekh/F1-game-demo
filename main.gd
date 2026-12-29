extends Node3D
## Track, race rules, AI, camera and touch HUD.

const Kart := preload("res://kart.gd")
const COUNT := 72
const LAPS := 3
const HALF_WIDTH := 5.0
const NAMES: Array[String] = ["SIZ", "A. Karimov", "L. Moreau", "K. Tanaka"]

var points: Array[Vector3] = []
var karts: Array = []
var progress: Array[int] = []
var finished: Array[int] = []
var clock := -3.0
var stuck: Array[float] = [0.0, 0.0, 0.0, 0.0]
var camera: Camera3D
var label: Label
var world: Node3D
var autotest := "--autotest" in OS.get_cmdline_user_args()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	for i in COUNT:
		var t := TAU * i / COUNT
		points.append(Vector3(55.0 * cos(t), 0, 32.0 * sin(t) + 4.0 * sin(2.0 * t)))
	_build_track()
	var colors := [Color.RED, Color.DODGER_BLUE, Color.YELLOW, Color.LIME_GREEN]
	for i in 4:
		var kart := Kart.new()
		kart.color = colors[i]
		var dir := (points[1] - points[0]).normalized()
		var side := dir.cross(Vector3.UP)
		kart.position = points[0] - dir * (2.5 * (i / 2)) + side * (-2.0 if i % 2 == 0 else 2.0) + Vector3.UP * 0.16
		kart.rotation.y = atan2(-dir.x, -dir.z)
		world.add_child(kart)
		karts.append(kart)
		progress.append(0)
	camera = Camera3D.new()
	camera.fov = 70
	add_child(camera)
	camera.position = karts[0].position + karts[0].global_basis.z * 4.0 + Vector3.UP * 2.0
	_build_hud()

func _solid(size: Vector3, pos: Vector3, yaw: float, c: Color) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	body.position = pos
	body.rotation.y = yaw
	world.add_child(body)

func _build_track() -> void:
	_solid(Vector3(160, 1, 120), Vector3(0, -0.5, 0), 0, Color(0.22, 0.23, 0.25))
	for i in COUNT:
		var a := points[i]
		var b := points[(i + 1) % COUNT]
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP)
		var yaw := atan2(-dir.x, -dir.z)
		for s in [-1.0, 1.0]:
			var mid: Vector3 = (a + b) * 0.5 + side * s * HALF_WIDTH
			_solid(Vector3(0.4, 0.6, a.distance_to(b) + 0.4), mid + Vector3.UP * 0.3, yaw, Color.RED if i % 2 == 0 else Color.WHITE)
	var d := (points[1] - points[0]).normalized()
	var line := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(HALF_WIDTH * 2.0, 0.01, 0.6)
	line.mesh = plane
	line.position = points[0] + Vector3.UP * 0.01
	line.rotation.y = atan2(-d.x, -d.z)
	world.add_child(line)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.7, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.45, 0.5)
	add_child(env)

func _button(action: String, key: Key, text: String, pos: Vector2, size: Vector2, layer: CanvasLayer) -> TouchScreenButton:
	InputMap.add_action(action) if not InputMap.has_action(action) else null
	var event := InputEventKey.new()
	event.keycode = key
	InputMap.action_add_event(action, event)
	var button := TouchScreenButton.new()
	button.action = action
	button.position = pos
	var rect := RectangleShape2D.new()
	rect.size = size
	button.shape = rect
	button.shape_centered = true
	button.shape_visible = false
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0.4)
	panel.size = size
	panel.position = Vector2.ZERO
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(panel)
	var caption := Label.new()
	caption.text = text
	caption.size = size
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 34)
	panel.add_child(caption)
	layer.add_child(button)
	return button

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var view := get_viewport().get_visible_rect().size
	var big := Vector2(170, 170)
	_button("left", KEY_LEFT, "◀", Vector2(60, view.y - 220), big, layer)
	_button("right", KEY_RIGHT, "▶", Vector2(260, view.y - 220), big, layer)
	_button("brake", KEY_DOWN, "TORMOZ", Vector2(view.x - 430, view.y - 220), big, layer)
	_button("gas", KEY_UP, "GAZ", Vector2(view.x - 230, view.y - 220), big, layer)
	var pause := _button("pause", KEY_P, "II", Vector2(view.x - 150, 30), Vector2(90, 90), layer)
	pause.pressed.connect(func() -> void: get_tree().paused = not get_tree().paused)
	var again := _button("restart", KEY_R, "↻", Vector2(view.x - 260, 30), Vector2(90, 90), layer)
	again.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene.call_deferred())
	label = Label.new()
	label.position = Vector2(60, 30)
	label.add_theme_font_size_override("font_size", 32)
	layer.add_child(label)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		get_tree().paused = true

func _drive_ai(i: int) -> void:
	var kart: RigidBody3D = karts[i]
	var at := progress[i]
	var aim := points[(at + 2 + int(maxf(kart.speed(), 0.0) / 7.0)) % COUNT]
	var local := kart.to_local(aim)
	kart.steer = clampf(atan2(local.x, -local.z) / kart.max_steer(), -1.0, 1.0)
	# Safe speed now = corner speed plus what can still be braked away before it.
	var target := 20.0
	for k in range(0, 14):
		var p0 := points[(at + k) % COUNT]
		var p1 := points[(at + k + 1) % COUNT]
		var p2 := points[(at + k + 2) % COUNT]
		var radius := p0.distance_to(p1) / maxf((p1 - p0).angle_to(p2 - p1), 0.01)
		var dist := maxf(k - 1, 0) * p0.distance_to(p1)
		target = minf(target, sqrt(7.0 * radius + 8.0 * dist))
	target -= i * 0.5
	kart.throttle = 1.0 if kart.speed() < target else 0.0
	kart.brake = 1.0 if kart.speed() > target + 2.0 else 0.0

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	clock += delta
	for i in karts.size():
		var kart: RigidBody3D = karts[i]
		# Waypoints count only in order, so cutting the track gives no progress.
		for _n in 3:
			if kart.position.distance_to(points[(progress[i] + 1) % COUNT]) < 7.0:
				progress[i] += 1
		if progress[i] >= COUNT * LAPS and not i in finished:
			finished.append(i)
			if autotest:
				print("FINISH ", NAMES[i], " ", snappedf(clock, 0.1))
		if clock < 0.0:
			kart.throttle = 0.0
			kart.brake = 0.0
		elif i > 0 or autotest or i in finished:
			_drive_ai(i)
		else:
			kart.throttle = Input.get_action_strength("gas")
			kart.brake = Input.get_action_strength("brake")
			kart.steer = move_toward(kart.steer, Input.get_axis("left", "right"), delta * 4.0)
		# A kart wedged against a wall is put back on the track.
		stuck[i] = stuck[i] + delta if clock > 0.0 and absf(kart.speed()) < 0.7 else 0.0
		if stuck[i] > 3.0:
			stuck[i] = 0.0
			var here := points[progress[i] % COUNT]
			var dir := (points[(progress[i] + 1) % COUNT] - here).normalized()
			kart.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), here + Vector3.UP * 0.16)
			kart.linear_velocity = Vector3.ZERO
			kart.angular_velocity = Vector3.ZERO
			if autotest:
				print("RESET ", NAMES[i], " at ", progress[i])
	if autotest and (finished.size() == karts.size() or clock > 150.0):
		print("RESULT finished=", finished.size(), " progress=", progress)
		get_tree().quit(0 if finished.size() == karts.size() else 1)

func _process(delta: float) -> void:
	var kart: RigidBody3D = karts[0]
	var want := kart.position + kart.global_basis.z * 4.0 + Vector3.UP * 2.0
	if not get_tree().paused:
		camera.position = camera.position.lerp(want, 1.0 - exp(-8.0 * delta))
	camera.look_at(kart.position + Vector3.UP * 0.5)
	var place := 1
	for i in range(1, karts.size()):
		if progress[i] > progress[0]:
			place += 1
	if 0 in finished:
		var text := "NATIJA\n"
		for n in finished.size():
			text += "%d. %s\n" % [n + 1, NAMES[finished[n]]]
		label.text = text
	elif clock < 0.0:
		label.text = str(ceili(-clock))
	else:
		label.text = "O'rin %d/4   Davra %d/%d   %d km/h   %.1f s" % [place, mini(progress[0] / COUNT + 1, LAPS), LAPS, int(absf(kart.speed()) * 3.6), clock]
	if get_tree().paused:
		label.text = "PAUZA"
