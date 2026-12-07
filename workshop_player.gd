extends CharacterBody3D

const WALK_SPEED := 4.4
const MOUSE_SENSITIVITY := 0.0023
const SPAWN := Vector3(-3.3, 0.05, 7.5)

var debug_fly := false
var view := Camera3D.new()
var controls_enabled := true


func _ready() -> void:
	position = SPAWN
	collision_mask = 1 | preload("res://pile_collision.gd").LAYER
	rotation.y = -0.87
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.75
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	add_child(collider)
	view.position.y = 1.59
	view.rotation.x = -0.16
	view.fov = 78.0
	view.near = 0.055
	add_child(view)
	view.make_current()


func look(relative: Vector2) -> void:
	rotation.y -= relative.x * MOUSE_SENSITIVITY
	view.rotation.x = clampf(view.rotation.x - relative.y * MOUSE_SENSITIVITY, -1.48, 1.48)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if controls_enabled:
		direction.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		direction.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		direction = direction.normalized()
	if debug_fly and OS.is_debug_build():
		var flight := transform.basis * Vector3(direction.x, 0, direction.y)
		if controls_enabled:
			flight.y = float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_SHIFT))
		position += flight * delta * 12.0
		velocity = Vector3.ZERO
		return
	var movement := transform.basis * Vector3(direction.x, 0, direction.y) * WALK_SPEED
	velocity.x = move_toward(velocity.x, movement.x, delta * 32.0)
	velocity.z = move_toward(velocity.z, movement.z, delta * 32.0)
	if is_on_floor():
		velocity.y = 0.0
		if controls_enabled and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 3.8
	else:
		velocity.y -= delta * 13.0
	move_and_slide()
