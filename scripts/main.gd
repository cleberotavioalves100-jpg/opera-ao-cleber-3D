extends Node3D

const JoystickScript = preload("res://scripts/virtual_joystick.gd")
const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")

var player
var enemies := []
var score := 0
var lives := 5
var spawn_timer := 0.0
var game_over := false
var score_label: Label
var life_label: Label
var ammo_label: Label
var health_bar: ProgressBar
var shield_bar: ProgressBar
var stamina_bar: ProgressBar
var selected_character := 2
var selected_weapon := 0
var audio_player: AudioStreamPlayer
var message_label: Label
var touch_move := Vector2.ZERO
var fire_pressed := false
var ui_layer: CanvasLayer
var game_over_overlay: ColorRect
var menu_overlay: ColorRect
var world_environment_node: WorldEnvironment
var sun_light: DirectionalLight3D
var graphics_quality := 1
var shadows_enabled := true
var show_fps := false
var fps_label: Label
var settings_from_menu := false
var selected_landing := Vector3.ZERO
var active_bus: Node3D
var map_scale := 1.0
var selected_build_piece := 0
var build_piece_selector: OptionButton
var active_touch_controls: Dictionary = {}
var input_mode := ""
var input_mode_timer := 0.0
var input_mode_label: Label
var joystick_hint_label: Label
var mobile_control_nodes: Array[Control] = []
var mobile_game_controls_enabled := true
var build_tool_active := false
var build_action_was_pressed := false

func _ready():
    # Os toques da tela serão tratados pelo sistema multitouch abaixo.
    ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch", false)
    _make_world()
    VisualUpgrade.apply(self)
    _make_ui()
    _update_input_mode()
    player = CharacterBody3D.new()
    player.set_script(PlayerScript)
    add_child(player)
    player.position = Vector3(0, 0, 5)
    player.hit.connect(_on_player_hit)
    player.shot.connect(_on_player_shot)
    player.set_physics_process(false)
    _make_character_menu()
    _make_buildings()
    _make_battle_royale_island()
    _make_mountains_and_landmarks()
    _spawn_loot(Vector3(-8, 0, -7), "weapon", 1)
    _spawn_loot(Vector3(8, 0, -9), "weapon", 2)
    _spawn_loot(Vector3(0, 0, -15), "ammo", 0)
    _spawn_loot(Vector3(13, 0, -15), "ammo", 1)
    _spawn_loot(Vector3(-13, 0, -15), "ammo", 2)
    _set_graphics_quality(graphics_quality)

func _process(delta):
    if is_instance_valid(fps_label):
        fps_label.visible = show_fps
        if show_fps:
            fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
    input_mode_timer += delta
    if input_mode_timer >= 0.35:
        input_mode_timer = 0.0
        _update_input_mode()
    var build_input_now := build_tool_active and (fire_pressed or (not OS.has_feature("android") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)))
    if build_input_now and not build_action_was_pressed and not game_over and not (is_instance_valid(menu_overlay) and menu_overlay.visible):
        build_selected_piece()
    build_action_was_pressed = build_input_now
    if game_over or (is_instance_valid(menu_overlay) and menu_overlay.visible):
        return
    spawn_timer += delta
    if spawn_timer > max(1.0, 3.2 - score * 0.015):
        spawn_timer = 0
        _spawn_enemy()
    for e in enemies.duplicate():
        if not is_instance_valid(e):
            enemies.erase(e)
    score_label.text = "PONTOS: %d" % score
    health_bar.value = player.health
    shield_bar.value = player.shield
    stamina_bar.value = player.stamina
    life_label.text = "VIDA: %d" % player.health
    if is_instance_valid(player) and ammo_label:
        ammo_label.text = "%s  %s  |  %d / %d" % [player.weapon_icons[player.weapon_index], player.weapon_names[player.weapon_index], player.ammo, player.reserve_ammo]

func _make_world():
    var env = WorldEnvironment.new()
    world_environment_node = env
    var environment = Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky = Sky.new()
    var sky_material = ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color("#2878c8")
    sky_material.sky_horizon_color = Color("#b9d9f2")
    sky_material.ground_bottom_color = Color("#526b78")
    sky_material.ground_horizon_color = Color("#b9d9f2")
    sky_material.sun_angle_max = 18.0
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.65, 0.75, 0.9)
    environment.ambient_light_energy = 0.95
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_exposure = 1.05
    environment.tonemap_white = 1.1
    env.environment = environment
    add_child(env)

    var sun = DirectionalLight3D.new()
    sun_light = sun
    sun.shadow_enabled = shadows_enabled
    sun.rotation_degrees = Vector3(-55, -30, 0)
    sun.light_energy = 1.35
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    add_child(sun)

    _add_cloud(Vector3(-28, 19, -34), 1.0)
    _add_cloud(Vector3(8, 23, -42), 1.25)
    _add_cloud(Vector3(35, 18, -25), 0.9)
    _add_cloud(Vector3(-42, 21, 8), 1.1)
    _add_cloud(Vector3(38, 22, 28), 1.0)
    _make_grass()

    var floor_body = StaticBody3D.new()
    var floor_mesh = MeshInstance3D.new()
    var plane = PlaneMesh.new()
    plane.size = Vector2(380, 380)
    floor_mesh.mesh = plane
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.19, 0.34, 0.27)
    mat.albedo_texture = load("res://assets/textures/ground_grass.svg")
    mat.uv1_scale = Vector3(72, 72, 1)
    floor_mesh.material_override = mat
    floor_body.add_child(floor_mesh)
    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = Vector3(380, 0.2, 380)
    collision.shape = shape
    collision.position.y = -0.1
    floor_body.add_child(collision)
    floor_body.position.y = -0.15
    add_child(floor_body)

    for i in range(76):
        var block = MeshInstance3D.new()
        var box = BoxMesh.new()
        box.size = Vector3(randf_range(1.2, 3.0), randf_range(1.0, 3.5), randf_range(1.2, 3.0))
        block.mesh = box
        var bm = StandardMaterial3D.new()
        bm.albedo_color = [Color("#66788a"), Color("#9a795d"), Color("#526b65")][i % 3]
        block.material_override = bm
        block.position = Vector3(randf_range(-165, 165), box.size.y / 2.0, randf_range(-165, 165))
        add_child(block)

        # Colisão para o jogador poder subir e ficar em cima do bloco.
        var block_body = StaticBody3D.new()
        var block_collision = CollisionShape3D.new()
        var block_shape = BoxShape3D.new()
        block_shape.size = box.size
        block_collision.shape = block_shape
        block_body.add_child(block_collision)
        block_body.position = block.position
        add_child(block_body)

    # Novas regiões periféricas: torres, postos e ruínas para explorar.
    _add_cloud(Vector3(112, 24, -118), 1.0)
    _add_cloud(Vector3(-125, 21, 115), 0.9)
    for landmark in [
        Vector3(145, 0, -130),
        Vector3(-148, 0, 132),
        Vector3(145, 0, 142),
        Vector3(-140, 0, -145)
    ]:
        var landmark_block := MeshInstance3D.new()
        var landmark_mesh := BoxMesh.new()
        landmark_mesh.size = Vector3(10, 7, 10)
        landmark_block.mesh = landmark_mesh
        var landmark_mat := StandardMaterial3D.new()
        landmark_mat.albedo_color = Color("#687c91")
        landmark_block.material_override = landmark_mat
        landmark_block.position = landmark + Vector3(0, 3.5, 0)
        add_child(landmark_block)
        var landmark_body := StaticBody3D.new()
        var landmark_collision := CollisionShape3D.new()
        var landmark_shape := BoxShape3D.new()
        landmark_shape.size = landmark_mesh.size
        landmark_collision.shape = landmark_shape
        landmark_body.add_child(landmark_collision)
        landmark_body.position = landmark_block.position
        add_child(landmark_body)

