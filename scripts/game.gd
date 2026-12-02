extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const ENEMY_SCRIPT = preload("res://scripts/enemy.gd")
const JOYSTICK_SCRIPT = preload("res://scripts/virtual_joystick.gd")
var player: PlayerController
var enemy: Stalker
var hud: CanvasLayer
var fuses := 0
var total_fuses := 3
var game_over := false
var won := false
var objective_label: Label
var status_label: Label
var message_label: Label
var threat_label: Label
var exit_area: Area3D
var fuse_nodes: Array[Node3D] = []
var menu_layer: CanvasLayer
var paused := false
var best_escape_time := 0.0
var run_started_at := 0.0
var level_index := 1
var total_levels := 3
var level_root: Node3D
var best_level_reached := 1
var flicker_lights: Array[OmniLight3D] = []
var ambience_clock := 0.0
var ambience_player: AudioStreamPlayer
var ambience_playback: AudioStreamGeneratorPlayback
var ambience_sample_index := 0

func _ready() -> void:
    randomize()
    var saved_settings := ConfigFile.new()
    if saved_settings.load("user://backrooms_settings.cfg") == OK:
        var saved_volume := float(saved_settings.get_value("audio","master_volume",0.8))
        AudioServer.set_bus_volume_db(0,linear_to_db(maxf(saved_volume,0.001)))
    if not InputMap.has_action("sprint"):
        InputMap.add_action("sprint")
    _load_progress()
    if OS.get_cmdline_user_args().has("--smoke-test"):
        _start_game()
        get_tree().create_timer(5.0).timeout.connect(get_tree().quit)
    else:
        _build_main_menu()

func _make_menu_button(parent: Control, caption: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(280, 58)
    button.add_theme_font_size_override("font_size", 20)
    button.add_theme_color_override("font_color", Color(0.94, 0.88, 0.69))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.10, 0.095, 0.07, 0.94)
    normal.border_color = Color(0.52, 0.43, 0.22, 0.9)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(7)
    normal.content_margin_left = 18
    normal.content_margin_right = 18
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.19, 0.16, 0.10, 0.98)
    hover.border_color = Color(0.86, 0.70, 0.34)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", hover)
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _build_main_menu() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    menu_layer = CanvasLayer.new()
    add_child(menu_layer)
    var background := ColorRect.new()
    background.color = Color(0.018, 0.019, 0.015, 1.0)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_layer.add_child(background)
    var glow := ColorRect.new()
    glow.color = Color(0.20, 0.17, 0.08, 0.16)
    glow.anchor_left = 0.0
    glow.anchor_right = 1.0
    glow.anchor_top = 0.0
    glow.anchor_bottom = 0.42
    background.add_child(glow)
    var content := VBoxContainer.new()
    content.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    content.position = Vector2(-170, -280)
    content.custom_minimum_size = Vector2(340, 560)
    content.add_theme_constant_override("separation", 16)
    menu_layer.add_child(content)
    var eyebrow := Label.new()
    eyebrow.text = "A FIRST-PERSON SURVIVAL HORROR"
    eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    eyebrow.add_theme_font_size_override("font_size", 12)
    eyebrow.add_theme_color_override("font_color", Color(0.67, 0.57, 0.34))
    content.add_child(eyebrow)
    var title := Label.new()
    title.text = "BACKROOMS"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 43)
    title.add_theme_color_override("font_color", Color(0.91, 0.83, 0.58))
    content.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "THE INFINITE"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 19)
    subtitle.add_theme_color_override("font_color", Color(0.72, 0.67, 0.52))
    content.add_child(subtitle)
    var gap := Control.new()
    gap.custom_minimum_size.y = 22
    content.add_child(gap)
    _make_menu_button(content, "NEW GAME", _start_game)
    _make_menu_button(content, "CONTINUE", _continue_game)
    _make_menu_button(content, "HOW TO SURVIVE", _show_instructions)
    _make_menu_button(content, "SETTINGS", _show_settings)
    var footer := Label.new()
    footer.text = "BEST UNLOCKED: LEVEL %02d   •   FIND CELLS. ESCAPE." % best_level_reached
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    footer.add_theme_font_size_override("font_size", 12)
    footer.add_theme_color_override("font_color", Color(0.48, 0.46, 0.39))
    content.add_child(footer)

