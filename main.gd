const JoystickScript = preload("res://scripts/virtual_joystick.gd")
extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")

var player
var enemies := []
var score := 0
var lives := 3
var spawn_timer := 0.0
var game_over := false
var score_label: Label
var life_label: Label
var message_label: Label
var touch_move := Vector2.ZERO
var fire_pressed := false

func _ready():
    _make_world()
    _make_ui()
    player = CharacterBody3D.new()
    player.set_script(PlayerScript)
    add_child(player)
    player.position = Vector3(0, 0, 5)
    player.hit.connect(_on_player_hit)
    player.shot.connect(_on_player_shot)
    _spawn_enemy()
    _spawn_enemy()

func _process(delta):
    if game_over:
        return
    spawn_timer += delta
    if spawn_timer > max(1.0, 3.2 - score * 0.015):
        spawn_timer = 0
        _spawn_enemy()
    for e in enemies.duplicate():
        if not is_instance_valid(e):
            enemies.erase(e)
    score_label.text = "PONTOS: %d" % score
    life_label.text = "VIDAS: %d" % lives

func _make_world():
    var env = WorldEnvironment.new()
    var environment = Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.65, 0.75, 0.9)
    environment.ambient_light_energy = 0.8
    env.environment = environment
    add_child(env)

    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -30, 0)
    sun.light_energy = 1.2
    add_child(sun)

    var floor_body = StaticBody3D.new()
    var floor_mesh = MeshInstance3D.new()
    var plane = PlaneMesh.new()
    plane.size = Vector2(42, 42)
    floor_mesh.mesh = plane
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.19, 0.34, 0.27)
    floor_mesh.material_override = mat
    floor_body.add_child(floor_mesh)
    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = Vector3(42, 0.2, 42)
    collision.shape = shape
    collision.position.y = -0.1
    floor_body.add_child(collision)
    floor_body.position.y = -0.15
    add_child(floor_body)

    for i in range(12):
        var block = MeshInstance3D.new()
        var box = BoxMesh.new()
        box.size = Vector3(randf_range(1.2, 3.0), randf_range(1.0, 3.5), randf_range(1.2, 3.0))
        block.mesh = box
        var bm = StandardMaterial3D.new()
        bm.albedo_color = [Color("#66788a"), Color("#9a795d"), Color("#526b65")][i % 3]
        block.material_override = bm
        block.position = Vector3(randf_range(-17, 17), box.size.y / 2.0, randf_range(-17, 17))
        add_child(block)

func _make_ui():
    var layer = CanvasLayer.new()
    add_child(layer)
    var panel = PanelContainer.new()
    panel.position = Vector2(14, 12)
    panel.custom_minimum_size = Vector2(230, 70)
    layer.add_child(panel)
    var vbox = VBoxContainer.new()
    panel.add_child(vbox)
    score_label = Label.new()
    score_label.text = "PONTOS: 0"
    score_label.add_theme_font_size_override("font_size", 22)
    vbox.add_child(score_label)
    life_label = Label.new()
    life_label.text = "VIDAS: 3"
    life_label.add_theme_font_size_override("font_size", 20)
    vbox.add_child(life_label)

    message_label = Label.new()
    message_label.text = "OPERAÇÃO CLEBER 3D"
    message_label.position = Vector2(300, 12)
    message_label.add_theme_font_size_override("font_size", 24)
    layer.add_child(message_label)

    var joystick_hint = Label.new()
    joystick_hint.text = "MOVER: WASD / JOYSTICK"
    joystick_hint.position = Vector2(18, 480)
    joystick_hint.add_theme_font_size_override("font_size", 16)
    layer.add_child(joystick_hint)

    var fire = Button.new()
    fire.text = "ATIRAR"
    fire.position = Vector2(810, 430)
    fire.custom_minimum_size = Vector2(125, 75)
    fire.button_down.connect(func(): fire_pressed = true)
    fire.button_up.connect(func(): fire_pressed = false)
    layer.add_child(fire)

    var up = Button.new()
    up.text = "▲"
    up.position = Vector2(105, 390)
    up.custom_minimum_size = Vector2(55, 48)
    layer.add_child(up)
    up.button_down.connect(func(): touch_move.y = -1)
    up.button_up.connect(func(): if touch_move.y < 0: touch_move.y = 0)

    var down = Button.new()
    down.text = "▼"
    down.position = Vector2(105, 470)
    down.custom_minimum_size = Vector2(55, 48)
    layer.add_child(down)
    down.button_down.connect(func(): touch_move.y = 1)
    down.button_up.connect(func(): if touch_move.y > 0: touch_move.y = 0)

    var left = Button.new()
    left.text = "◀"
    left.position = Vector2(45, 430)
    left.custom_minimum_size = Vector2(55, 48)
    layer.add_child(left)
    left.button_down.connect(func(): touch_move.x = -1)
    left.button_up.connect(func(): if touch_move.x < 0: touch_move.x = 0)

    var right = Button.new()
    right.text = "▶"
    right.position = Vector2(165, 430)
    right.custom_minimum_size = Vector2(55, 48)
    layer.add_child(right)
    right.button_down.connect(func(): touch_move.x = 1)
    right.button_up.connect(func(): if touch_move.x > 0: touch_move.x = 0)

func _spawn_enemy():
    if enemies.size() >= 10:
        return
    var enemy = CharacterBody3D.new()
    enemy.set_script(EnemyScript)
    add_child(enemy)
    var angle = randf() * TAU
    enemy.position = Vector3(cos(angle) * randf_range(9, 15), 0, sin(angle) * randf_range(9, 15))
    enemy.target = player
    enemy.destroyed.connect(_on_enemy_destroyed)
    enemy.reached_player.connect(_on_player_hit)
    enemies.append(enemy)

func _on_player_shot(origin: Vector3, direction: Vector3):
    var space = get_world_3d().direct_space_state
    var query = PhysicsRayQueryParameters3D.create(origin, origin + direction * 24.0)
    query.exclude = [player.get_rid()]
    var result = space.intersect_ray(query)
    if result and result.collider and result.collider.has_method("take_hit"):
        result.collider.take_hit()

func _on_enemy_destroyed(enemy):
    enemies.erase(enemy)
    score += 10

func _on_player_hit():
    if game_over:
        return
    lives -= 1
    if lives <= 0:
        game_over = true
        message_label.text = "FIM DE JOGO!  PONTOS: %d" % score
    else:
        message_label.text = "CUIDADO! RESTAM %d VIDAS" % lives

func _input(event):
    if event is InputEventKey and event.pressed and event.keycode == KEY_R and game_over:
        get_tree().reload_current_scene()