func _make_grass():
    # A grama usa MultiMesh: milhares de lâminas em uma única chamada de desenho.
    # Isso reduz bastante o custo de inicialização e renderização em celulares.
    var blade_mesh := BoxMesh.new()
    blade_mesh.size = Vector3(0.055, 0.38, 0.035)

    var grass_material := StandardMaterial3D.new()
    grass_material.vertex_color_use_as_albedo = true
    grass_material.roughness = 1.0
    grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    blade_mesh.material = grass_material

    var grass_multimesh := MultiMesh.new()
    grass_multimesh.transform_format = MultiMesh.TRANSFORM_3D
    grass_multimesh.use_colors = true
    grass_multimesh.mesh = blade_mesh

    var blade_count := 2100
    grass_multimesh.instance_count = blade_count

    var grass_colors := [
        Color("#347d35"),
        Color("#4d9b45"),
        Color("#65a94c"),
        Color("#2d7138")
    ]

    for i in range(blade_count):
        var blade_height := randf_range(0.22, 0.52)
        var blade_width := randf_range(0.75, 1.25)
        var yaw := randf_range(0.0, TAU)
        var lean := randf_range(-0.22, 0.22)
        var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, lean)
        basis = basis.scaled(Vector3(blade_width, blade_height / 0.38, blade_width))
        var blade_position := Vector3(
            randf_range(-170.0, 170.0),
            blade_height * 0.48,
            randf_range(-170.0, 170.0)
        )
        grass_multimesh.set_instance_transform(i, Transform3D(basis, blade_position))
        grass_multimesh.set_instance_color(i, grass_colors[randi_range(0, grass_colors.size() - 1)])

    var grass_instance := MultiMeshInstance3D.new()
    grass_instance.name = "GrassMultiMesh"
    grass_instance.multimesh = grass_multimesh
    grass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(grass_instance)

    # Flores decorativas em quantidade moderada.
    for i in range(55):
        var flower := Node3D.new()
        flower.add_to_group("performance_decoration")
        flower.position = Vector3(randf_range(-165, 165), 0.0, randf_range(-165, 165))

        var stem := MeshInstance3D.new()
        var stem_mesh := CylinderMesh.new()
        stem_mesh.top_radius = 0.018
        stem_mesh.bottom_radius = 0.025
        stem_mesh.height = 0.22
        stem.mesh = stem_mesh
        stem.position.y = 0.11
        var stem_mat := StandardMaterial3D.new()
        stem_mat.albedo_color = Color("#367d36")
        stem.material_override = stem_mat
        flower.add_child(stem)

        var bloom := MeshInstance3D.new()
        var bloom_mesh := SphereMesh.new()
        bloom_mesh.radius = 0.075
        bloom_mesh.height = 0.10
        bloom.mesh = bloom_mesh
        bloom.position.y = 0.25
        var bloom_mat := StandardMaterial3D.new()
        bloom_mat.albedo_color = [Color("#f5e7a0"), Color("#f1a8c5"), Color("#e9edf2")][i % 3]
        bloom.material_override = bloom_mat
        flower.add_child(bloom)
        add_child(flower)

func _add_cloud(cloud_position: Vector3, cloud_scale: float):
    var cloud = Node3D.new()
    cloud.position = cloud_position
    cloud.scale = Vector3.ONE * cloud_scale
    add_child(cloud)

    var cloud_material = StandardMaterial3D.new()
    cloud_material.albedo_color = Color("#f4f8ff")
    cloud_material.roughness = 1.0

    var offsets = [
        Vector3(-1.2, 0.0, 0.0),
        Vector3(-0.4, 0.35, 0.0),
        Vector3(0.5, 0.25, 0.0),
        Vector3(1.2, 0.0, 0.0)
    ]
    var sizes = [
        Vector3(1.5, 0.75, 0.85),
        Vector3(1.25, 0.95, 0.9),
        Vector3(1.4, 0.85, 0.9),
        Vector3(1.2, 0.65, 0.8)
    ]
    for i in range(offsets.size()):
        var puff = MeshInstance3D.new()
        var sphere = SphereMesh.new()
        sphere.radius = 1.0
        sphere.height = 2.0
        puff.mesh = sphere
        puff.scale = sizes[i]
        puff.position = offsets[i]
        puff.material_override = cloud_material
        cloud.add_child(puff)