func _show_settings() -> void:
    var config := ConfigFile.new()
    config.load("user://backrooms_settings.cfg")
    var current_sensitivity := float(config.get_value("controls","look_sensitivity",0.0032))
    var current_volume := float(config.get_value("audio","master_volume",0.8))
    var dialog := AcceptDialog.new()
    dialog.title = "GAME SETTINGS"
    dialog.ok_button_text = "SAVE & CLOSE"
    dialog.min_size = Vector2i(430,300)
    var panel := VBoxContainer.new()
    panel.position = Vector2(18,18)
    panel.size = Vector2(390,230)
    panel.add_theme_constant_override("separation",12)
    var sensitivity_label := Label.new()
    sensitivity_label.text = "CAMERA SENSITIVITY  %.3f" % current_sensitivity
    panel.add_child(sensitivity_label)
    var sensitivity_slider := HSlider.new()
    sensitivity_slider.min_value = 0.0015
    sensitivity_slider.max_value = 0.0060
    sensitivity_slider.step = 0.0001
    sensitivity_slider.value = current_sensitivity
    sensitivity_slider.value_changed.connect(func(value: float):
        current_sensitivity = value
        sensitivity_label.text = "CAMERA SENSITIVITY  %.3f" % value
    )
    panel.add_child(sensitivity_slider)
    var volume_label := Label.new()
    volume_label.text = "MASTER VOLUME  %d%%" % int(current_volume * 100.0)
    panel.add_child(volume_label)
    var volume_slider := HSlider.new()
    volume_slider.min_value = 0.0
    volume_slider.max_value = 1.0
    volume_slider.step = 0.05
    volume_slider.value = current_volume
    volume_slider.value_changed.connect(func(value: float):
        current_volume = value
        volume_label.text = "MASTER VOLUME  %d%%" % int(value * 100.0)
        AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value,0.001)))
    )
    panel.add_child(volume_slider)
    dialog.add_child(panel)
    dialog.confirmed.connect(func():
        config.set_value("controls","look_sensitivity",current_sensitivity)
        config.set_value("audio","master_volume",current_volume)
        config.save("user://backrooms_settings.cfg")
        if is_instance_valid(player):
            player.look_sensitivity = current_sensitivity
            player.mouse_sensitivity = current_sensitivity * 0.625
        AudioServer.set_bus_volume_db(0,linear_to_db(maxf(current_volume,0.001)))
    )
    menu_layer.add_child(dialog)
    dialog.popup_centered()

func _show_instructions() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "SURVIVAL GUIDE"
    dialog.dialog_text = "Collect all 3 power cells to unlock the exit.\n\nUse the left touch controls to move. Swipe the right side to look around.\nTap LIGHT to toggle your flashlight. Keep an eye on your battery.\n\nThe Stalker hears you. Keep moving and watch the corners."
    dialog.ok_button_text = "UNDERSTOOD"
    menu_layer.add_child(dialog)
    dialog.popup_centered(Vector2i(440, 300))

func _continue_game() -> void:
    _start_game(true)

func _start_game(from_save := false) -> void:
    if is_instance_valid(menu_layer):
        menu_layer.queue_free()
    menu_layer = null
    game_over = false
    won = false
    paused = false
    fuses = 0
    run_started_at = Time.get_ticks_msec() / 1000.0
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _load_progress()
    level_index = clampi(best_level_reached, 1, total_levels) if from_save else 1
    _start_ambience()
    _create_level()

func _create_level() -> void:
    level_root = Node3D.new()
    level_root.name = "Level_%02d" % level_index
    add_child(level_root)
    _build_environment()
    _spawn_player()
    _spawn_items()
    _spawn_enemy()
    _build_exit()
    if not is_instance_valid(hud):
        _build_hud()
    else:
        _update_hud()
    var chapter_intro := "YOU FELL THROUGH THE WALL. THE LIGHTS NEVER STOP BUZZING."
    if level_index == 2:
        chapter_intro = "THE HUM IS GONE. SOMETHING IS MOVING IN THE DARK."
    elif level_index == 3:
        chapter_intro = "THE WALLS ARE BLEEDING STATIC. IT KNOWS YOU ARE HERE."
    _show_message("CHAPTER %02d\\n%s\\nFIND 3 CELLS. REACH THE EXIT." % [level_index,chapter_intro], 6.0)

