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
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var walk_phase := 0.0
var camera_yaw := 0.0
var camera_pitch := 0.0
var first_person := true
var mouse_sensitivity := 0.003
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var weapon_index := 0
var weapon_names := ["Pulso", "Rajada", "Onda", "Arco Prisma", "Disco Solar", "Lança-Bolhas", "Eco Sônico", "Raio Boreal", "Martelo de Luz", "Canhão de Tinta", "Bumerangue Estelar", "Orbe Gravitacional"]
var weapon_cooldowns := [0.28, 0.18, 0.72, 0.48, 0.55, 0.38, 0.62, 0.44, 0.82, 0.58, 0.5, 0.9]
var weapon_magazines := [12, 24, 4, 8, 6, 18, 5, 10, 3, 14, 6, 4]
var weapon_distances := [35.0, 50.0, 30.0, 42.0, 48.0, 26.0, 55.0, 46.0, 18.0, 32.0, 38.0, 44.0]
var ammo := 12
var reserve_ammo := 72
var reload_timer := 0.0
var is_reloading := false
var zoom_enabled := false
var normal_fov := 75.0
var zoom_fov := 30.0
var health := 100
var shield := 100
var stamina := 100.0
var weapon_damage := [20, 12, 45, 24, 18, 9, 30, 16, 50, 11, 22, 35]
var weapon_reserve := [72, 144, 24, 48, 36, 108, 30, 60, 18, 84, 36, 24]
var weapon_ammo := [12, 24, 4, 8, 6, 18, 5, 10, 3, 14, 6, 4]
var weapon_icons := ["PULSO", "RAJADA", "ONDA", "ARCO", "DISCO", "BOLHAS", "ECO", "RAIO", "MARTELO", "TINTA", "BUMERANGUE", "ORBE"]
var mobile_look_touch := -1
var loot_cooldown := 0.0
var controller_prev_reload := false
var controller_prev_weapon := false
var controller_prev_build := false
var controller_prev_build_left := false
var controller_prev_build_right := false
var mobile_jump_requested := false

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

    left_leg_pivot = _make_character_limb(Vector3(-0.19, 0.66, 0), 0.16, 0.78, Color("#263b55"))
    right_leg_pivot = _make_character_limb(Vector3(0.19, 0.66, 0), 0.16, 0.78, Color("#263b55"))
    left_arm_pivot = _make_character_limb(Vector3(-0.48, 1.27, 0), 0.13, 0.72, Color("#36c985"))
    right_arm_pivot = _make_character_limb(Vector3(0.48, 1.27, 0), 0.13, 0.72, Color("#36c985"))

    # Braço direito e arma estilizada para a visão em terceira pessoa.
    var third_person_rig := Node3D.new()
    third_person_rig.name = "ThirdPersonWeapon"
    third_person_rig.position = Vector3(0.43, 1.28, -0.38)
    add_child(third_person_rig)
    var sleeve_mat := StandardMaterial3D.new()
    sleeve_mat.albedo_color = Color("#263b55")
    _add_weapon_box(third_person_rig, "RightSleeve", Vector3(0.22, 0.24, 0.48), Vector3(0.02, -0.04, 0.12), sleeve_mat)
    var glove_mat := StandardMaterial3D.new()
    glove_mat.albedo_color = Color("#20252d")
    _add_weapon_box(third_person_rig, "RightGlove", Vector3(0.19, 0.15, 0.18), Vector3(0.02, -0.13, -0.22), glove_mat)
    _build_weapon_model(third_person_rig, false)


    var shape = CollisionShape3D.new()
    var capsule = CapsuleShape3D.new()
    capsule.radius = 0.4
    capsule.height = 1.8
    shape.shape = capsule
    shape.position.y = 0.9
    add_child(shape)


func _make_character_limb(pos: Vector3, radius: float, height: float, color: Color) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    var limb := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    limb.mesh = capsule
    limb.position.y = -height * 0.34
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.85
    limb.material_override = material
    pivot.add_child(limb)
    add_child(pivot)
    return pivot

func _add_weapon_box(parent: Node3D, node_name: String, box_size: Vector3, local_pos: Vector3, material: StandardMaterial3D):
    var part := MeshInstance3D.new()
    part.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = box_size
    part.mesh = mesh
    part.position = local_pos
    part.material_override = material
    parent.add_child(part)
    return part

func _add_weapon_cylinder(parent: Node3D, node_name: String, radius: float, height: float, local_pos: Vector3, material: StandardMaterial3D):
    var part := MeshInstance3D.new()
    part.name = node_name
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    part.mesh = mesh
    part.position = local_pos
    part.rotation.x = PI / 2.0
    part.material_override = material
    parent.add_child(part)
    return part

