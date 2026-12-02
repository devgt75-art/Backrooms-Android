extends CharacterBody3D
class_name Stalker

var target: Node3D
var speed := 2.05
var gravity := 18.0
var attack_distance := 1.35
var attack_cooldown := 0.0
var game_ref: Node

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

func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        return
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    var offset := target.global_position - global_position
    offset.y = 0
    var distance := offset.length()
    if distance > 0.1:
        var dir := offset.normalized()
        velocity.x = dir.x * speed
        velocity.z = dir.z * speed
        look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0
    move_and_slide()
    if distance < attack_distance and attack_cooldown <= 0.0:
        attack_cooldown = 1.6
        if game_ref and game_ref.has_method("player_caught"):
            game_ref.player_caught()
