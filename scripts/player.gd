extends CharacterBody3D
class_name PlayerController

@export var speed := 4.2
@export var mouse_sensitivity := 0.002
var gravity := 18.0
var look_enabled := true
var look_sensitivity := 0.0032
var flashlight_on := true
var battery := 100.0
var stamina := 100.0
var sprinting := false
var game_ref: Node
var virtual_move := Vector2.ZERO
var look_touch_id := -1

var camera: Camera3D
var lamp: SpotLight3D

func _ready() -> void:
    if not InputMap.has_action("sprint"):
        InputMap.add_action("sprint")
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    var settings := ConfigFile.new()
    if settings.load("user://backrooms_settings.cfg") == OK:
        look_sensitivity = float(settings.get_value("controls","look_sensitivity",0.0032))
        mouse_sensitivity = look_sensitivity * 0.625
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
        _apply_look(event.relative, mouse_sensitivity)
    elif event is InputEventScreenTouch:
        if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.42 and look_touch_id == -1:
            look_touch_id = event.index
        elif not event.pressed and event.index == look_touch_id:
            look_touch_id = -1
    elif event is InputEventScreenDrag and look_enabled and event.index == look_touch_id:
        _apply_look(event.relative, look_sensitivity)
    if event.is_action_pressed("flashlight"):
        toggle_flashlight()

func _apply_look(delta_pixels: Vector2, sensitivity: float) -> void:
    rotate_y(-delta_pixels.x * sensitivity)
    camera.rotate_x(-delta_pixels.y * sensitivity)
    camera.rotation.x = clamp(camera.rotation.x, -1.35, 1.35)

func _physics_process(delta: float) -> void:
    var input_dir := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    input_dir += virtual_move
    input_dir = input_dir.limit_length(1.0)
    var direction := (global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    sprinting = Input.is_action_pressed("sprint") and input_dir.length() > 0.1 and stamina > 1.0
    var current_speed := speed
    if sprinting:
        current_speed = speed * 1.55
        stamina = maxf(0.0, stamina - delta * 24.0)
    else:
        stamina = minf(100.0, stamina + delta * 13.0)
    velocity.x = direction.x * current_speed
    velocity.z = direction.z * current_speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0
    move_and_slide()
    var moving := input_dir.length() > 0.1 and is_on_floor()
    if camera:
        var bob := sin(Time.get_ticks_msec() * 0.012) * (0.025 if moving else 0.0)
        camera.position.y = lerpf(camera.position.y, 1.52 + bob, delta * 10.0)
        camera.fov = lerpf(camera.fov, 84.0 if sprinting else 78.0, delta * 5.0)
    if flashlight_on:
        battery = maxf(0.0, battery - delta * 0.48)
        if battery <= 0.0:
            toggle_flashlight()

func set_virtual_move(value: Vector2) -> void:
    virtual_move = value.limit_length(1.0)

func toggle_flashlight() -> void:
    if battery <= 0.0 and not flashlight_on:
        return
    flashlight_on = not flashlight_on
    lamp.visible = flashlight_on

func add_battery(amount: float) -> void:
    battery = minf(100.0, battery + amount)