func _build_weapon_model(parent: Node3D, first_person_view: bool):
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color("#252b35")
    dark.metallic = 0.55
    dark.roughness = 0.38
    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color("#566273")
    metal.metallic = 0.7
    metal.roughness = 0.32
    var grip := StandardMaterial3D.new()
    grip.albedo_color = Color("#704b35")
    grip.roughness = 0.85

    # Peças geométricas simples: modelo de jogo estilizado, sem mecanismo funcional.
    var receiver_size := Vector3(0.16, 0.16, 0.48)
    var barrel_length := 0.30
    if weapon_index == 1:
        receiver_size = Vector3(0.19, 0.18, 0.62)
        barrel_length = 0.48
    elif weapon_index == 2:
        receiver_size = Vector3(0.23, 0.20, 0.55)
        barrel_length = 0.38

    _add_weapon_box(parent, "WeaponReceiver", receiver_size, Vector3(0, 0, -0.05), dark)
    _add_weapon_cylinder(parent, "WeaponBarrel", 0.035 if weapon_index != 2 else 0.055, barrel_length, Vector3(0, 0.015, -0.43 - (barrel_length - 0.30) * 0.5), metal)
    _add_weapon_box(parent, "WeaponTop", Vector3(0.10, 0.055, receiver_size.z * 0.72), Vector3(0, 0.105, -0.07), metal)
    _add_weapon_box(parent, "WeaponGrip", Vector3(0.11, 0.22, 0.13), Vector3(0, -0.17, 0.09), grip)
    if weapon_index == 1:
        _add_weapon_box(parent, "WeaponStock", Vector3(0.15, 0.15, 0.28), Vector3(0, 0.015, 0.37), grip)
        _add_weapon_box(parent, "WeaponMagazine", Vector3(0.13, 0.25, 0.17), Vector3(0, -0.19, -0.04), dark)
        _add_weapon_box(parent, "FrontSight", Vector3(0.045, 0.09, 0.06), Vector3(0, 0.13, -0.42), metal)
    elif weapon_index == 2:
        _add_weapon_box(parent, "ShotgunForeEnd", Vector3(0.20, 0.13, 0.24), Vector3(0, -0.035, -0.30), grip)
        _add_weapon_box(parent, "ShotgunStock", Vector3(0.16, 0.16, 0.25), Vector3(0, 0.015, 0.34), grip)
    elif weapon_index == 3:
        _add_weapon_box(parent, "PrismBowFrame", Vector3(0.08, 0.55, 0.10), Vector3(0, 0.04, -0.16), metal)
        _add_weapon_box(parent, "PrismBowGrip", Vector3(0.16, 0.18, 0.16), Vector3(0, -0.08, -0.12), grip)
    elif weapon_index == 4 or weapon_index == 10:
        var disc_mesh := CylinderMesh.new()
        disc_mesh.top_radius = 0.22
        disc_mesh.bottom_radius = 0.22
        disc_mesh.height = 0.10
        var disc := MeshInstance3D.new()
        disc.mesh = disc_mesh
        disc.rotation.x = PI / 2.0
        disc.position.z = -0.35
        disc.material_override = metal
        parent.add_child(disc)
    elif weapon_index == 5:
        _add_weapon_box(parent, "BubbleTank", Vector3(0.25, 0.25, 0.30), Vector3(0, 0.0, 0.08), grip)
        _add_weapon_cylinder(parent, "BubbleNozzle", 0.10, 0.22, Vector3(0, 0.02, -0.43), metal)
    elif weapon_index == 6 or weapon_index == 7:
        var orb := MeshInstance3D.new()
        var orb_mesh := SphereMesh.new()
        orb_mesh.radius = 0.16
        orb_mesh.height = 0.32
        orb.mesh = orb_mesh
        orb.position.z = -0.38
        var orb_mat := StandardMaterial3D.new()
        orb_mat.albedo_color = Color("#4fdfff") if weapon_index == 7 else Color("#b56cff")
        orb_mat.emission_enabled = true
        orb_mat.emission = orb_mat.albedo_color * 0.45
        orb.material_override = orb_mat
        parent.add_child(orb)
    elif weapon_index == 8:
        _add_weapon_box(parent, "LightHammerHead", Vector3(0.42, 0.22, 0.18), Vector3(0, 0.08, -0.18), metal)
        _add_weapon_cylinder(parent, "LightHammerHandle", 0.035, 0.42, Vector3(0, -0.22, -0.18), grip)
    elif weapon_index == 9:
        _add_weapon_box(parent, "PaintTank", Vector3(0.22, 0.28, 0.25), Vector3(0, 0.0, 0.12), grip)
        _add_weapon_cylinder(parent, "PaintNozzle", 0.08, 0.24, Vector3(0, 0.02, -0.40), metal)
    elif weapon_index == 11:
        var gravity_orb := MeshInstance3D.new()
        var gravity_mesh := SphereMesh.new()
        gravity_mesh.radius = 0.20
        gravity_mesh.height = 0.40
        gravity_orb.mesh = gravity_mesh
        gravity_orb.position.z = -0.38
        var gravity_mat := StandardMaterial3D.new()
        gravity_mat.albedo_color = Color("#9865ed")
        gravity_mat.emission_enabled = true
        gravity_mat.emission = Color("#5424a8")
        gravity_orb.material_override = gravity_mat
        parent.add_child(gravity_orb)
    else:
        _add_weapon_box(parent, "PistolSlide", Vector3(0.17, 0.07, 0.32), Vector3(0, 0.12, -0.08), metal)