func _start_ambience() -> void:
    if is_instance_valid(ambience_player):
        ambience_player.queue_free()
    var stream := AudioStreamGenerator.new()
    stream.mix_rate = 22050.0
    stream.buffer_length = 0.45
    ambience_player = AudioStreamPlayer.new()
    ambience_player.stream = stream
    ambience_player.volume_db = -25.0
    add_child(ambience_player)
    ambience_player.play()
    ambience_playback = ambience_player.get_stream_playback() as AudioStreamGeneratorPlayback
    ambience_sample_index = 0

func _feed_ambience() -> void:
    if not is_instance_valid(ambience_player) or not ambience_player.playing or not is_instance_valid(ambience_playback):
        return
    var frames := ambience_playback.get_frames_available()
    for i in range(frames):
        var t := float(ambience_sample_index) / 22050.0
        var tone := sin(t * TAU * 43.0) * 0.045 + sin(t * TAU * 57.0) * 0.022 + sin(t * TAU * 86.0) * 0.012
        var pulse := 0.72 + sin(t * TAU * 0.18) * 0.20
        var sample := clampf((tone * pulse) + randf_range(-0.004, 0.004), -0.12, 0.12)
        ambience_playback.push_frame(Vector2(sample, sample))
        ambience_sample_index += 1

func _load_progress() -> void:
    var data := ConfigFile.new()
    if data.load("user://backrooms_progress.cfg") == OK:
        best_level_reached = int(data.get_value("progress", "best_level", 1))

func _save_progress() -> void:
    var data := ConfigFile.new()
    data.set_value("progress", "best_level", best_level_reached)
    data.set_value("progress", "last_unlocked_level", best_level_reached)
    data.save("user://backrooms_progress.cfg")

func _material(color: Color, roughness := 0.9) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collision := true) -> MeshInstance3D:
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    mesh_instance.material_override = mat
    parent.add_child(mesh_instance)
    if collision:
        var body := StaticBody3D.new()
        body.position = pos
        var shape_node := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        shape_node.shape = shape
        body.add_child(shape_node)
        parent.add_child(body)
    return mesh_instance

func _instantiate_visual_asset(path: String, pos: Vector3, yaw := 0.0, scale_value := Vector3.ONE) -> Node3D:
    var packed := ResourceLoader.load(path) as PackedScene
    if packed == null:
        return null
    var instance := packed.instantiate() as Node3D
    if instance == null:
        return null
    instance.position = pos
    instance.rotation.y = yaw
    instance.scale = scale_value
    level_root.add_child(instance)
    return instance

func _tile_asset_grid(path: String, start: Vector3, columns: int, rows: int, spacing: float, scale_value: Vector3) -> void:
    for x in range(columns):
        for z in range(rows):
            _instantiate_visual_asset(path, start + Vector3(float(x) * spacing, 0.0, float(z) * spacing), 0.0, scale_value)

func _place_wall_asset(pos: Vector3, size: Vector3) -> void:
    var horizontal := size.x >= size.z
    var length := size.x if horizontal else size.z
    var count := maxi(1, ceili(length / 2.0))
    for i in range(count):
        var offset := (float(i) - float(count - 1) * 0.5) * 2.0
        var piece_pos := pos + (Vector3(offset, -0.02, 0.0) if horizontal else Vector3(0.0, -0.02, offset))
        _instantiate_visual_asset("res://assets/backrooms_wall.glb", piece_pos, 0.0 if horizontal else PI * 0.5, Vector3(1.0, 1.25, 1.0))

