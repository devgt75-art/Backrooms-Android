extends CharacterBody3D
class_name PlayerController

@export var speed := 4.2
@export var mouse_sensitivity := 0.002
var gravity := 18.0
var look_enabled := true
var flashlight_on := true
var battery := 100.0
var game_ref: Node

var camera: Camera3D
var lamp: SpotLight3D

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.34
    capsule.height = 1.7
    collision.shape = capsule
    collision.position.y = 0.85
    add_child(collision)

    camera = Camera3D.new()
    camera.position.y = 1.52
    camera.fov = 78.0
    add_child(camera)
    lamp = SpotLight3D.new()
    lamp.light_energy = 2.4
    lamp.spot_range = 17.0
    lamp.spot_angle = 43.0
    lamp.shadow_enabled = true
    camera.add_child(lamp)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and look_enabled:
        rotate_y(-event.relative.x * mouse_sensitivity)
        camera.rotate_x(-event.relative.y * mouse_sensitivity)
        camera.rotation.x = clamp(camera.rotation.x, -1.35, 1.35)
    if event.is_action_pressed("flashlight"):
        toggle_flashlight()

func _physics_process(delta: float) -> void:
    var input_dir := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var direction := (global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0
    move_and_slide()
    if flashlight_on:
        battery = maxf(0.0, battery - delta * 0.48)
        if battery <= 0.0:
            toggle_flashlight()

func toggle_flashlight() -> void:
    if battery <= 0.0 and not flashlight_on:
        return
    flashlight_on = not flashlight_on
    lamp.visible = flashlight_on

func add_battery(amount: float) -> void:
    battery = minf(100.0, battery + amount)
