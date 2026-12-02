extends CharacterBody3D
class_name Stalker

enum HuntState { DORMANT, PATROL, INVESTIGATE, HUNT, SEARCH, LUNGE }
var target: Node3D
var speed := 2.15
var gravity := 18.0
var attack_distance := 1.45
var attack_cooldown := 0.0
var game_ref: Node
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var alert_time := 0.0
var search_time := 0.0
var last_known_position := Vector3.ZERO
var state := HuntState.PATROL
var animation_clock := 0.0
var visual_root: Node3D
var left_arm: Node3D
var right_arm: Node3D
var eye_meshes: Array[MeshInstance3D] = []
var hunt_memory := 0.0
var lunge_timer := 0.0
var last_player_position := Vector3.ZERO
var footstep_noise_radius := 0.0
var growl_player: AudioStreamPlayer3D
var growl_playback: AudioStreamGeneratorPlayback
var growl_sample_index := 0

func _mat(color: Color, emission: Color = Color.BLACK, energy := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.94
    if energy > 0.0:
        m.emission_enabled = true
        m.emission = emission
        m.emission_energy_multiplier = energy
    return m

func _sphere(parent: Node3D, radius: float, pos: Vector3, scale: Vector3, mat: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    node.mesh = mesh
    node.position = pos
    node.scale = scale
    node.material_override = mat
    parent.add_child(node)
    return node

func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    node.mesh = mesh
    node.position = pos
    node.rotation = rot
    node.material_override = mat
    parent.add_child(node)
    return node

func _ready() -> void:
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.37
    capsule.height = 2.35
    collision.shape = capsule
    collision.position.y = 1.15
    add_child(collision)

    visual_root = Node3D.new()
    visual_root.name = "The_Mimic"
    add_child(visual_root)
    var flesh := _mat(Color(0.018, 0.012, 0.014))
    var wet_flesh := _mat(Color(0.055, 0.018, 0.022), Color(0.10, 0.004, 0.009), 0.22)
    var void_mat := _mat(Color(0.001, 0.001, 0.002))
    var eye_mat := _mat(Color(0.85, 0.015, 0.008), Color(1.0, 0.0, 0.004), 5.0)

    # A hunched, unnaturally tall silhouette with a split jaw and arms below the knees.
    _capsule(visual_root, 0.31, 1.55, Vector3(0,1.22,0), Vector3(0,0,0), flesh)
    _sphere(visual_root, 0.39, Vector3(0,2.05,-0.035), Vector3(0.86,1.18,0.82), wet_flesh)
    _sphere(visual_root, 0.22, Vector3(0,1.76,-0.30), Vector3(1.18,0.72,0.68), void_mat)
    _sphere(visual_root, 0.20, Vector3(0,2.13,-0.34), Vector3(0.92,0.72,0.55), flesh)
    for side in [-1.0, 1.0]:
        var eye := _sphere(visual_root, 0.052, Vector3(side * 0.145,2.15,-0.66), Vector3(0.85,1.0,0.8), eye_mat)
        eye_meshes.append(eye)
        # Thin, crooked legs.
        _capsule(visual_root, 0.12, 0.92, Vector3(side * 0.19,0.43,0.015), Vector3(0,0,side * -0.10), flesh)
        _sphere(visual_root, 0.13, Vector3(side * 0.20,0.09,-0.13), Vector3(0.9,0.55,1.65), wet_flesh)

    left_arm = Node3D.new()
    left_arm.position = Vector3(-0.31,1.58,0)
    visual_root.add_child(left_arm)
    right_arm = Node3D.new()
    right_arm.position = Vector3(0.31,1.58,0)
    visual_root.add_child(right_arm)
    for pair in [[left_arm,-1.0],[right_arm,1.0]]:
        var arm: Node3D = pair[0]
        var side: float = pair[1]
        _capsule(arm,0.135,1.38,Vector3(side * 0.13,-0.48,0.0),Vector3(0,0,side * -0.25),flesh)
        _sphere(arm,0.15,Vector3(side * 0.25,-1.08,-0.015),Vector3(0.85,0.8,0.8),wet_flesh)
        for finger in range(4):
            var fx := (float(finger) - 1.5) * 0.075
            _capsule(arm,0.027,0.38,Vector3(side * 0.25 + fx,-1.31,-0.055),Vector3(0,0,side * (0.12 + fx)),flesh)
    # A broken, rib-like chest detail catches the flashlight for a split second.
    for rib in range(3):
        _capsule(visual_root,0.018,0.48,Vector3(0,1.0 + rib * 0.13,-0.29),Vector3(0,0,PI * 0.5),wet_flesh)

    patrol_points = [
        global_position + Vector3(-8,0,1),
        global_position + Vector3(-7,0,9),
        global_position + Vector3(1,0,10),
        global_position + Vector3(0,0,1)
    ]
    last_known_position = global_position
    last_player_position = target.global_position if is_instance_valid(target) else global_position
    var growl_stream := AudioStreamGenerator.new()
    growl_stream.mix_rate = 22050.0
    growl_stream.buffer_length = 0.3
    growl_player = AudioStreamPlayer3D.new()
    growl_player.stream = growl_stream
    growl_player.volume_db = -38.0
    growl_player.max_distance = 28.0
    growl_player.unit_size = 5.0
    add_child(growl_player)
    growl_player.play()
    growl_playback = growl_player.get_stream_playback() as AudioStreamGeneratorPlayback

func _feed_growl(distance: float) -> void:
    if not is_instance_valid(growl_playback) or not is_instance_valid(growl_player):
        return
    var proximity := clampf(1.0 - distance / 24.0, 0.0, 1.0)
    growl_player.volume_db = lerpf(-42.0,-11.0,proximity)
    var frames := growl_playback.get_frames_available()
    for i in range(frames):
        var t := float(growl_sample_index) / 22050.0
        var pulse := 0.55 + 0.45 * sin(t * TAU * 0.72)
        var low := sin(t * TAU * (34.0 + proximity * 17.0)) * 0.10
        var throat := sin(t * TAU * (61.0 + sin(t * 1.7) * 4.0)) * 0.045
        var breath := sin(t * TAU * 4.2) * 0.018
        var noise := randf_range(-0.012,0.012)
        var sample := clampf((low + throat + breath + noise) * pulse * proximity, -0.22, 0.22)
        growl_playback.push_frame(Vector2(sample,sample))
        growl_sample_index += 1

func _can_see_player(distance: float) -> bool:
    if distance > 22.0:
        return false
    var from := global_position + Vector3.UP * 1.95
    var to := target.global_position + Vector3.UP * 1.25
    var query := PhysicsRayQueryParameters3D.create(from,to)
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return hit.is_empty() or hit.get("collider") == target

func _move_toward_point(destination: Vector3, delta: float, move_speed: float) -> void:
    var offset := destination - global_position
    offset.y = 0.0
    if offset.length() < 0.2:
        velocity.x = move_toward(velocity.x,0.0,move_speed * 2.0)
        velocity.z = move_toward(velocity.z,0.0,move_speed * 2.0)
        return
    var direction := offset.normalized()
    # Short forward probe: slide around corners instead of grinding against a wall.
    var probe := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, global_position + Vector3.UP * 0.8 + direction * 1.15)
    probe.exclude = [get_rid()]
    var obstruction := get_world_3d().direct_space_state.intersect_ray(probe)
    if not obstruction.is_empty():
        var side := Vector3(-direction.z,0.0,direction.x)
        var left_probe := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8,global_position + Vector3.UP * 0.8 + side * 1.3)
        left_probe.exclude = [get_rid()]
        var right_probe := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8,global_position + Vector3.UP * 0.8 - side * 1.3)
        right_probe.exclude = [get_rid()]
        var left_blocked := not get_world_3d().direct_space_state.intersect_ray(left_probe).is_empty()
        var right_blocked := not get_world_3d().direct_space_state.intersect_ray(right_probe).is_empty()
        if left_blocked and not right_blocked:
            direction = -side
        elif right_blocked and not left_blocked:
            direction = side
        else:
            direction = side if sin(animation_clock * 2.0) > 0.0 else -side
    velocity.x = direction.x * move_speed
    velocity.z = direction.z * move_speed
    var facing := Vector3(destination.x,global_position.y,destination.z)
    if global_position.distance_to(facing) > 0.1:
        look_at(facing,Vector3.UP)

