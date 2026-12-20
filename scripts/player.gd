extends CharacterBody3D

signal hit
signal shot(origin: Vector3, direction: Vector3, damage: int, distance: float)

var speed := 6.0
var jump_velocity := 5.5
var shoot_cooldown := 0.0
var invulnerability := 0.0
var camera: Camera3D
var body_mesh: MeshInstance3D
var head_mesh: MeshInstance3D
var camera_yaw := 0.0
var camera_pitch := 0.0
var first_person := true
var mouse_sensitivity := 0.003
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var weapon_index := 0
var weapon_names := ["GLOCK", "AK-47", "DOZE"]
var weapon_cooldowns := [0.28, 0.12, 0.72]
var weapon_magazines := [12, 24, 4]
var weapon_distances := [35.0, 50.0, 30.0]
var ammo := 12
var reserve_ammo := 72
var reload_timer := 0.0
var is_reloading := false
var zoom_enabled := false
var normal_fov := 75.0
var zoom_fov := 30.0
var health := 100
var shield := 0
var stamina := 100.0
var weapon_damage := [20, 12, 45]
var weapon_reserve := [72, 144, 24]
var weapon_ammo := [12, 24, 4]
var weapon_icons := ["GLOCK", "AK-47", "DOZE"]
var mobile_look_touch := -1
var loot_cooldown := 0.0

func _ready():
    _build_player()
    _build_camera()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_player():
    var body = CapsuleMesh.new()
    body.radius = 0.42
    body.height = 1.55
    body_mesh = MeshInstance3D.new()
    body_mesh.mesh = body
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color("#36c985")
    body_mesh.material_override = mat
    body_mesh.position.y = 0.95
    add_child(body_mesh)

    var head = MeshInstance3D.new()
    head_mesh = head
    var sphere = SphereMesh.new()
    sphere.radius = 0.3
    sphere.height = 0.6
    head.mesh = sphere
    var hm = StandardMaterial3D.new()
    hm.albedo_color = Color("#f0c9a0")
    head.material_override = hm
    head.position.y = 1.85
    add_child(head)

    var gun = MeshInstance3D.new()
    var gunmesh = BoxMesh.new()
    gunmesh.size = Vector3(0.18, 0.18, 0.8)
    gun.mesh = gunmesh
    var gm = StandardMaterial3D.new()
    gm.albedo_color = Color("#303b50")
    gun.material_override = gm
    gun.position = Vector3(0.35, 1.2, -0.48)
    add_child(gun)

    var shape = CollisionShape3D.new()
    var capsule = CapsuleShape3D.new()
    capsule.radius = 0.4
    capsule.height = 1.8
    shape.shape = capsule
    shape.position.y = 0.9
    add_child(shape)

func _build_camera():
    camera = Camera3D.new()
    camera.current = true
    add_child(camera)
    _update_camera()

func _update_camera():
    if first_person:
        # Primeira pessoa: câmera na altura dos olhos.
        camera.position = Vector3(0, 1.62, 0)
        camera.rotation = Vector3(-camera_pitch, camera_yaw - rotation.y, 0)
        body_mesh.visible = false
        head_mesh.visible = false
    else:
        # Terceira pessoa: câmera atrás e um pouco acima do personagem.
        var distance := 6.0
        var horizontal := Vector2(sin(camera_yaw), cos(camera_yaw)) * distance
        camera.position = Vector3(horizontal.x, 2.8 + camera_pitch * 2.0, horizontal.y)
        camera.look_at(global_position + Vector3(0, 1.2, 0), Vector3.UP)
        body_mesh.visible = true
        head_mesh.visible = true