func _make_ui():
    var layer = CanvasLayer.new()
    ui_layer = layer
    add_child(layer)
    var panel = PanelContainer.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    panel.position = Vector2(14, -238)
    panel.custom_minimum_size = Vector2(230, 224)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.045, 0.085, 0.88)
    panel_style.border_color = Color(0.18, 0.58, 0.88, 0.95)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(8)
    panel_style.content_margin_left = 10
    panel_style.content_margin_right = 10
    panel_style.content_margin_top = 8
    panel_style.content_margin_bottom = 8
    panel.add_theme_stylebox_override("panel", panel_style)
    layer.add_child(panel)
    var vbox = VBoxContainer.new()
    panel.add_child(vbox)
    score_label = Label.new()
    score_label.text = "PONTOS: 0"
    score_label.add_theme_font_size_override("font_size", 22)
    vbox.add_child(score_label)
    life_label = Label.new()
    life_label.text = "VIDA: 100"
    life_label.add_theme_font_size_override("font_size", 20)
    vbox.add_child(life_label)
    ammo_label = Label.new()
    ammo_label.text = "GLOCK  |  12 / 72"
    ammo_label.add_theme_font_size_override("font_size", 18)
    vbox.add_child(ammo_label)
    var hp_text = Label.new()
    hp_text.text = "VIDA"
    hp_text.add_theme_color_override("font_color", Color("#42df75"))
    vbox.add_child(hp_text)
    health_bar = ProgressBar.new()
    health_bar.max_value = 100
    health_bar.value = 100
    health_bar.custom_minimum_size = Vector2(190, 16)
    var health_fill := StyleBoxFlat.new()
    health_fill.bg_color = Color("#28c85a")
    health_bar.add_theme_stylebox_override("fill", health_fill)
    vbox.add_child(health_bar)
    var shield_text = Label.new()
    shield_text.text = "ESCUDO AZUL  ✦"
    shield_text.add_theme_color_override("font_color", Color("#65cfff"))
    vbox.add_child(shield_text)
    shield_bar = ProgressBar.new()
    shield_bar.max_value = 100
    shield_bar.value = 0
    shield_bar.custom_minimum_size = Vector2(190, 17)
    var shield_bg := StyleBoxFlat.new()
    shield_bg.bg_color = Color("#102b49")
    shield_bg.border_color = Color("#65cfff")
    shield_bg.set_border_width_all(1)
    shield_bg.set_corner_radius_all(5)
    shield_bar.add_theme_stylebox_override("background", shield_bg)
    var shield_fill := StyleBoxFlat.new()
    shield_fill.bg_color = Color("#168fe0")
    shield_fill.border_color = Color("#a8e8ff")
    shield_fill.set_border_width_all(1)
    shield_fill.set_corner_radius_all(5)
    shield_bar.add_theme_stylebox_override("fill", shield_fill)
    vbox.add_child(shield_bar)
    stamina_bar = ProgressBar.new()
    var stamina_text = Label.new()
    stamina_text.text = "ENERGIA"
    vbox.add_child(stamina_text)
    stamina_bar.max_value = 100
    stamina_bar.value = 100
    stamina_bar.custom_minimum_size = Vector2(190, 12)
    var stamina_fill := StyleBoxFlat.new()
    stamina_fill.bg_color = Color("#e9c33d")
    stamina_bar.add_theme_stylebox_override("fill", stamina_fill)
    vbox.add_child(stamina_bar)

    message_label = Label.new()
    message_label.text = "OPERAÇÃO CLEBER 3D"
    message_label.position = Vector2(300, 12)
    message_label.add_theme_font_size_override("font_size", 24)
    layer.add_child(message_label)
    fps_label = Label.new()
    fps_label.text = "FPS: --"
    fps_label.position = Vector2(18, 44)
    fps_label.add_theme_font_size_override("font_size", 16)
    fps_label.add_theme_color_override("font_color", Color("#b8f3ff"))
    fps_label.visible = false
    layer.add_child(fps_label)

    joystick_hint_label = Label.new()
    joystick_hint_label.text = "MOVER: WASD / JOYSTICK"
    joystick_hint_label.position = Vector2(18, 480)
    joystick_hint_label.add_theme_font_size_override("font_size", 16)
    layer.add_child(joystick_hint_label)
    input_mode_label = Label.new()
    input_mode_label.text = "MODO: PC"
    input_mode_label.position = Vector2(410, 16)
    input_mode_label.add_theme_font_size_override("font_size", 18)
    input_mode_label.add_theme_color_override("font_color", Color("#d9efff"))
    layer.add_child(input_mode_label)

    # O minimapa fica atrás dos controles para nunca bloquear os toques.
    _create_fortline_minimap(layer)

    var fire = Button.new()
    fire.text = "ATIRAR"
    fire.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    fire.position = Vector2(-112, -88)
    fire.custom_minimum_size = Vector2(76, 48)
    fire.mouse_filter = Control.MOUSE_FILTER_STOP
    fire.button_down.connect(func(): fire_pressed = true)
    fire.button_up.connect(func(): fire_pressed = false)
    layer.add_child(fire)
    mobile_control_nodes.append(fire)

    var camera_button := Button.new()
    camera_button.text = "CÂMERA"
    camera_button.tooltip_text = "Alternar primeira e terceira pessoa"
    camera_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    camera_button.position = Vector2(-96, -142)
    camera_button.custom_minimum_size = Vector2(76, 40)
    camera_button.pressed.connect(func():
        if is_instance_valid(player):
            player.first_person = not player.first_person
            player._update_camera()
    )
    layer.add_child(camera_button)
    mobile_control_nodes.append(camera_button)

    var reload_button := Button.new()
    reload_button.text = "RECARREGAR"
    reload_button.tooltip_text = "Recarregar (R)"
    reload_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    reload_button.position = Vector2(-112, -246)
    reload_button.custom_minimum_size = Vector2(100, 40)
    reload_button.pressed.connect(func():
        if is_instance_valid(player):
            player.reload_weapon()
    )
    layer.add_child(reload_button)
    mobile_control_nodes.append(reload_button)

    var zoom_button := Button.new()
    zoom_button.text = "ZOOM"
    zoom_button.tooltip_text = "Alternar zoom (Z)"
    zoom_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    zoom_button.position = Vector2(-112, -196)
    zoom_button.custom_minimum_size = Vector2(100, 40)
    zoom_button.pressed.connect(func():
        if is_instance_valid(player):
            player.toggle_zoom()
    )
    layer.add_child(zoom_button)
    mobile_control_nodes.append(zoom_button)

    var build_button := Button.new()
    build_button.text = "CONSTRUIR"
    build_button.tooltip_text = "Construir peça selecionada (B)"
    build_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    build_button.position = Vector2(-230, -246)
    build_button.custom_minimum_size = Vector2(108, 40)
    build_button.pressed.connect(build_selected_piece)
    layer.add_child(build_button)
    mobile_control_nodes.append(build_button)
    # Três seletores independentes para construir sem abrir uma lista.
    var build_options := [
        {"name": "PAREDE", "index": 0, "x": -340},
        {"name": "PISO", "index": 1, "x": -230},
        {"name": "ESCADA", "index": 2, "x": -120}
    ]
    for option in build_options:
        var piece_button := Button.new()
        piece_button.text = option["name"]
        piece_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
        piece_button.position = Vector2(option["x"], -296)
        piece_button.custom_minimum_size = Vector2(104, 72)
        piece_button.text = ""
        piece_button.pressed.connect(select_build_piece.bind(option["index"]))
        layer.add_child(piece_button)
        mobile_control_nodes.append(piece_button)
        _make_build_preview(piece_button, option["index"])

    var settings_button := Button.new()
    settings_button.text = "⚙"
    settings_button.tooltip_text = "Configurações"
    settings_button.position = Vector2(14, 12)
    settings_button.custom_minimum_size = Vector2(52, 48)
    settings_button.add_theme_font_size_override("font_size", 27)
    settings_button.pressed.connect(_open_settings)
    layer.add_child(settings_button)

    var top_right := HBoxContainer.new()
    top_right.position = Vector2(820, 12)
    top_right.add_theme_constant_override("separation", 6)
    layer.add_child(top_right)

    var home_button := Button.new()
    home_button.text = "⌂"
    home_button.tooltip_text = "Início"
    home_button.custom_minimum_size = Vector2(48, 48)
    home_button.add_theme_font_size_override("font_size", 25)
    home_button.pressed.connect(_show_menu)
    top_right.add_child(home_button)

    var menu_button := Button.new()
    menu_button.text = "MENU"
    menu_button.tooltip_text = "Abrir menu"
    menu_button.custom_minimum_size = Vector2(76, 48)
    menu_button.pressed.connect(_show_menu)
    top_right.add_child(menu_button)

    var exit_button := Button.new()
    exit_button.text = "SAIR"
    exit_button.tooltip_text = "Sair do jogo"
    exit_button.custom_minimum_size = Vector2(64, 48)
    exit_button.pressed.connect(func(): get_tree().quit())
    top_right.add_child(exit_button)


    var crosshair := Panel.new()
    crosshair.name = "AimReticle"
    crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    crosshair.position = Vector2(-13, -13)
    crosshair.size = Vector2(26, 26)
    crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var reticle_style := StyleBoxFlat.new()
    reticle_style.bg_color = Color(0.02, 0.03, 0.04, 0.08)
    reticle_style.border_color = Color(1.0, 1.0, 1.0, 0.95)
    reticle_style.set_border_width_all(2)
    reticle_style.set_corner_radius_all(20)
    crosshair.add_theme_stylebox_override("panel", reticle_style)
    layer.add_child(crosshair)
    var aim_dot := ColorRect.new()
    aim_dot.color = Color(1.0, 0.10, 0.10, 1.0)
    aim_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    aim_dot.position = Vector2(-3, -3)
    aim_dot.size = Vector2(6, 6)
    aim_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crosshair.add_child(aim_dot)

    var weapon_glock := Button.new()
    weapon_glock.text = "1"
    weapon_glock.tooltip_text = "Pulso"
    weapon_glock.icon = _make_weapon_icon(0)
    weapon_glock.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    weapon_glock.expand_icon = true
    weapon_glock.position = Vector2(300, 465)
    weapon_glock.custom_minimum_size = Vector2(72, 44)
    weapon_glock.pressed.connect(func():
        if is_instance_valid(player):
            player.equip_weapon(0)
    )
    layer.add_child(weapon_glock)
    mobile_control_nodes.append(weapon_glock)

    var weapon_ak := Button.new()
    weapon_ak.text = "2"
    weapon_ak.tooltip_text = "Rajada"
    weapon_ak.icon = _make_weapon_icon(1)
    weapon_ak.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    weapon_ak.expand_icon = true
    weapon_ak.position = Vector2(388, 465)
    weapon_ak.custom_minimum_size = Vector2(72, 44)
    weapon_ak.pressed.connect(func():
        if is_instance_valid(player):
            player.equip_weapon(1)
    )
    layer.add_child(weapon_ak)
    mobile_control_nodes.append(weapon_ak)

    var weapon_shotgun := Button.new()
    weapon_shotgun.text = "3"
    weapon_shotgun.tooltip_text = "Onda"
    weapon_shotgun.icon = _make_weapon_icon(2)
    weapon_shotgun.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    weapon_shotgun.expand_icon = true
    weapon_shotgun.position = Vector2(476, 465)
    weapon_shotgun.custom_minimum_size = Vector2(72, 44)
    weapon_shotgun.pressed.connect(func():
        if is_instance_valid(player):
            player.equip_weapon(2)
    )
    layer.add_child(weapon_shotgun)
    mobile_control_nodes.append(weapon_shotgun)

    var weapon_prev := Button.new()
    weapon_prev.text = "◀"
    weapon_prev.tooltip_text = "Equipamento anterior"
    weapon_prev.position = Vector2(210, 465)
    weapon_prev.custom_minimum_size = Vector2(72, 44)
    weapon_prev.pressed.connect(func():
        if is_instance_valid(player):
            player.equip_weapon((player.weapon_index - 1 + player.weapon_names.size()) % player.weapon_names.size())
    )
    layer.add_child(weapon_prev)
    mobile_control_nodes.append(weapon_prev)

    var weapon_next := Button.new()
    weapon_next.text = "▶"
    weapon_next.tooltip_text = "Próximo equipamento"
    weapon_next.position = Vector2(564, 465)
    weapon_next.custom_minimum_size = Vector2(72, 44)
    weapon_next.pressed.connect(func():
        if is_instance_valid(player):
            player.equip_weapon((player.weapon_index + 1) % player.weapon_names.size())
    )
    layer.add_child(weapon_next)
    mobile_control_nodes.append(weapon_next)

    var hammer_button := Button.new()
    hammer_button.text = "4  🔨"
    hammer_button.tooltip_text = "Marreta: selecionar construção"
    hammer_button.position = Vector2(564, 465)
    hammer_button.custom_minimum_size = Vector2(82, 44)
    hammer_button.pressed.connect(func():
        build_tool_active = not build_tool_active
        message_label.text = "MARRETA: CONSTRUÇÃO" if build_tool_active else "MODO: ARMAS"
    )
    layer.add_child(hammer_button)
    mobile_control_nodes.append(hammer_button)

    var hand_button := Button.new()
    hand_button.text = "5  ✋"
    hand_button.tooltip_text = "Mão: abrir/fechar porta"
    hand_button.position = Vector2(652, 465)
    hand_button.custom_minimum_size = Vector2(82, 44)
    hand_button.pressed.connect(interact_with_door)
    layer.add_child(hand_button)
    mobile_control_nodes.append(hand_button)

    var joystick := JoystickScript.new()
    joystick.anchor_top = 1.0
    joystick.anchor_bottom = 1.0
    joystick.position = Vector2(24, -196)
    joystick.size = Vector2(180, 180)
    joystick.value_changed.connect(func(value: Vector2): touch_move = value)
    layer.add_child(joystick)
    mobile_control_nodes.append(joystick)

    var jump_button := Button.new()
    jump_button.text = "PULAR"
    jump_button.position = Vector2(850, 245)
    jump_button.custom_minimum_size = Vector2(88, 48)
    jump_button.pressed.connect(func():
        if is_instance_valid(player):
            player.request_mobile_jump()
    )
    layer.add_child(jump_button)
    mobile_control_nodes.append(jump_button)

    _style_mobile_hud_buttons(layer)
    _create_end_screens()



func _style_mobile_hud_buttons(root: Node) -> void:
    for child in root.get_children():
        if child is Button:
            var normal := StyleBoxFlat.new()
            normal.bg_color = Color(0.025, 0.075, 0.13, 0.82)
            normal.border_color = Color(0.30, 0.78, 1.0, 0.95)
            normal.set_border_width_all(2)
            normal.set_corner_radius_all(24)
            normal.content_margin_left = 10
            normal.content_margin_right = 10
            normal.content_margin_top = 5
            normal.content_margin_bottom = 5
            child.add_theme_stylebox_override("normal", normal)
            var hover := normal.duplicate()
            hover.bg_color = Color(0.06, 0.24, 0.38, 0.94)
            child.add_theme_stylebox_override("hover", hover)
            var pressed := normal.duplicate()
            pressed.bg_color = Color(0.08, 0.40, 0.62, 0.98)
            child.add_theme_stylebox_override("pressed", pressed)
        if child.get_child_count() > 0:
            _style_mobile_hud_buttons(child)

