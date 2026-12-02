extends CharacterBody3D
class_name Stalker

var target: Node3D
var speed := 2.05
var gravity := 18.0
var attack_distance := 1.35
var attack_cooldown := 0.0
var game_ref: Node
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var alert_time := 0.0
var last_known_position := Vector3.ZERO
var state := "PATROL"
var animation_clock := 0.0
var visual_body: MeshInstance3D

func _ready() -> void:
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 2.0
    shape.shape = capsule
    shape.position.y = 1.0
    add_child(shape)

    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.4
    mesh.height = 2.0
    body.mesh = mesh
    body.position.y = 1.0
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.035, 0.018, 0.02)
    material.roughness = 0.92
    material.emission_enabled = true
    material.emission = Color(0.18, 0.012, 0.018)
    material.emission_energy_multiplier = 0.7
    body.material_override = material
    add_child(body)
    visual_body = body
    var eye_material := StandardMaterial3D.new()
    eye_material.albedo_color = Color(0.9, 0.015, 0.02)
    eye_material.emission_enabled = true
    eye_material.emission = Color(1.0, 0.0, 0.01)
    eye_material.emission_energy_multiplier = 3.5
    for side in [-1.0, 1.0]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.065
        eye_mesh.height = 0.13
        eye.mesh = eye_mesh
        eye.position = Vector3(side * 0.14, 1.42, -0.34)
        eye.material_override = eye_material
        add_child(eye)
    patrol_points = [global_position + Vector3(-7,0,0), global_position + Vector3(-7,0,7), global_position + Vector3(0,0,7), global_position]
    last_known_position = global_position

func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        return
    animation_clock += delta
    if is_instance_valid(visual_body):
        visual_body.position.y = 1.0 + sin(animation_clock * 5.0) * 0.045
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    alert_time = maxf(0.0, alert_time - delta)

    var offset := target.global_position - global_position
    offset.y = 0
    var distance := offset.length()
    var can_see_player := false
    if distance < 18.0:
        var eye_position := global_position + Vector3.UP * 1.45
        var target_position := target.global_position + Vector3.UP * 1.25
        var query := PhysicsRayQueryParameters3D.create(eye_position, target_position)
        query.exclude = [get_rid()]
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        can_see_player = hit.is_empty() or hit.get("collider") == target

    var destination := global_position
    var hears_player := false
    if distance < 23.0 and target.get("sprinting") == true:
        hears_player = true
    if can_see_player or hears_player:
        state = "CHASE"
        alert_time = 4.5
        last_known_position = target.global_position
        destination = target.global_position
    elif alert_time > 0.0:
        state = "INVESTIGATE"
        destination = last_known_position
    else:
        state = "PATROL"
        if patrol_points.size() > 0:
            destination = patrol_points[patrol_index]
            if global_position.distance_to(destination) < 1.1:
                patrol_index = (patrol_index + 1) % patrol_points.size()
                destination = patrol_points[patrol_index]

    var move_offset := destination - global_position
    move_offset.y = 0
    if move_offset.length() > 0.18:
        var direction := move_offset.normalized()
        var level_bonus := 0.0
        if is_instance_valid(game_ref):
            level_bonus = float(game_ref.get("level_index") - 1) * 0.35
        var current_speed := speed + level_bonus
        if state == "CHASE":
            current_speed *= 1.25
        elif state == "PATROL":
            current_speed *= 0.55
        velocity.x = direction.x * current_speed
        velocity.z = direction.z * current_speed
        look_at(Vector3(destination.x, global_position.y, destination.z))
    else:
        velocity.x = move_toward(velocity.x, 0.0, speed * 2.0)
        velocity.z = move_toward(velocity.z, 0.0, speed * 2.0)

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0
    move_and_slide()

    if distance < attack_distance and attack_cooldown <= 0.0:
        attack_cooldown = 1.6
        if game_ref and game_ref.has_method("player_caught"):
            game_ref.player_caught()
