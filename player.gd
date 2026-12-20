extends CharacterBody3D

signal hit
signal shot(origin: Vector3, direction: Vector3)

var speed := 6.0
var shoot_cooldown := 0.0
var invulnerability := 0.0
var camera: Camera3D
var body_mesh: MeshInstance3D
var gun_tip: Marker3D

func _ready():
    _build_player()
    _build_camera()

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
    camera.position = Vector3(0, 4.2, 7.5)
    camera.rotation_degrees = Vector3(-19, 0, 0)
    camera.current = true
    add_child(camera)

func _physics_process(delta):
    shoot_cooldown = max(0.0, shoot_cooldown - delta)
    invulnerability = max(0.0, invulnerability - delta)
    var input_dir = Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    var main = get_parent()
    if main.get("touch_move") != null:
        input_dir += main.touch_move
    input_dir = input_dir.limit_length()
    var move = Vector3(input_dir.x, 0, input_dir.y)
    velocity.x = move.x * speed
    velocity.z = move.z * speed
    if move.length() > 0.1:
        look_at(global_position + move, Vector3.UP)
    move_and_slide()
    if Input.is_action_pressed("ui_accept") or main.get("fire_pressed"):
        _shoot()

func _shoot():
    if shoot_cooldown > 0:
        return
    var main = get_parent()
    if main.ammo_count <= 0:
        return
    main.ammo_count -= 1
    shoot_cooldown = 0.28
    var direction = -global_transform.basis.z
    shot.emit(global_position + Vector3(0, 1.25, 0), direction)

func take_hit():
    if invulnerability > 0:
        return
    invulnerability = 1.0
    hit.emit()