func _update_input_mode():
    var next_mode := "PC"
    if not Input.get_connected_joypads().is_empty():
        next_mode = "CONTROLE"
    elif OS.has_feature("android") or OS.has_feature("ios"):
        next_mode = "CELULAR"
    if next_mode == input_mode and is_instance_valid(input_mode_label):
        return
    input_mode = next_mode
    for control in mobile_control_nodes:
        if is_instance_valid(control):
            control.visible = mobile_game_controls_enabled and input_mode == "CELULAR"
    if is_instance_valid(joystick_hint_label):
        joystick_hint_label.visible = mobile_game_controls_enabled and input_mode == "CELULAR"
        joystick_hint_label.text = "TOQUE: controles na tela" if input_mode == "CELULAR" else ""
    if is_instance_valid(input_mode_label):
        input_mode_label.text = "MODO: " + input_mode

func _make_build_preview(button: Button, piece_index: int):
    var viewport_container := SubViewportContainer.new()
    viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    viewport_container.offset_bottom = -20
    viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sub_viewport := SubViewport.new()
    sub_viewport.size = Vector2i(112, 68)
    sub_viewport.transparent_bg = true
    sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport_container.add_child(sub_viewport)
    button.add_child(viewport_container)
    var preview_root := Node3D.new()
    sub_viewport.add_child(preview_root)
    var camera := Camera3D.new()
    camera.position = Vector3(2.0, 1.8, 2.8)
    camera.look_at(Vector3.ZERO, Vector3.UP)
    camera.fov = 42.0
    preview_root.add_child(camera)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-45, -35, 0)
    light.light_energy = 1.4
    preview_root.add_child(light)
    var preview_mesh := MeshInstance3D.new()
    var material := StandardMaterial3D.new()
    material.albedo_color = [Color("#62b8ed"), Color("#d8a45e"), Color("#83d18a")][piece_index]
    material.roughness = 0.72
    if piece_index == 0:
        var wall := BoxMesh.new()
        wall.size = Vector3(1.25, 1.45, 0.16)
        preview_mesh.mesh = wall
    elif piece_index == 1:
        var floor := BoxMesh.new()
        floor.size = Vector3(1.35, 0.14, 1.1)
        preview_mesh.mesh = floor
    else:
        var ramp := BoxMesh.new()
        ramp.size = Vector3(1.3, 0.16, 1.05)
        preview_mesh.mesh = ramp
        preview_mesh.rotation.x = deg_to_rad(-28.0)
    preview_mesh.material_override = material
    preview_root.add_child(preview_mesh)
    var caption := Label.new()
    caption.text = ["PAREDE", "PISO", "RAMPA"][piece_index]
    caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    caption.offset_top = -21
    caption.offset_bottom = 0
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.add_theme_font_size_override("font_size", 12)
    button.add_child(caption)

func _make_weapon_icon(kind: int) -> Texture2D:
    # Ícones de armas fictícias, em vista lateral e levemente inclinados.
    var svg := ""
    if kind == 0:
        svg = """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="64" viewBox="0 0 128 64"><g transform="rotate(-8 64 32)" fill="#dce8f5" stroke="#202a38" stroke-width="3" stroke-linejoin="round"><path d="M18 24 L80 24 L86 31 L76 39 L40 39 L34 48 L24 46 L28 36 L18 34 Z"/><path d="M78 25 L112 25 L112 31 L84 34 Z"/><path d="M48 39 L63 39 L59 56 L43 54 Z"/></g></svg>"""
    elif kind == 1:
        svg = """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="64" viewBox="0 0 128 64"><g transform="rotate(-8 64 32)" fill="#dce8f5" stroke="#202a38" stroke-width="3" stroke-linejoin="round"><path d="M8 25 L28 25 L36 29 L86 29 L90 36 L72 41 L40 39 L31 47 L17 44 L22 35 L8 33 Z"/><path d="M82 28 L120 28 L120 33 L88 36 Z"/><path d="M55 40 L69 40 L67 57 L53 55 Z"/><path d="M30 21 L78 21 L78 25 L30 25 Z"/></g></svg>"""
    else:
        svg = """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="64" viewBox="0 0 128 64"><g transform="rotate(-8 64 32)" fill="#dce8f5" stroke="#202a38" stroke-width="3" stroke-linejoin="round"><path d="M12 25 L44 25 L54 29 L91 29 L96 36 L52 40 L40 36 L25 46 L13 43 L20 34 L12 32 Z"/><path d="M88 28 L121 28 L121 34 L94 36 Z"/><path d="M48 39 L65 39 L62 56 L47 54 Z"/></g></svg>"""
    var icon_image := Image.new()
    var svg_error := icon_image.load_svg_from_string(svg)
    if svg_error != OK:
        return null
    return ImageTexture.create_from_image(icon_image)

func _create_fortline_minimap(layer: CanvasLayer):
    # Mini-mapa decorativo no estilo de HUD battle royale.
    var map_panel := PanelContainer.new()
    map_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    map_panel.position = Vector2(-178, 14)
    map_panel.custom_minimum_size = Vector2(164, 148)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.07, 0.10, 0.92)
    panel_style.border_color = Color("#62c8ed")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(7)
    panel_style.content_margin_left = 6
    panel_style.content_margin_right = 6
    panel_style.content_margin_top = 5
    panel_style.content_margin_bottom = 5
    map_panel.add_theme_stylebox_override("panel", panel_style)
    layer.add_child(map_panel)

    var map_column := VBoxContainer.new()
    map_panel.add_child(map_column)
    var map_title := Label.new()
    map_title.text = "MAPA DA ILHA"
    map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_title.add_theme_font_size_override("font_size", 14)
    map_title.add_theme_color_override("font_color", Color("#bdeeff"))
    map_column.add_child(map_title)

    var map_view := Control.new()
    map_view.custom_minimum_size = Vector2(148, 105)
    map_column.add_child(map_view)
    var map_bg := ColorRect.new()
    map_bg.color = Color("#315b49")
    map_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    map_view.add_child(map_bg)

    var road := ColorRect.new()
    road.color = Color("#b9a77a")
    road.size = Vector2(148, 9)
    road.position = Vector2(0, 49)
    road.rotation = -0.24
    map_view.add_child(road)
    var lake := ColorRect.new()
    lake.color = Color("#367da6")
    lake.size = Vector2(36, 25)
    lake.position = Vector2(94, 12)
    lake.rotation = 0.22
    map_view.add_child(lake)
    var player_marker := Label.new()
    player_marker.text = "▲"
    player_marker.position = Vector2(69, 43)
    player_marker.add_theme_font_size_override("font_size", 19)
    player_marker.add_theme_color_override("font_color", Color("#fff36a"))
    map_view.add_child(player_marker)

    var map_footer := Label.new()
    map_footer.text = "VOCÊ ESTÁ AQUI"
    map_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_footer.add_theme_font_size_override("font_size", 10)
    map_footer.add_theme_color_override("font_color", Color("#e2f4e8"))
    map_column.add_child(map_footer)

func _create_end_screens():
    game_over_overlay = ColorRect.new()
    game_over_overlay.color = Color(0.55, 0.02, 0.04, 0.94)
    game_over_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    game_over_overlay.visible = false
    ui_layer.add_child(game_over_overlay)

    var center = CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_overlay.add_child(center)
    var column = VBoxContainer.new()
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 18)
    center.add_child(column)

    var title = Label.new()
    title.text = "FIM DE JOGO"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 52)
    column.add_child(title)

    var result = Label.new()
    result.name = "ResultLabel"
    result.text = "PONTOS: 0"
    result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result.add_theme_font_size_override("font_size", 25)
    column.add_child(result)

    var retry = Button.new()
    retry.text = "RECOMEÇAR"
    retry.custom_minimum_size = Vector2(230, 58)
    retry.pressed.connect(func(): get_tree().reload_current_scene())
    column.add_child(retry)

    var menu = Button.new()
    menu.text = "MENU"
    menu.custom_minimum_size = Vector2(230, 58)
    menu.pressed.connect(_show_menu)
    column.add_child(menu)

    menu_overlay = ColorRect.new()
    menu_overlay.color = Color(0.035, 0.07, 0.12, 0.72)
    menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    menu_overlay.visible = false
    ui_layer.add_child(menu_overlay)
    # O painel de menu fica abaixo dos botões permanentes do HUD.
    ui_layer.move_child(menu_overlay, 0)

    var menu_center = CenterContainer.new()
    menu_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_overlay.add_child(menu_center)
    var menu_column = VBoxContainer.new()
    menu_column.alignment = BoxContainer.ALIGNMENT_CENTER
    menu_column.add_theme_constant_override("separation", 18)
    menu_center.add_child(menu_column)

    var menu_title = Label.new()
    menu_title.text = "OPERAÇÃO CLEBER 3D"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 38)
    menu_column.add_child(menu_title)

    var play = Button.new()
    play.text = "JOGAR"
    play.custom_minimum_size = Vector2(230, 58)
    play.pressed.connect(_start_game)
    menu_column.add_child(play)