func _refresh_weapon_models():
    var third := get_node_or_null("ThirdPersonWeapon")
    var first := camera.get_node_or_null("FirstPersonWeapon") if is_instance_valid(camera) else null
    if is_instance_valid(third):
        for child in third.get_children().duplicate():
            if child.name != "RightSleeve" and child.name != "RightGlove":
                third.remove_child(child)
                child.free()
        _build_weapon_model(third, false)
    if is_instance_valid(first):
        for child in first.get_children().duplicate():
            if child.name != "RightSleeve" and child.name != "RightGlove":
                first.remove_child(child)
                child.free()
        _build_weapon_model(first, true)

func _build_camera():
    camera = Camera3D.new()
    camera.current = true
    add_child(camera)
    # Modelo 3D preso à câmera: aparece no canto inferior direito em primeira pessoa.
    var first_person_rig := Node3D.new()
    first_person_rig.name = "FirstPersonWeapon"
    first_person_rig.position = Vector3(0.34, -0.30, -0.62)
    camera.add_child(first_person_rig)
    var sleeve_mat := StandardMaterial3D.new()
    sleeve_mat.albedo_color = Color("#263b55")
    _add_weapon_box(first_person_rig, "RightSleeve", Vector3(0.20, 0.22, 0.42), Vector3(0.13, -0.16, 0.18), sleeve_mat)
    var glove_mat := StandardMaterial3D.new()
    glove_mat.albedo_color = Color("#20252d")
    _add_weapon_box(first_person_rig, "RightGlove", Vector3(0.17, 0.14, 0.17), Vector3(0.08, -0.10, -0.12), glove_mat)
    _build_weapon_model(first_person_rig, true)
    _update_camera()

func _update_camera():
    if first_person:
        # Primeira pessoa: câmera na altura dos olhos.
        camera.position = Vector3(0, 1.62, 0)
        camera.rotation = Vector3(-camera_pitch, camera_yaw - rotation.y, 0)
        body_mesh.visible = false
        head_mesh.visible = false
        get_node("ThirdPersonWeapon").visible = false
        camera.get_node("FirstPersonWeapon").visible = true
    else:
        # Terceira pessoa: câmera atrás e um pouco acima do personagem.
        var distance := 6.0
        var horizontal := Vector2(sin(camera_yaw), cos(camera_yaw)) * distance
        var camera_right := Vector3(cos(camera_yaw), 0, -sin(camera_yaw))
        # Câmera sobre o ombro direito: personagem fica à esquerda,
        # enquanto o centro da tela continua sendo o ponto de mira.
        camera.position = Vector3(horizontal.x, 2.8 + camera_pitch * 2.0, horizontal.y) + camera_right * 1.15
        camera.look_at(global_position + Vector3(0, 1.2, 0) + camera_right * 1.15, Vector3.UP)
        body_mesh.visible = true
        head_mesh.visible = true
        get_node("ThirdPersonWeapon").visible = true
        camera.get_node("FirstPersonWeapon").visible = false

