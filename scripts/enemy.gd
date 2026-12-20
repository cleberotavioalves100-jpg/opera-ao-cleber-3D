extends CharacterBody3D

signal destroyed(enemy)
signal reached_player

var target: Node3D
var speed := 2.0
var hp := 2
var body_mesh: MeshInstance3D

func _ready():
    var mesh = SphereMesh.new()
    mesh.radius = 0.65
    mesh.height = 1.3
    body_mesh = MeshInstance3D.new()
    body_mesh.mesh = mesh
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color("#f39b45")
    mat.emission_enabled = true
    mat.emission = Color("#7c3510")
    body_mesh.material_override = mat
    body_mesh.position.y = 0.75
    add_child(body_mesh)

    var eye = MeshInstance3D.new()
    var eye_mesh = BoxMesh.new()
    eye_mesh.size = Vector3(0.55, 0.12, 0.12)
    eye.mesh = eye_mesh
    var eye_mat = StandardMaterial3D.new()
    eye_mat.albedo_color = Color("#fff2a6")
    eye.material_override = eye_mat
    eye.position = Vector3(0, 0.85, -0.58)
    add_child(eye)

    var collision = CollisionShape3D.new()
    var sphere = SphereShape3D.new()
    sphere.radius = 0.65
    collision.shape = sphere
    collision.position.y = 0.75
    add_child(collision)

func _physics_process(delta):
    if not is_instance_valid(target):
        return
    var direction = target.global_position - global_position
    direction.y = 0
    if direction.length() > 1.25:
        direction = direction.normalized()
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        look_at(global_position + direction, Vector3.UP)
        move_and_slide()
    else:
        reached_player.emit()
        queue_free()

func take_hit(damage: int = 20):
    hp -= max(1, int(ceil(float(damage) / 20.0)))
    if hp <= 0:
        destroyed.emit(self)
        queue_free()