func _build_environment() -> void:
    var floor_color := Color(0.36, 0.34, 0.22)
    var wall_color := Color(0.56, 0.53, 0.34)
    var ceiling_color := Color(0.43, 0.41, 0.29)
    if level_index == 2:
        floor_color = Color(0.16, 0.25, 0.22)
        wall_color = Color(0.27, 0.43, 0.35)
        ceiling_color = Color(0.22, 0.31, 0.27)
    elif level_index == 3:
        floor_color = Color(0.22, 0.13, 0.12)
        wall_color = Color(0.40, 0.22, 0.18)
        ceiling_color = Color(0.27, 0.16, 0.15)
    var floor_mat := _material(floor_color)
    var wall_mat := _material(wall_color)
    var ceiling_mat := _material(ceiling_color)
    var wall_noise := FastNoiseLite.new()
    wall_noise.frequency = 0.045
    wall_noise.fractal_octaves = 3
    var wall_texture := NoiseTexture2D.new()
    wall_texture.width = 256
    wall_texture.height = 256
    wall_texture.noise = wall_noise
    wall_mat.albedo_texture = wall_texture
    wall_mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
    var floor_noise := FastNoiseLite.new()
    floor_noise.frequency = 0.075
    var floor_texture := NoiseTexture2D.new()
    floor_texture.width = 256
    floor_texture.height = 256
    floor_texture.noise = floor_noise
    floor_mat.albedo_texture = floor_texture
    floor_mat.uv1_scale = Vector3(4.0, 4.0, 4.0)
    flicker_lights.clear()
    var trim_mat := _material(Color(0.28, 0.26, 0.18))
    var floor_visual := _box(level_root, Vector3(42, 0.3, 42), Vector3(0, -0.18, 0), floor_mat)
    floor_visual.visible = false
    _tile_asset_grid("res://assets/backrooms_carpet.glb", Vector3(-18.0, -0.12, -18.0), 7, 7, 6.0, Vector3(3.0, 1.0, 3.0))
    var ceiling_visual := _box(level_root, Vector3(42, 0.25, 42), Vector3(0, 3.55, 0), ceiling_mat)
    ceiling_visual.visible = false
    _tile_asset_grid("res://assets/backrooms_fluorescent_ceiling.glb", Vector3(-16.0, 3.30, -16.0), 5, 5, 8.0, Vector3(4.0, 1.0, 4.0))
    # A connected maze-like floor plan with open sightlines and multiple turns.
    var walls := [
        [Vector3(0,1.7,-20),Vector3(42,3.4,0.35)],[Vector3(0,1.7,20),Vector3(42,3.4,0.35)],
        [Vector3(-20,1.7,0),Vector3(0.35,3.4,40)],[Vector3(20,1.7,0),Vector3(0.35,3.4,40)],
        [Vector3(-8,1.7,-11),Vector3(0.35,3.4,17)],[Vector3(4,1.7,-12),Vector3(0.35,3.4,16)],
        [Vector3(11,1.7,-4),Vector3(18,3.4,0.35)],[Vector3(-12,1.7,5),Vector3(15,3.4,0.35)],
        [Vector3(0,1.7,10),Vector3(0.35,3.4,14)],[Vector3(8,1.7,12),Vector3(0.35,3.4,13)],
        [Vector3(-3,1.7,-2),Vector3(11,3.4,0.35)],[Vector3(14,1.7,5),Vector3(0.35,3.4,12)],
        [Vector3(-15,1.7,-14),Vector3(9,3.4,0.35)],[Vector3(1,1.7,17),Vector3(12,3.4,0.35)]
    ]
    for item in walls:
        var collision_wall := _box(level_root, item[1], item[0], wall_mat)
        collision_wall.visible = false
        _place_wall_asset(item[0], item[1])
    # Each chapter changes the geometry, not only the color palette.
    if level_index == 2:
        for p in [Vector3(-14,1.55,-8),Vector3(-2,1.55,-15),Vector3(10,1.55,-9),Vector3(15,1.55,9),Vector3(-7,1.55,14)]:
            _box(level_root,Vector3(0.72,3.1,0.72),p,wall_mat)
        for z in [-12.0,0.0,12.0]:
            _box(level_root,Vector3(27,0.22,0.22),Vector3(0,2.85,z),trim_mat)
        for x in [-16.0,16.0]:
            _box(level_root,Vector3(0.22,0.22,27),Vector3(x,2.72,0),trim_mat)
    elif level_index == 3:
        for p in [Vector3(-13,1.5,-4),Vector3(-4,1.5,-13),Vector3(7,1.5,-8),Vector3(13,1.5,4),Vector3(2,1.5,13),Vector3(-12,1.5,13)]:
            _box(level_root,Vector3(1.0,3.0,1.0),p,wall_mat)
        for p in [Vector3(-7,1.25,2),Vector3(8,1.25,10),Vector3(13,1.25,-13)]:
            _box(level_root,Vector3(4.0,2.5,0.35),p,trim_mat)
        _box(level_root,Vector3(0.25,3.0,24),Vector3(0,1.5,0),wall_mat)
    # Fluorescent ceiling panels and distant light pools.
    for x in range(-16, 17, 8):
        for z in range(-16, 17, 8):
            var panel := _box(level_root, Vector3(2.2,0.06,1.0), Vector3(x,3.39,z), _material(Color(0.82,0.78,0.53)), false)
            var light := OmniLight3D.new()
            light.position = Vector3(x,3.05,z)
            light.light_color = Color(1.0,0.84,0.57) if level_index == 1 else (Color(0.54,0.86,0.72) if level_index == 2 else Color(0.95,0.48,0.34))
            light.light_energy = 0.65
            light.omni_range = 7.5
            level_root.add_child(light)
            flicker_lights.append(light)
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.38,0.34,0.23)
    env.ambient_light_energy = 0.35
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color(0.55,0.49,0.31) if level_index == 1 else (Color(0.28,0.47,0.40) if level_index == 2 else Color(0.48,0.24,0.20))
    env.fog_density = 0.025
    world_env.environment = env
    level_root.add_child(world_env)