func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        return
    animation_clock += delta
    attack_cooldown = maxf(0.0,attack_cooldown - delta)
    alert_time = maxf(0.0,alert_time - delta)
    search_time = maxf(0.0,search_time - delta)
    hunt_memory = maxf(0.0,hunt_memory - delta)
    lunge_timer = maxf(0.0,lunge_timer - delta)

    var offset := target.global_position - global_position
    offset.y = 0.0
    var distance := offset.length()
    _feed_growl(distance)
    var visible := _can_see_player(distance)
    var player_moving := target.global_position.distance_to(last_player_position) > 0.025
    last_player_position = target.global_position
    var sprinting := bool(target.get("sprinting"))
    var flashlight_active := bool(target.get("flashlight_on"))
    var hears_player := distance < (18.0 if sprinting else 7.0) and player_moving
    if sprinting:
        hears_player = distance < 22.0
    if state == HuntState.LUNGE and lunge_timer > 0.0:
        pass
    elif visible:
        state = HuntState.HUNT
        hunt_memory = 7.0
        alert_time = 5.0
        last_known_position = target.global_position
    elif hears_player:
        state = HuntState.INVESTIGATE
        alert_time = 5.0
        last_known_position = target.global_position
    elif hunt_memory > 0.0:
        state = HuntState.SEARCH
        search_time = maxf(search_time,2.0)

    var destination := global_position
    var current_speed := speed
    match state:
        HuntState.HUNT:
            destination = target.global_position
            current_speed = speed * (1.42 if sprinting else 1.18)
            if distance < 8.0:
                current_speed *= 1.12
        HuntState.INVESTIGATE:
            destination = last_known_position
            current_speed = speed * 0.92
            if global_position.distance_to(destination) < 1.0:
                state = HuntState.SEARCH
                search_time = 4.0
        HuntState.SEARCH:
            destination = last_known_position + Vector3(sin(animation_clock * 1.7) * 2.2,0.0,cos(animation_clock * 1.3) * 2.2)
            current_speed = speed * 0.68
            if search_time <= 0.0 and hunt_memory <= 0.0:
                state = HuntState.PATROL
        _:
            if patrol_points.size() > 0:
                destination = patrol_points[patrol_index]
                current_speed = speed * 0.52
                if global_position.distance_to(destination) < 1.0:
                    patrol_index = (patrol_index + 1) % patrol_points.size()
                    destination = patrol_points[patrol_index]

    if is_instance_valid(game_ref):
        current_speed += float(game_ref.get("level_index") - 1) * 0.22
    if flashlight_active and visible and distance < 7.0:
        current_speed *= 0.90
    if state == HuntState.HUNT and distance < 4.5 and attack_cooldown <= 0.0:
        state = HuntState.LUNGE
        lunge_timer = 0.62
        attack_cooldown = 1.7
    if state == HuntState.LUNGE:
        current_speed = speed * 3.5
        destination = target.global_position
        if lunge_timer <= 0.0 and distance < attack_distance + 1.0:
            if game_ref and game_ref.has_method("player_caught"):
                game_ref.player_caught()

    _move_toward_point(destination,delta,current_speed)
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    move_and_slide()

    if is_instance_valid(visual_root):
        var hunt_pose := 0.28 if state == HuntState.HUNT or state == HuntState.LUNGE else 0.0
        visual_root.rotation.x = lerpf(visual_root.rotation.x,-hunt_pose + sin(animation_clock * 3.4) * 0.045,delta * 5.0)
        visual_root.position.y = sin(animation_clock * (8.0 if state == HuntState.HUNT else 3.0)) * 0.035
    if is_instance_valid(left_arm):
        left_arm.rotation.z = sin(animation_clock * 5.0) * 0.13 + (0.35 if state == HuntState.HUNT else 0.0)
    if is_instance_valid(right_arm):
        right_arm.rotation.z = -sin(animation_clock * 5.0) * 0.13 - (0.35 if state == HuntState.HUNT else 0.0)
    for eye in eye_meshes:
        eye.visible = distance < 10.0 or state == HuntState.HUNT
