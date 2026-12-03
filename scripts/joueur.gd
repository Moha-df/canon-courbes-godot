extends CharacterBody3D
## Joueur FPS : souris pour viser, ZQSD (ou WASD) pour bouger, espace pour sauter.

const Canon := preload("res://scripts/canon.gd")
const VITESSE := 7.0
const SAUT := 5.0
const SENSIBILITE := 0.0025

var camera := Camera3D.new()
var canon := Canon.new()
var controle := true


func _ready() -> void:
	collision_layer = 2   # les boulets ne testent que la couche 1
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	forme.shape = capsule
	forme.position.y = 0.9
	add_child(forme)
	camera.position.y = 1.6
	camera.fov = 75.0
	add_child(camera)
	camera.add_child(canon)
	canon.position = Vector3(0.38, -0.32, -0.3)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and controle and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * SENSIBILITE)
		camera.rotate_x(-event.relative.y * SENSIBILITE)
		camera.rotation.x = clampf(camera.rotation.x, -1.4, 1.4)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.81 * delta
	elif controle and Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = SAUT

	# Touches physiques : W = Z sur un clavier AZERTY
	var dir := Vector2.ZERO
	if controle:
		dir.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		dir.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var d := (transform.basis * Vector3(dir.x, 0.0, dir.y)).normalized()
	velocity.x = d.x * VITESSE
	velocity.z = d.z * VITESSE
	move_and_slide()