func _spawn_player() -> void:
    player = PLAYER_SCRIPT.new()
    player.position = Vector3(-16,0.1,-16) if level_index == 1 else (Vector3(16,0.1,-16) if level_index == 2 else Vector3(16,0.1,16))
    player.game_ref = self
    level_root.add_child(player)

func _spawn_items() -> void:
    var positions: Array[Vector3]
    if level_index == 1:
        positions = [Vector3(14,0.6,-15),Vector3(-15,0.6,12),Vector3(15,0.6,15)]
    elif level_index == 2:
        positions = [Vector3(15,0.6,12),Vector3(-14,0.6,-15),Vector3(12,0.6,-15)]
    else:
        positions = [Vector3(-15,0.6,-12),Vector3(15,0.6,13),Vector3(14,0.6,-14)]
    for p in positions:
        var item := Area3D.new()
        item.position = p
        item.set_script(null)
        var mesh_instance := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(0.38,0.55,0.18)
        mesh_instance.mesh = mesh
        var mat := _material(Color(0.08,0.8,0.55),0.35)
        mat.emission_enabled = true
        mat.emission = Color(0.02,0.6,0.35)
        mat.emission_energy_multiplier = 2.0
        mesh_instance.material_override = mat
        item.add_child(mesh_instance)
        var area_shape := CollisionShape3D.new()
        var sphere := SphereShape3D.new()
        sphere.radius = 1.2
        area_shape.shape = sphere
        item.add_child(area_shape)
        item.body_entered.connect(_on_fuse_touched.bind(item))
        level_root.add_child(item)
        fuse_nodes.append(item)

func _on_fuse_touched(body: Node3D, item: Node3D) -> void:
    if body != player or not is_instance_valid(item) or game_over:
        return
    fuses += 1
    player.add_battery(18.0)
    item.queue_free()
    fuse_nodes.erase(item)
    _update_hud()
    _show_message("POWER CELL RECOVERED  •  %d / %d" % [fuses,total_fuses], 2.5)
    if fuses == total_fuses:
        _show_message("EXIT POWER RESTORED. FIND THE GREEN EXIT.", 4.0)

func _spawn_enemy() -> void:
    enemy = ENEMY_SCRIPT.new()
    enemy.position = Vector3(15,0.1,-15) if level_index == 1 else (Vector3(-15,0.1,15) if level_index == 2 else Vector3(15,0.1,-15))
    enemy.target = player
    enemy.game_ref = self
    level_root.add_child(enemy)

func _build_exit() -> void:
    var exit_mat := _material(Color(0.02,0.32,0.18))
    exit_mat.emission_enabled = true
    exit_mat.emission = Color(0.0,0.65,0.28)
    exit_mat.emission_energy_multiplier = 1.6
    _box(level_root, Vector3(2.2,2.7,0.22), Vector3(-17,1.35,17), exit_mat, false)
    exit_area = Area3D.new()
    exit_area.position = Vector3(-17,1.0,15.8)
    var shape_node := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(3.0,2.8,2.0)
    shape_node.shape = shape
    exit_area.add_child(shape_node)
    exit_area.body_entered.connect(_on_exit_reached)
    level_root.add_child(exit_area)