func _open_settings():
    if not is_instance_valid(menu_overlay):
        return
    settings_from_menu = menu_overlay.visible
    _set_mobile_game_controls_visible(false)
    menu_overlay.visible = true
    var column = menu_overlay.get_child(0).get_child(0)
    for child in column.get_children():
        child.queue_free()
    var title := Label.new()
    title.text = "CONFIGURAÇÕES"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 32)
    column.add_child(title)

    var mode_info := Label.new()
    mode_info.text = "MODO ATUAL: %s" % input_mode
    mode_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(mode_info)
    var controls_info := Label.new()
    controls_info.text = "PC: WASD, mouse, espaço, Shift, 1-3, R, Z, X, G, C (câmera), B.\nC alterna entre primeira e terceira pessoa.\nCONTROLE: analógico esquerdo move; direito mira; A pula; RT/RB atira; X recarrega; Y troca arma; LB constrói; direcional seleciona peça.\nCELULAR: botões na tela."
    controls_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    controls_info.custom_minimum_size = Vector2(310, 92)
    column.add_child(controls_info)
    var fps_toggle := CheckButton.new()
    fps_toggle.text = "Mostrar FPS"
    fps_toggle.button_pressed = show_fps
    fps_toggle.toggled.connect(func(enabled: bool): show_fps = enabled)
    column.add_child(fps_toggle)

    var graphics_label := Label.new()
    graphics_label.text = "QUALIDADE DOS GRÁFICOS"
    column.add_child(graphics_label)
    var graphics_option := OptionButton.new()
    graphics_option.add_item("Desempenho (mais FPS)", 0)
    graphics_option.add_item("Econômica", 1)
    graphics_option.add_item("Equilibrada", 2)
    graphics_option.add_item("Alta", 3)
    graphics_option.select(graphics_quality)
    graphics_option.item_selected.connect(_set_graphics_quality)
    column.add_child(graphics_option)

    var shadows_label := Label.new()
    shadows_label.text = "SOMBRAS"
    column.add_child(shadows_label)
    var shadows_option := OptionButton.new()
    shadows_option.add_item("Desativadas", 0)
    shadows_option.add_item("Ativadas", 1)
    shadows_option.select(1 if shadows_enabled else 0)
    shadows_option.item_selected.connect(_set_shadows)
    column.add_child(shadows_option)

    var map_label := Label.new()
    map_label.text = "TAMANHO DO MAPA"
    column.add_child(map_label)
    var map_size := OptionButton.new()
    map_size.add_item("Pequeno", 0)
    map_size.add_item("Médio", 1)
    map_size.add_item("Grande", 2)
    map_size.select(1)
    map_size.item_selected.connect(_set_map_size)
    column.add_child(map_size)

    var close_button := Button.new()
    close_button.text = "VOLTAR"
    close_button.pressed.connect(func():
        if settings_from_menu:
            _make_character_menu()
        else:
            menu_overlay.visible = false
            _set_mobile_game_controls_visible(true)
            _start_game_if_needed()
    )
    column.add_child(close_button)

func _set_map_size(index: int):
    map_scale = [0.65, 1.0, 1.45][clampi(index, 0, 2)]
    var floor_node := get_node_or_null("StaticBody3D")
    if is_instance_valid(floor_node):
        floor_node.scale = Vector3.ONE * map_scale

func _set_graphics_quality(index: int):
    graphics_quality = clampi(index, 0, 3)
    var viewport := get_viewport()
    if graphics_quality == 0:
        viewport.msaa_3d = Viewport.MSAA_DISABLED
        viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
    elif graphics_quality == 1:
        viewport.msaa_3d = Viewport.MSAA_DISABLED
        viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
    elif graphics_quality == 2:
        viewport.msaa_3d = Viewport.MSAA_2X
        viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
    else:
        viewport.msaa_3d = Viewport.MSAA_4X
        viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
    var performance_mode := graphics_quality == 0
    if is_instance_valid(player) and is_instance_valid(player.camera):
        player.camera.far = [90.0, 150.0, 240.0, 320.0][graphics_quality]
    var grass := get_node_or_null("GrassMultiMesh")
    if is_instance_valid(grass):
        grass.visible = not performance_mode
    for decoration in get_tree().get_nodes_in_group("performance_decoration"):
        if is_instance_valid(decoration):
            decoration.visible = not performance_mode
    _set_shadows(0 if performance_mode else (1 if shadows_enabled else 0))

func _set_shadows(index: int):
    shadows_enabled = index == 1
    if is_instance_valid(sun_light):
        sun_light.shadow_enabled = shadows_enabled

func _start_game_if_needed():
    if is_instance_valid(player) and not game_over:
        _set_mobile_game_controls_visible(true)
        player.set_physics_process(true)
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _show_menu():
    _set_mobile_game_controls_visible(false)
    game_over_overlay.visible = false
    if is_instance_valid(player):
        player.set_physics_process(false)
        player.set_character(selected_character)
        player.equip_weapon(selected_weapon)
        player.first_person = false
        player.global_position = Vector3(0, 0, 5)
        player.camera_yaw = 0.0
        player.camera_pitch = 0.12
        player._update_camera()
    _make_character_menu()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _make_character_menu():
    _set_mobile_game_controls_visible(false)
    menu_overlay.visible = true
    menu_overlay.color = Color(0.015, 0.035, 0.07, 0.28)
    var column = menu_overlay.get_child(0).get_child(0)
    for child in column.get_children():
        child.queue_free()

    var menu_title := Label.new()
    menu_title.text = "FORTLINE 3D"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 42)
    column.add_child(menu_title)

    var character_info := Label.new()
    character_info.text = "SEU PERSONAGEM ESTÁ PRONTO!"
    character_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(character_info)

    var play := Button.new()
    play.text = "JOGAR"
    play.custom_minimum_size = Vector2(230, 58)
    play.pressed.connect(_begin_bus_phase)
    column.add_child(play)

    var exit_button := Button.new()
    exit_button.text = "SAIR DO JOGO"
    exit_button.custom_minimum_size = Vector2(230, 52)
    exit_button.pressed.connect(func(): get_tree().quit())
    column.add_child(exit_button)

    if is_instance_valid(player):
        player.set_character(selected_character)
        player.equip_weapon(selected_weapon)
        player.set_physics_process(false)
        player.first_person = false
        player.global_position = Vector3(0, 0, 5)
        player.camera_yaw = 0.0
        player.camera_pitch = 0.12
        player._update_camera()

    var menu_gear := menu_overlay.get_node_or_null("MenuSettingsButton")
    if not is_instance_valid(menu_gear):
        menu_gear = Button.new()
        menu_gear.name = "MenuSettingsButton"
        menu_gear.text = "⚙"
        menu_gear.tooltip_text = "Configurações"
        menu_gear.position = Vector2(14, 12)
        menu_gear.custom_minimum_size = Vector2(52, 48)
        menu_gear.add_theme_font_size_override("font_size", 27)
        menu_gear.pressed.connect(_open_settings)
        menu_overlay.add_child(menu_gear)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _select_weapon(weapon_id: int, _button: Button):
    selected_weapon = weapon_id

func _select_character(character_id: int, _button: Button):
    selected_character = character_id
    if is_instance_valid(player):
        player.set_character(character_id)

func _start_game():
    _begin_bus_phase()

func _begin_bus_phase():
    menu_overlay.visible = false
    _set_mobile_game_controls_visible(true)
    player.set_character(selected_character)
    player.equip_weapon(selected_weapon)
    player.set_physics_process(false)
    player.global_position = Vector3(0, 24, 0)
    _create_flying_bus()
    _show_landing_choices()

func _create_flying_bus():
    var bus := Node3D.new()
    bus.name = "FlyingBattleBus"
    # O ônibus cruza perto do jogador, elevado acima do mapa, no céu.
    var bus_height: float = player.global_position.y + 12.0
    bus.position = Vector3(player.global_position.x - 20.0, bus_height, player.global_position.z)
    active_bus = bus
    add_child(bus)
    player.reparent(bus)
    player.position = Vector3(0, -1.0, 0)
    var body_mat := StandardMaterial3D.new()
    body_mat.albedo_color = Color("#3d83d5")
    var body := MeshInstance3D.new()
    var body_box := BoxMesh.new()
    body_box.size = Vector3(8.0, 2.0, 3.0)
    body.mesh = body_box
    body.material_override = body_mat
    bus.add_child(body)
    var roof := MeshInstance3D.new()
    var roof_box := BoxMesh.new()
    roof_box.size = Vector3(7.0, 0.35, 3.25)
    roof.mesh = roof_box
    roof.position.y = 1.15
    roof.material_override = body_mat
    bus.add_child(roof)
    var balloon := MeshInstance3D.new()
    var balloon_mesh := SphereMesh.new()
    balloon_mesh.radius = 2.2
    balloon_mesh.height = 4.4
    balloon.mesh = balloon_mesh
    balloon.position.y = 3.2
    var balloon_mat := StandardMaterial3D.new()
    balloon_mat.albedo_color = Color("#f2c94c")
    balloon.material_override = balloon_mat
    bus.add_child(balloon)
    var bus_tween := create_tween()
    bus_tween.tween_property(bus, "position", Vector3(player.global_position.x + 20.0, bus_height, player.global_position.z), 12.0)
    # O ônibus permanece no céu até o jogador saltar.