func _unhandled_input(event):
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        camera_yaw -= event.relative.x * mouse_sensitivity
        camera_pitch = clamp(camera_pitch + event.relative.y * mouse_sensitivity, -1.2, 1.2)
        _update_camera()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
        equip_weapon((weapon_index + 1) % weapon_names.size())
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
        equip_weapon((weapon_index - 1 + weapon_names.size()) % weapon_names.size())
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
        toggle_zoom()
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_1:
            equip_weapon(0)
        elif event.keycode == KEY_2:
            equip_weapon(1)
        elif event.keycode == KEY_3:
            equip_weapon(2)
        elif event.keycode == KEY_R:
            reload_weapon()
        elif event.keycode == KEY_Z:
            toggle_zoom()
        elif event.keycode == KEY_B:
            var main = get_parent()
            if main.has_method("build_wall"):
                main.build_wall()
        elif event.keycode == KEY_C:
            # C (câmera) alterna entre primeira e terceira pessoa.
            first_person = not first_person
            _update_camera()
        elif event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
        equip_weapon((weapon_index + 1) % weapon_names.size())
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
        equip_weapon((weapon_index - 1 + weapon_names.size()) % weapon_names.size())
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
        toggle_zoom()
    elif event is InputEventScreenTouch and event.pressed:
        mobile_look_touch = event.index
    elif event is InputEventScreenTouch and not event.pressed and event.index == mobile_look_touch:
        mobile_look_touch = -1
    elif event is InputEventScreenDrag and event.index == mobile_look_touch:
        camera_yaw -= event.relative.x * 0.006
        camera_pitch = clamp(camera_pitch + event.relative.y * 0.006, -1.2, 1.2)
        _update_camera()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta):
    shoot_cooldown = max(0.0, shoot_cooldown - delta)
    if is_reloading:
        reload_timer -= delta
        if reload_timer <= 0.0:
            var needed = weapon_magazines[weapon_index] - ammo
            var loaded = min(needed, reserve_ammo)
            ammo += loaded
            reserve_ammo -= loaded
            weapon_ammo[weapon_index] = ammo
            weapon_reserve[weapon_index] = reserve_ammo
            is_reloading = false
    invulnerability = max(0.0, invulnerability - delta)

    var x := 0.0
    var z := 0.0
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        x += 1.0
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        z -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        z += 1.0

    var input_dir := Vector2(x, z)
    var controller_shoot := false
    var controller_jump := false
    var pads := Input.get_connected_joypads()
    if not pads.is_empty():
        var pad := pads[0]
        var left_stick := Vector2(
            Input.get_joy_axis(pad, JOY_AXIS_LEFT_X),
            Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
        )
        if left_stick.length() > 0.18:
            input_dir += left_stick
        var right_stick := Vector2(
            Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X),
            Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
        )
        if right_stick.length() > 0.18:
            camera_yaw -= right_stick.x * delta * 2.8
            camera_pitch = clamp(camera_pitch + right_stick.y * delta * 2.0, -1.2, 1.2)
        controller_jump = Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
        controller_shoot = Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.25

    var main = get_parent()
    if main.get("touch_move") != null:
        input_dir += main.touch_move
    input_dir = input_dir.limit_length()

    var forward := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
    var right := Vector3(cos(camera_yaw), 0, -sin(camera_yaw))
    var move_dir := (right * input_dir.x + forward * -input_dir.y).normalized()
    var moving_fast := Input.is_key_pressed(KEY_SHIFT) and stamina > 0.0 and input_dir.length() > 0.1
    if moving_fast:
        stamina = max(0.0, stamina - 24.0 * delta)
    else:
        stamina = min(100.0, stamina + 16.0 * delta)
    var current_speed := 9.0 if moving_fast else speed
    velocity.x = move_dir.x * current_speed
    velocity.z = move_dir.z * current_speed

    if not is_on_floor():
        velocity.y -= gravity * delta
    elif Input.is_key_pressed(KEY_SPACE) or controller_jump:
        velocity.y = jump_velocity

    # O personagem acompanha suavemente a direção da câmera,
    # permitindo andar de lado sem virar instantaneamente.
    rotation.y = lerp_angle(rotation.y, camera_yaw, min(1.0, delta * 7.0))

    # Se cair para fora do mapa, volta ao ponto inicial.
    if global_position.y < -8.0:
        global_position = Vector3(0, 0.2, 5)
        velocity = Vector3.ZERO
        invulnerability = 1.5

    move_and_slide()
    _update_camera()

    if Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or main.get("fire_pressed") or controller_shoot:
        _shoot()

func _shoot():
    if shoot_cooldown > 0.0 or is_reloading:
        return
    if ammo <= 0:
        reload_weapon()
        return
    ammo -= 1
    weapon_ammo[weapon_index] = ammo
    shoot_cooldown = weapon_cooldowns[weapon_index]
    var direction = -camera.global_transform.basis.z
    shot.emit(camera.global_position, direction, weapon_damage[weapon_index], weapon_distances[weapon_index])

func equip_weapon(index: int):
    if index < 0 or index >= weapon_names.size():
        return
    weapon_index = index
    ammo = weapon_ammo[index]
    reserve_ammo = weapon_reserve[index]
    is_reloading = false

func reload_weapon():
    if is_reloading or ammo >= weapon_magazines[weapon_index] or weapon_reserve[weapon_index] <= 0:
        return
    is_reloading = true
    reload_timer = [1.0, 1.45, 1.65][weapon_index]

func toggle_zoom():
    zoom_enabled = not zoom_enabled
    camera.fov = zoom_fov if zoom_enabled else normal_fov

func take_hit():
    if invulnerability > 0:
        return
    invulnerability = 0.8
    var damage_taken := 20
    var absorbed = min(shield, damage_taken)
    shield -= absorbed
    health = max(0, health - (damage_taken - absorbed))
    hit.emit()

func set_character(character_id: int):
    var mat := StandardMaterial3D.new()
    if character_id == 0:
        var box := BoxMesh.new()
        box.size = Vector3(0.9, 1.25, 0.55)
        body_mesh.mesh = box
        mat.albedo_color = Color("#f5d52f")
    elif character_id == 1:
        var capsule := CapsuleMesh.new()
        capsule.radius = 0.42
        capsule.height = 1.55
        body_mesh.mesh = capsule
        mat.albedo_color = Color("#f4d21e")
    else:
        var capsule := CapsuleMesh.new()
        capsule.radius = 0.42
        capsule.height = 1.55
        body_mesh.mesh = capsule
        mat.albedo_color = Color("#36c985")
    body_mesh.material_override = mat

func collect_loot(kind: String, amount: int, weapon_id: int = -1):
    if kind == "shield":
        shield = min(100, shield + amount)
    elif kind == "ammo":
        weapon_reserve[weapon_index] += amount
        reserve_ammo = weapon_reserve[weapon_index]
    elif kind == "weapon" and weapon_id >= 0:
        equip_weapon(weapon_id)