func _on_exit_reached(body: Node3D) -> void:
    if body == player and not game_over:
        if fuses >= total_fuses:
            if level_index < total_levels:
                _advance_level()
            else:
                won = true
                game_over = true
                if is_instance_valid(player):
                    player.set_physics_process(false)
                if is_instance_valid(enemy):
                    enemy.set_physics_process(false)
                best_level_reached = maxi(best_level_reached, total_levels + 1)
                _save_progress()
                _end_screen("YOU ESCAPED", "ALL 3 LEVELS CLEARED")
        else:
            _show_message("THE EXIT IS LOCKED. %d POWER CELLS LEFT." % (total_fuses-fuses), 2.5)

func player_caught() -> void:
    if game_over:
        return
    game_over = true
    if is_instance_valid(player):
        player.set_physics_process(false)
    if is_instance_valid(enemy):
        enemy.set_physics_process(false)
    _end_screen("CAUGHT", "THE BACKROOMS KEEP WHAT THEY FIND")

func _advance_level() -> void:
    level_index += 1
    best_level_reached = maxi(best_level_reached, level_index)
    _save_progress()
    fuses = 0
    game_over = false
    won = false
    if is_instance_valid(level_root):
        level_root.queue_free()
    await get_tree().process_frame
    fuse_nodes.clear()
    _create_level()

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(root)
    objective_label = Label.new()
    objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    objective_label.position = Vector2(26,22)
    objective_label.add_theme_font_size_override("font_size",24)
    objective_label.add_theme_color_override("font_color",Color(0.92,0.86,0.62))
    root.add_child(objective_label)
    status_label = Label.new()
    status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    status_label.position = Vector2(26,58)
    status_label.add_theme_font_size_override("font_size",18)
    status_label.add_theme_color_override("font_color",Color(0.72,0.9,0.75))
    root.add_child(status_label)
    message_label = Label.new()
    message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    message_label.anchor_left = 0.1
    message_label.anchor_right = 0.9
    message_label.anchor_top = 0.16
    message_label.anchor_bottom = 0.24
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size",22)
    message_label.add_theme_color_override("font_color",Color(1.0,0.9,0.66))
    root.add_child(message_label)
    threat_label = Label.new()
    threat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    threat_label.anchor_left = 0.25
    threat_label.anchor_right = 0.75
    threat_label.anchor_top = 0.78
    threat_label.anchor_bottom = 0.84
    threat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    threat_label.add_theme_font_size_override("font_size", 18)
    threat_label.add_theme_color_override("font_color", Color(0.95,0.12,0.08,0.0))
    root.add_child(threat_label)
    _update_hud()
    var joystick: Control = JOYSTICK_SCRIPT.new()
    joystick.name = "VirtualJoystick"
    joystick.anchor_left = 0.0
    joystick.anchor_top = 1.0
    joystick.anchor_right = 0.0
    joystick.anchor_bottom = 1.0
    joystick.offset_left = 24.0
    joystick.offset_top = -198.0
    joystick.offset_right = 200.0
    joystick.offset_bottom = -22.0
    joystick.vector_changed.connect(player.set_virtual_move)
    root.add_child(joystick)

    var look_hint := Label.new()
    look_hint.text = "DRAG TO LOOK"
    look_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    look_hint.anchor_left = 0.5
    look_hint.anchor_right = 1.0
    look_hint.anchor_top = 1.0
    look_hint.anchor_bottom = 1.0
    look_hint.offset_left = 30.0
    look_hint.offset_top = -34.0
    look_hint.offset_right = -24.0
    look_hint.offset_bottom = -12.0
    look_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    look_hint.add_theme_font_size_override("font_size", 11)
    look_hint.add_theme_color_override("font_color", Color(0.86,0.82,0.68,0.55))
    root.add_child(look_hint)

    _add_hud_button(root,"LIGHT",Vector2(-174,-112),Vector2(-28,-28),_on_flashlight_button)
    var run_button := _make_hud_button(root,"RUN",Vector2(-174,-194),Vector2(-28,-110))
    run_button.button_down.connect(func(): Input.action_press("sprint"))
    run_button.button_up.connect(func(): Input.action_release("sprint"))
    var pause_button := _make_hud_button(root,"Ⅱ",Vector2(-82,24),Vector2(-24,82))
    pause_button.anchor_top = 0.0
    pause_button.anchor_bottom = 0.0
    pause_button.pressed.connect(_toggle_pause)