func _show_landing_choices():
    selected_landing = Vector3.ZERO
    var panel := PanelContainer.new()
    panel.name = "LandingChoices"
    panel.position = Vector2(250, 34)
    panel.custom_minimum_size = Vector2(460, 150)
    ui_layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    var title := Label.new()
    title.text = "ÔNIBUS VOADOR — ESCOLHA SEU DESTINO"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(title)
    var choices := HBoxContainer.new()
    choices.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_child(choices)
    var options := [
        {"name": "CENTRO", "x": 0.0, "z": 0.0},
        {"name": "NORTE", "x": 0.0, "z": -78.0},
        {"name": "LESTE", "x": 78.0, "z": 0.0},
        {"name": "SUL", "x": 0.0, "z": 78.0},
        {"name": "OESTE", "x": -78.0, "z": 0.0}
    ]
    for option in options:
        var button := Button.new()
        button.text = option.name
        button.custom_minimum_size = Vector2(78, 42)
        button.pressed.connect(func():
            selected_landing = Vector3(option.x, 0, option.z)
            title.text = "DESTINO: " + option.name + " — PRESSIONE PULAR!"
        )
        choices.add_child(button)
    var jump := Button.new()
    jump.text = "PULAR DO ÔNIBUS"
    jump.custom_minimum_size = Vector2(180, 42)
    jump.pressed.connect(func(): _jump_from_bus(selected_landing, panel))
    column.add_child(jump)

func _jump_from_bus(destination: Vector3, panel: Control):
    if is_instance_valid(panel):
        panel.queue_free()
    if is_instance_valid(active_bus):
        active_bus.queue_free()
    player.reparent(self)
    player.global_position = destination + Vector3(0, 34, 0)
    player.velocity = Vector3(0, -1, 0)
    _create_parachute()
    player.set_physics_process(true)
    _spawn_enemy()
    _spawn_enemy()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_parachute():
    var rig := Node3D.new()
    rig.name = "ParachuteRig"
    rig.position = Vector3(0, 3.1, 0)
    player.add_child(rig)
    var canopy := MeshInstance3D.new()
    var dome := SphereMesh.new()
    dome.radius = 2.0
    dome.height = 1.25
    canopy.mesh = dome
    canopy.scale = Vector3(1.0, 0.48, 0.8)
    var fabric := StandardMaterial3D.new()
    fabric.albedo_color = Color("#f1a33c")
    canopy.material_override = fabric
    rig.add_child(canopy)
    for x in [-1.25, 1.25]:
        var line := MeshInstance3D.new()
        var cord := CylinderMesh.new()
        cord.top_radius = 0.018
        cord.bottom_radius = 0.018
        cord.height = 2.7
        line.mesh = cord
        line.position = Vector3(x * 0.55, -1.25, 0)
        line.material_override = fabric
        rig.add_child(line)

func select_build_piece(index: int):
    selected_build_piece = clampi(index, 0, 2)
    if is_instance_valid(build_piece_selector) and build_piece_selector.selected != selected_build_piece:
        build_piece_selector.select(selected_build_piece)

func cycle_build_piece(direction: int = 1):
    select_build_piece(posmod(selected_build_piece + direction, 3))
    if is_instance_valid(message_label):
        message_label.text = "CONSTRUÇÃO: " + ["PAREDE", "PISO", "ESCADA"][selected_build_piece]

