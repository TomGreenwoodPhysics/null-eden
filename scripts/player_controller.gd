extends CharacterBody3D

@export var walk_speed: float = 6.0
@export var sprint_multiplier: float = 1.7
@export var jump_velocity: float = 4.5
@export var gravity: float = 12.0
@export var mouse_sensitivity: float = 0.0025
@export var max_fall_speed: float = 20.0

@onready var camera: Camera3D = $Camera3D

var pitch: float = 0.0


func _ready() -> void:
	setup_collision()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func setup_collision() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(55.0)
	safe_margin = 0.08

	collision_layer = 1
	collision_mask = 1

	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D

	if shape_node == null:
		shape_node = CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		add_child(shape_node)

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8

	shape_node.shape = capsule
	shape_node.disabled = false
	shape_node.position = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)

		pitch -= event.relative.y * mouse_sensitivity
		pitch = clamp(pitch, deg_to_rad(-89.0), deg_to_rad(89.0))
		camera.rotation.x = pitch

	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if event is InputEventMouseButton and Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var current_speed := walk_speed
	if Input.is_action_pressed("sprint"):
		current_speed *= sprint_multiplier

	if direction.length() > 0.0:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.5

		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
		velocity.y = max(velocity.y, -max_fall_speed)

	move_and_slide()