func _make_hud_button(root: Control, caption: String, top_left: Vector2, bottom_right: Vector2) -> Button:
    var button := Button.new()
    button.text = caption
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.offset_left = top_left.x
    button.offset_top = top_left.y
    button.offset_right = bottom_right.x
    button.offset_bottom = bottom_right.y
    button.add_theme_font_size_override("font_size", 16)
    button.add_theme_color_override("font_color", Color(0.95,0.90,0.76))
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.035,0.04,0.03,0.76)
    normal.border_color = Color(0.72,0.65,0.45,0.72)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(14)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.19,0.16,0.10,0.92)
    button.add_theme_stylebox_override("normal",normal)
    button.add_theme_stylebox_override("hover",hover)
    button.add_theme_stylebox_override("pressed",hover)
    root.add_child(button)
    return button

func _add_hud_button(root: Control, caption: String, top_left: Vector2, bottom_right: Vector2, callback: Callable) -> void:
    var button := _make_hud_button(root,caption,top_left,bottom_right)
    button.pressed.connect(callback)

func _on_flashlight_button() -> void:
    if is_instance_valid(player):
        player.toggle_flashlight()

func _update_hud() -> void:
    if not is_instance_valid(objective_label):
        return
    objective_label.text = "BACKROOMS  /  LEVEL %02d" % level_index
    status_label.text = "CELLS  %d/%d     BATTERY  %d%%     STAMINA  %d%%" % [fuses,total_fuses,int(player.battery),int(player.stamina)]

func _process(delta: float) -> void:
    ambience_clock += delta
    _feed_ambience()
    for light in flicker_lights:
        if is_instance_valid(light):
            if randf() < 0.002:
                light.light_energy = 0.08
            else:
                light.light_energy = lerpf(light.light_energy, 0.62, delta * 7.0) + sin(ambience_clock * 8.0 + light.position.x) * 0.008
    if player and is_instance_valid(status_label) and not game_over:
        _update_hud()
        if is_instance_valid(enemy) and is_instance_valid(threat_label):
            var threat_distance := player.global_position.distance_to(enemy.global_position)
            if threat_distance < 9.0:
                threat_label.text = "IT IS CLOSE  •  KEEP MOVING"
                threat_label.add_theme_color_override("font_color",Color(1.0,0.12,0.08,clampf((9.0 - threat_distance) / 5.0,0.25,1.0)))
            else:
                threat_label.text = ""

func _show_message(value: String, duration: float) -> void:
    if is_instance_valid(message_label):
        message_label.text = value
        await get_tree().create_timer(duration).timeout
        if is_instance_valid(message_label) and message_label.text == value:
            message_label.text = ""

func _end_screen(title: String, subtitle: String) -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var panel := ColorRect.new()
    panel.color = Color(0.01,0.012,0.01,0.92)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(panel)
    var label := Label.new()
    label.text = title + "\n" + subtitle + "\n\nTap / press Enter to restart"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    label.add_theme_font_size_override("font_size",34)
    label.add_theme_color_override("font_color",Color(0.9,0.83,0.63))
    panel.add_child(label)
    set_process_input(true)

func _toggle_pause() -> void:
    if game_over:
        return
    paused = not paused
    get_tree().paused = paused
    if paused:
        _show_pause_overlay()
    else:
        _remove_pause_overlay()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func _show_pause_overlay() -> void:
    var overlay := ColorRect.new()
    overlay.name = "PauseOverlay"
    overlay.color = Color(0.01, 0.012, 0.01, 0.88)
    overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(overlay)
    var panel := VBoxContainer.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-150, -125)
    panel.custom_minimum_size = Vector2(300, 250)
    panel.add_theme_constant_override("separation", 14)
    overlay.add_child(panel)
    var title := Label.new()
    title.text = "PAUSED"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 34)
    title.add_theme_color_override("font_color", Color(0.92, 0.84, 0.61))
    panel.add_child(title)
    _make_menu_button(panel, "RESUME", _toggle_pause)
    _make_menu_button(panel, "RESTART", _restart_game)
    _make_menu_button(panel, "MAIN MENU", _return_to_menu)

func _remove_pause_overlay() -> void:
    if is_instance_valid(hud):
        var overlay := hud.get_node_or_null("PauseOverlay")
        if overlay:
            overlay.queue_free()

func _restart_game() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()

func _return_to_menu() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not game_over:
        _toggle_pause()
    elif game_over and (event is InputEventScreenTouch or (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER)):
        _restart_game()