func _unhandled_input(event):
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        camera_yaw -= event.relative.x * mouse_sensitivity
        camera_pitch = clamp(camera_pitch + event.relative.y * mouse_sensitivity, -1.2, 1.2)
        _update_camera()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
        var main = get_parent()
        if main.get("build_tool_active"):
            main.cycle_build_piece(1)
        else:
            equip_weapon((weapon_index + 1) % weapon_names.size())
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
        var main = get_parent()
        if main.get("build_tool_active"):
            main.cycle_build_piece(-1)
        else:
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
            if main.has_method("build_selected_piece"):
                main.build_selected_piece()
        elif event.keycode == KEY_Q:
            var main = get_parent()
            if main.has_method("cycle_build_piece"):
                main.cycle_build_piece(1)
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
    var controller_reload := false
    var controller_next_weapon := false
    var controller_build := false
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
        controller_shoot = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.25 or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
        controller_reload = Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
        controller_next_weapon = Input.is_joy_button_pressed(pad, JOY_BUTTON_Y)
        controller_build = Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
        var build_left := Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)
        var build_right := Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)
        var game_root = get_parent()
        if build_left and not controller_prev_build_left and game_root.has_method("cycle_build_piece"):
            game_root.cycle_build_piece(-1)
        if build_right and not controller_prev_build_right and game_root.has_method("cycle_build_piece"):
            game_root.cycle_build_piece(1)
        controller_prev_build_left = build_left
        controller_prev_build_right = build_right
        if controller_reload and not controller_prev_reload:
            reload_weapon()
        if controller_next_weapon and not controller_prev_weapon:
            equip_weapon((weapon_index + 1) % weapon_names.size())
        if controller_build and not controller_prev_build:
            if game_root.has_method("build_selected_piece"):
                game_root.build_selected_piece()
        controller_prev_reload = controller_reload
        controller_prev_weapon = controller_next_weapon
        controller_prev_build = controller_build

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
        var parachute := get_node_or_null("ParachuteRig")
        if is_instance_valid(parachute):
            velocity.y = max(velocity.y - gravity * delta * 0.12, -3.2)
        else:
            velocity.y -= gravity * delta
    elif Input.is_key_pressed(KEY_SPACE) or controller_jump or mobile_jump_requested:
        velocity.y = jump_velocity
    mobile_jump_requested = false

    # O personagem acompanha suavemente a direção da câmera,
    # permitindo andar de lado sem virar instantaneamente.
    rotation.y = lerp_angle(rotation.y, camera_yaw, min(1.0, delta * 7.0))

    # Se cair para fora do mapa, volta ao ponto inicial.
    if global_position.y < -8.0:
        global_position = Vector3(0, 0.2, 5)
        velocity = Vector3.ZERO
        invulnerability = 1.5

    move_and_slide()

    var horizontal_speed := Vector2(velocity.x, velocity.z).length()
    if is_on_floor() and horizontal_speed > 0.25:
        walk_phase += delta * (10.0 if moving_fast else 7.0)
        left_leg_pivot.rotation.x = sin(walk_phase) * 0.62
        right_leg_pivot.rotation.x = -sin(walk_phase) * 0.62
        left_arm_pivot.rotation.x = -sin(walk_phase) * 0.42
        right_arm_pivot.rotation.x = sin(walk_phase) * 0.42
    else:
        left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, 0.0, delta * 9.0)
        right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, 0.0, delta * 9.0)
        left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, 0.0, delta * 9.0)
        right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, 0.0, delta * 9.0)

    if is_on_floor():
        var landed_parachute := get_node_or_null("ParachuteRig")
        if is_instance_valid(landed_parachute):
            landed_parachute.queue_free()
    _update_camera()

    if (main.get("fire_pressed") or controller_shoot or (not OS.has_feature("android") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))) and not main.get("build_tool_active"):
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
    _refresh_weapon_models()
    ammo = weapon_ammo[index]
    reserve_ammo = weapon_reserve[index]
    is_reloading = false

func reload_weapon():
    if is_reloading or ammo >= weapon_magazines[weapon_index] or weapon_reserve[weapon_index] <= 0:
        return
    is_reloading = true
    reload_timer = [1.0, 1.45, 1.65, 1.25, 1.3, 1.1, 1.5, 1.2, 1.8, 1.15, 1.35, 1.7][weapon_index]

func toggle_zoom():
    zoom_enabled = not zoom_enabled
    camera.fov = zoom_fov if zoom_enabled else normal_fov

func take_hit():
    if invulnerability > 0:
        return
    invulnerability = 0.8
    var damage_taken := 8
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
        var target_weapon := weapon_index if weapon_id < 0 else clampi(weapon_id, 0, weapon_names.size() - 1)
        weapon_reserve[target_weapon] += amount
        if target_weapon == weapon_index:
            reserve_ammo = weapon_reserve[target_weapon]
    elif kind == "weapon" and weapon_id >= 0:
        equip_weapon(weapon_id)
        weapon_reserve[weapon_id] += amount
        reserve_ammo = weapon_reserve[weapon_id]

func request_mobile_jump():
    mobile_jump_requested = true