func interact_with_door():
    if not is_instance_valid(player) or menu_overlay.visible or game_over:
        return
    var camera := player.camera
    var origin := camera.global_position
    var target := origin + (-camera.global_transform.basis.z * 3.5)
    var query := PhysicsRayQueryParameters3D.create(origin, target)
    query.exclude = [player.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        message_label.text = "NENHUMA PORTA POR PERTO"
        return
    var collider = hit.get("collider")
    var door := collider as Node
    while door != null and not door.is_in_group("interactive_doors"):
        door = door.get_parent()
    if door == null:
        message_label.text = "OLHE PARA UMA PORTA"
        return
    var opening := not bool(door.get_meta("is_open", false))
    door.set_meta("is_open", opening)
    var target_angle := deg_to_rad(90.0) if opening else 0.0
    door.rotation.y = target_angle
    message_label.text = "PORTA ABERTA" if opening else "PORTA FECHADA"

func build_wall():
    select_build_piece(0)
    build_selected_piece()

func build_selected_piece():
    if not is_instance_valid(player) or menu_overlay.visible or game_over:
        return
    var forward := Vector3(-sin(player.camera_yaw), 0, -cos(player.camera_yaw))
    var piece := StaticBody3D.new()
    piece.name = ["WoodWall", "WoodFloor", "WoodRamp"][selected_build_piece]
    piece.rotation.y = player.camera_yaw
    var wood := StandardMaterial3D.new()
    wood.albedo_color = Color("#9b6738")
    wood.roughness = 0.92
    var light_wood := StandardMaterial3D.new()
    light_wood.albedo_color = Color("#bd8950")
    light_wood.roughness = 0.9
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    if selected_build_piece == 0:
        piece.position = player.global_position + forward * 2.8 + Vector3(0, 1.5, 0)
        shape.size = Vector3(4.0, 3.0, 0.22)
        collision.shape = shape
        piece.add_child(collision)
        for i in range(5):
            var plank := MeshInstance3D.new()
            var plank_mesh := BoxMesh.new()
            plank_mesh.size = Vector3(0.76, 2.85, 0.16)
            plank.mesh = plank_mesh
            plank.position = Vector3(-1.62 + i * 0.81, 0, 0)
            plank.material_override = wood if i % 2 == 0 else light_wood
            piece.add_child(plank)
        for y in [-1.35, 1.35]:
            var brace := MeshInstance3D.new()
            var brace_mesh := BoxMesh.new()
            brace_mesh.size = Vector3(4.0, 0.18, 0.24)
            brace.mesh = brace_mesh
            brace.position.y = y
            brace.material_override = light_wood
            piece.add_child(brace)
    elif selected_build_piece == 1:
        piece.position = player.global_position + forward * 3.0 + Vector3(0, 1.55, 0)
        shape.size = Vector3(4.0, 0.22, 4.0)
        collision.shape = shape
        piece.add_child(collision)
        for i in range(5):
            var board := MeshInstance3D.new()
            var board_mesh := BoxMesh.new()
            board_mesh.size = Vector3(3.9, 0.16, 0.76)
            board.mesh = board_mesh
            board.position.z = -1.6 + i * 0.8
            board.material_override = wood if i % 2 == 0 else light_wood
            piece.add_child(board)
    else:
        piece.position = player.global_position + forward * 3.2 + Vector3(0, 1.15, 0)
        shape.size = Vector3(4.0, 0.24, 5.2)
        collision.shape = shape
        collision.rotation.x = deg_to_rad(28.0)
        piece.add_child(collision)
        for i in range(6):
            var step := MeshInstance3D.new()
            var step_mesh := BoxMesh.new()
            step_mesh.size = Vector3(3.9, 0.16, 0.82)
            step.mesh = step_mesh
            step.position = Vector3(0, i * 0.40 - 1.0, 2.0 - i * 0.72)
            step.material_override = wood if i % 2 == 0 else light_wood
            piece.add_child(step)
        for side in [-1.0, 1.0]:
            var rail := MeshInstance3D.new()
            var rail_mesh := BoxMesh.new()
            rail_mesh.size = Vector3(0.18, 0.28, 5.1)
            rail.mesh = rail_mesh
            rail.position = Vector3(side * 1.9, 0, 0)
            rail.rotation.x = deg_to_rad(-28.0)
            rail.material_override = light_wood
            piece.add_child(rail)
    add_child(piece)

func _spawn_enemy():
    if enemies.size() >= 14:
        return
    var enemy = CharacterBody3D.new()
    enemy.set_script(EnemyScript)
    add_child(enemy)
    var angle = randf() * TAU
    enemy.position = Vector3(cos(angle) * randf_range(24, 42), 0, sin(angle) * randf_range(9, 15))
    enemy.target = player
    enemy.destroyed.connect(_on_enemy_destroyed)
    enemy.reached_player.connect(func(): player.take_hit())
    enemies.append(enemy)

func _on_player_shot(origin: Vector3, direction: Vector3, damage: int, shot_distance: float):
    # Projétil visual que atravessa a tela na direção do disparo.
    var bullet = MeshInstance3D.new()
    var bullet_mesh = SphereMesh.new()
    bullet_mesh.radius = 0.075
    bullet_mesh.height = 0.15
    bullet.mesh = bullet_mesh
    var bullet_material = StandardMaterial3D.new()
    bullet_material.albedo_color = Color("#ffd34e")
    bullet_material.emission_enabled = true
    bullet_material.emission = Color("#ff9d24")
    bullet_material.emission_energy_multiplier = 2.5
    bullet.material_override = bullet_material
    add_child(bullet)
    bullet.global_position = origin
    _play_tone([520.0, 260.0, 130.0][player.weapon_index], 0.055)
    var bullet_tween = create_tween()
    bullet_tween.tween_property(bullet, "global_position", origin + direction * shot_distance, 0.32)
    bullet_tween.finished.connect(func(): bullet.queue_free())

    # Mantém a detecção de acerto atual.
    var space = get_world_3d().direct_space_state
    var query = PhysicsRayQueryParameters3D.create(origin, origin + direction * shot_distance)
    query.exclude = [player.get_rid()]
    var result = space.intersect_ray(query)
    if result and result.collider and result.collider.has_method("take_hit"):
        result.collider.take_hit(damage)

func _on_enemy_destroyed(enemy):
    enemies.erase(enemy)
    score += 10
    if randf() < 0.85:
        _spawn_loot(enemy.global_position)

func _spawn_loot(where: Vector3, forced_kind: String = "", forced_weapon_id: int = -1):
    var loot := Area3D.new()
    loot.position = where + Vector3(0, 0.65, 0)
    var roll := randi_range(0, 2)
    var kind: String = forced_kind if forced_kind != "" else ["shield", "ammo", "weapon"][roll]
    var weapon_id := forced_weapon_id if forced_weapon_id >= 0 else randi_range(0, 2)
    var material := StandardMaterial3D.new()
    var pickup_mesh := MeshInstance3D.new()
    if kind == "shield":
        var sphere := SphereMesh.new()
        sphere.radius = 0.32
        sphere.height = 0.64
        pickup_mesh.mesh = sphere
        material.albedo_color = Color("#35bfff")
    elif kind == "ammo":
        var ammo_box := BoxMesh.new()
        ammo_box.size = Vector3(0.55, 0.38, 0.42)
        pickup_mesh.mesh = ammo_box
        material.albedo_color = Color("#f4d34e")
    else:
        var gun := BoxMesh.new()
        gun.size = Vector3(0.22, 0.20, 0.95)
        pickup_mesh.mesh = gun
        material.albedo_color = [Color("#3d3d45"), Color("#566273"), Color("#704b35")][weapon_id]
        var barrel := MeshInstance3D.new()
        var barrel_mesh := BoxMesh.new()
        barrel_mesh.size = Vector3(0.10, 0.10, 0.42)
        barrel.mesh = barrel_mesh
        barrel.position.z = -0.58
        barrel.material_override = material
        loot.add_child(barrel)
    pickup_mesh.material_override = material
    loot.add_child(pickup_mesh)
    var label := Label3D.new()
    label.text = "ESCUDO" if kind == "shield" else ("MUNIÇÃO" if kind == "ammo" else ["GLOCK + MUNIÇÃO", "AK-47 + MUNIÇÃO", "DOZE + MUNIÇÃO"][weapon_id])
    label.position.y = 0.75
    label.font_size = 32
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    loot.add_child(label)
    var collision := CollisionShape3D.new()
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = 1.0
    collision.shape = sphere_shape
    loot.add_child(collision)
    loot.body_entered.connect(func(body):
        if body == player:
            player.collect_loot(kind, 40 if kind == "shield" else 30, weapon_id)
            _play_tone(720.0, 0.09)
            loot.queue_free()
    )
    add_child(loot)

func _play_tone(frequency: float, duration: float):
    var wav = AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = 22050
    wav.stereo = false
    var bytes = PackedByteArray()
    for i in range(int(22050.0 * duration)):
        var sample = int(sin(TAU * frequency * float(i) / 22050.0) * 4500.0)
        bytes.append(sample & 255)
        bytes.append((sample >> 8) & 255)
    wav.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = wav
    add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()

func _on_player_hit():
    if game_over:
        return
    lives = int(ceil(float(player.health) / 20.0))
    if player.health <= 0:
        game_over = true
        message_label.text = "FIM DE JOGO!  PONTOS: %d" % score
        var result_label = game_over_overlay.find_child("ResultLabel", true, false)
        if result_label:
            result_label.text = "PONTOS: %d" % score
        game_over_overlay.visible = true
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    else:
        message_label.text = "CUIDADO! VIDA: %d" % player.health
        life_label.text = "VIDA: %d" % player.health

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            var target := _find_touch_button(ui_layer, event.position)
            if target != null:
                if active_touch_controls.size() < 10:
                    active_touch_controls[event.index] = target
                    target.emit_signal("button_down")
                # Impede que o mesmo toque chegue à câmera e provoque outra ação.
                get_viewport().set_input_as_handled()
            elif (is_instance_valid(menu_overlay) and menu_overlay.visible) or (is_instance_valid(game_over_overlay) and game_over_overlay.visible):
                # Toques no fundo dos menus não controlam a câmera nem disparam.
                get_viewport().set_input_as_handled()
        else:
            if active_touch_controls.has(event.index):
                var target: Button = active_touch_controls[event.index]
                active_touch_controls.erase(event.index)
                if is_instance_valid(target) and not target.disabled and target.visible:
                    target.emit_signal("button_up")
                    if target.get_global_rect().has_point(event.position):
                        target.emit_signal("pressed")
                get_viewport().set_input_as_handled()
            elif (is_instance_valid(menu_overlay) and menu_overlay.visible) or (is_instance_valid(game_over_overlay) and game_over_overlay.visible):
                get_viewport().set_input_as_handled()
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_4:
            build_tool_active = not build_tool_active
        elif event.keycode == KEY_5:
            interact_with_door()
    if event is InputEventKey and event.pressed and event.keycode == KEY_R and game_over:
        get_tree().reload_current_scene()

func _set_mobile_game_controls_visible(visible: bool):
    mobile_game_controls_enabled = visible
    for control in mobile_control_nodes:
        if is_instance_valid(control):
            control.visible = visible and input_mode == "CELULAR"
    if is_instance_valid(joystick_hint_label):
        joystick_hint_label.visible = visible and input_mode == "CELULAR"

func _find_touch_button(node: Node, point: Vector2) -> Button:
    for child_index in range(node.get_child_count() - 1, -1, -1):
        var child := node.get_child(child_index)
        var found := _find_touch_button(child, point)
        if found != null:
            return found
        if child is Button:
            var button := child as Button
            if button.visible and not button.disabled and button.get_global_rect().has_point(point):
                return button
    return null

func _make_buildings():
    _add_building(Vector3(-38, 0, -28), Color("#d9a45e"))
    _add_building(Vector3(36, 0, -34), Color("#82b6d9"))
    _add_building(Vector3(0, 0, 42), Color("#d98282"))
    _add_building(Vector3(-62, 0, 35), Color("#d5c36c"))
    _add_building(Vector3(61, 0, 52), Color("#8b79c9"))
    _add_building(Vector3(52, 0, -68), Color("#68b7a5"))
    _add_building(Vector3(-55, 0, -70), Color("#c77e9b"))

func _add_building(where: Vector3, wall_color: Color):
    var building := StaticBody3D.new()
    building.position = where
    add_child(building)
    var wall_material := StandardMaterial3D.new()
    wall_material.albedo_color = wall_color
    var roof_material := StandardMaterial3D.new()
    roof_material.albedo_color = Color("#704b3b")
    # Paredes com vão frontal para a porta.
    _building_box(building, Vector3(-2.35, 1.5, 0), Vector3(0.3, 3, 4), wall_material)
    _building_box(building, Vector3(2.35, 1.5, 0), Vector3(0.3, 3, 4), wall_material)
    _building_box(building, Vector3(0, 1.5, -1.85), Vector3(5, 3, 0.3), wall_material)
    _building_box(building, Vector3(-1.85, 1.5, 1.85), Vector3(1.3, 3, 0.3), wall_material)
    _building_box(building, Vector3(1.85, 1.5, 1.85), Vector3(1.3, 3, 0.3), wall_material)
    _building_box(building, Vector3(0, 2.65, 1.85), Vector3(2.4, 0.7, 0.3), wall_material)
    _building_box(building, Vector3(0, 3.35, 0), Vector3(5.8, 0.7, 4.8), roof_material)
    var door_pivot := Node3D.new()
    door_pivot.name = "InteractiveDoor"
    door_pivot.position = Vector3(-0.5, 0, 2.0)
    door_pivot.add_to_group("interactive_doors")
    door_pivot.set_meta("is_open", false)
    building.add_child(door_pivot)
    var door_body := StaticBody3D.new()
    door_pivot.add_child(door_body)
    var door := MeshInstance3D.new()
    var door_mesh := BoxMesh.new()
    door_mesh.size = Vector3(1.0, 2.0, 0.12)
    door.mesh = door_mesh
    door.position = Vector3(0.5, 1.0, 0)
    door.material_override = roof_material
    door_body.add_child(door)
    var door_collision := CollisionShape3D.new()
    var door_shape := BoxShape3D.new()
    door_shape.size = Vector3(1.0, 2.0, 0.16)
    door_collision.shape = door_shape
    door_collision.position = Vector3(0.5, 1.0, 0)
    door_body.add_child(door_collision)

func _building_box(parent: StaticBody3D, local_pos: Vector3, box_size: Vector3, material: StandardMaterial3D):
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = box_size
    mesh.mesh = box
    mesh.position = local_pos
    mesh.material_override = material
    parent.add_child(mesh)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = box_size
    collision.shape = shape
    collision.position = local_pos
    parent.add_child(collision)


func _make_battle_royale_island():
    # Estradas e pontos de interesse para transformar o terreno numa ilha Battle Royale.
    var poi_positions := [
        Vector3(-38, 0, -28),
        Vector3(36, 0, -34),
        Vector3(0, 0, 42),
        Vector3(-55, 0, -70),
        Vector3(52, 0, -68),
        Vector3(-62, 0, 35),
        Vector3(61, 0, 52)
    ]
    var road_pairs := [[0, 1], [0, 2], [0, 5], [1, 4], [1, 6], [2, 5], [2, 6], [3, 0], [3, 4]]
    for pair in road_pairs:
        _add_map_road(poi_positions[pair[0]], poi_positions[pair[1]])

    _add_poi_sign(Vector3(-38, 0, -20), "VILA VERDE")
    _add_poi_sign(Vector3(36, 0, -26), "PORTO AZUL")
    _add_poi_sign(Vector3(0, 0, 50), "FAZENDA SUL")
    _add_poi_sign(Vector3(-55, 0, -62), "TORRES DO NORTE")
    _add_poi_sign(Vector3(52, 0, -60), "CENTRAL DE ENERGIA")
    _add_poi_sign(Vector3(-62, 0, 43), "ACAMPAMENTO")
    _add_poi_sign(Vector3(61, 0, 60), "COLINAS")

    # Lago no lado leste da ilha.
    var lake := MeshInstance3D.new()
    var lake_mesh := CylinderMesh.new()
    lake_mesh.top_radius = 13.0
    lake_mesh.bottom_radius = 13.0
    lake_mesh.height = 0.12
    lake.mesh = lake_mesh
    lake.position = Vector3(91, -0.015, 5)
    var lake_material := StandardMaterial3D.new()
    lake_material.albedo_color = Color("#258bb5")
    lake_material.roughness = 0.28
    lake_material.metallic = 0.12
    lake.material_override = lake_material
    add_child(lake)

    # Árvores nas bordas e entre os pontos de interesse, sem lotar o centro.
    var tree_positions := [
        Vector3(-100, 0, -95), Vector3(-83, 0, -82), Vector3(-105, 0, -45),
        Vector3(-98, 0, 5), Vector3(-104, 0, 62), Vector3(-88, 0, 91),
        Vector3(-52, 0, 103), Vector3(-12, 0, 108), Vector3(35, 0, 104),
        Vector3(82, 0, 91), Vector3(105, 0, 55), Vector3(108, 0, 12),
        Vector3(104, 0, -38), Vector3(88, 0, -91), Vector3(45, 0, -105),
        Vector3(0, 0, -108), Vector3(-42, 0, -105), Vector3(20, 0, 72),
        Vector3(-20, 0, -52), Vector3(75, 0, 28), Vector3(-78, 0, 18),
        Vector3(18, 0, -82), Vector3(-18, 0, 78), Vector3(78, 0, -18)
    ]
    for tree_pos in tree_positions:
        _add_island_tree(tree_pos)


func _add_map_road(start: Vector3, finish: Vector3):
    var delta := finish - start
    var road := MeshInstance3D.new()
    var road_mesh := PlaneMesh.new()
    road_mesh.size = Vector2(6.0, delta.length())
    road.mesh = road_mesh
    road.position = (start + finish) * 0.5 + Vector3(0, 0.012, 0)
    road.rotation.y = atan2(delta.x, delta.z)
    var road_material := StandardMaterial3D.new()
    road_material.albedo_color = Color("#555b5d")
    road_material.roughness = 1.0
    road.material_override = road_material
    add_child(road)


func _add_poi_sign(where: Vector3, title: String):
    var sign := Label3D.new()
    sign.text = title
    sign.position = where + Vector3(0, 5.0, 0)
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sign.font_size = 42
    sign.pixel_size = 0.012
    sign.outline_size = 8
    sign.modulate = Color("#fff2b3")
    sign.no_depth_test = true
    add_child(sign)


func _add_island_tree(where: Vector3):
    var trunk := MeshInstance3D.new()
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.22
    trunk_mesh.bottom_radius = 0.34
    trunk_mesh.height = 2.2
    trunk.mesh = trunk_mesh
    trunk.position = where + Vector3(0, 1.1, 0)
    var trunk_material := StandardMaterial3D.new()
    trunk_material.albedo_color = Color("#76513a")
    trunk.material_override = trunk_material
    add_child(trunk)

    var crown := MeshInstance3D.new()
    var crown_mesh := SphereMesh.new()
    crown_mesh.radius = 1.45
    crown_mesh.height = 2.7
    crown.mesh = crown_mesh
    crown.position = where + Vector3(0, 2.8, 0)
    var crown_material := StandardMaterial3D.new()
    crown_material.albedo_color = Color("#347b48")
    crown_material.roughness = 1.0
    crown.material_override = crown_material
    add_child(crown)


func _make_mountains_and_landmarks():
    # Montanhas baixas nas bordas para dar contorno à ilha sem bloquear o centro.
    var mountain_data := [
        [Vector3(-112, 0, -72), Vector3(24, 15, 22)],
        [Vector3(-112, 0, 38), Vector3(28, 19, 26)],
        [Vector3(-72, 0, 112), Vector3(25, 16, 24)],
        [Vector3(8, 0, 116), Vector3(30, 21, 28)],
        [Vector3(92, 0, 104), Vector3(28, 18, 25)],
        [Vector3(116, 0, 38), Vector3(22, 16, 30)],
        [Vector3(112, 0, -72), Vector3(25, 17, 24)],
        [Vector3(38, 0, -116), Vector3(30, 20, 25)]
    ]
    for item in mountain_data:
        _add_island_mountain(item[0], item[1])

    # Construções maiores para funcionarem como marcos visuais e áreas de exploração.
    _add_large_landmark(Vector3(-38, 0, -28), Vector3(9, 7, 8), Color("#b97842"), "TORRE DA VILA")
    _add_large_landmark(Vector3(36, 0, -34), Vector3(10, 8, 9), Color("#548ba8"), "ARMAZÉM DO PORTO")
    _add_large_landmark(Vector3(52, 0, -68), Vector3(12, 6, 10), Color("#647b72"), "USINA")


func _add_island_mountain(where: Vector3, dimensions: Vector3):
    var mountain := StaticBody3D.new()
    mountain.position = where + Vector3(0, dimensions.y * 0.32, 0)
    var rock := MeshInstance3D.new()
    var rock_mesh := SphereMesh.new()
    rock_mesh.radius = 1.0
    rock_mesh.height = 2.0
    rock.mesh = rock_mesh
    rock.scale = dimensions * 0.5
    var rock_material := StandardMaterial3D.new()
    rock_material.albedo_color = Color("#687b68")
    rock_material.roughness = 1.0
    rock.material_override = rock_material
    mountain.add_child(rock)
    var collision := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = maxf(dimensions.x, maxf(dimensions.y, dimensions.z)) * 0.42
    collision.shape = shape
    collision.scale = Vector3(dimensions.x, dimensions.y, dimensions.z) / maxf(dimensions.x, maxf(dimensions.y, dimensions.z))
    mountain.add_child(collision)
    add_child(mountain)


func _add_large_landmark(where: Vector3, dimensions: Vector3, tint: Color, title_text: String):
    var building := StaticBody3D.new()
    building.position = where
    var wall_material := StandardMaterial3D.new()
    wall_material.albedo_color = tint
    wall_material.roughness = 0.9
    var roof_material := StandardMaterial3D.new()
    roof_material.albedo_color = tint.darkened(0.35)
    _building_box(building, Vector3(0, dimensions.y * 0.5, 0), dimensions, wall_material)
    _building_box(building, Vector3(0, dimensions.y + 0.35, 0), Vector3(dimensions.x + 1.2, 0.7, dimensions.z + 1.2), roof_material)
    add_child(building)
    var sign := Label3D.new()
    sign.text = title_text
    sign.position = where + Vector3(0, dimensions.y + 2.0, 0)
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sign.font_size = 38
    sign.pixel_size = 0.012
    sign.outline_size = 7
    sign.modulate = Color("#fff1bd")
    sign.no_depth_test = true
    add_child(sign)
