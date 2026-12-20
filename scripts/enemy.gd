extends CharacterBody3D

signal destroyed(enemy)
signal reached_player

var target: Node3D
var speed := 2.0
var hp := 2
var body_mesh: MeshInstance3D
var shoot_timer := 0.8
var shoot_range := 18.0
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var walk_phase := 0.0

func _ready():
    # Corpo humano simples em estilo low-poly.
    var torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.34
    torso_mesh.height = 1.15
    torso.mesh = torso_mesh
    var shirt := StandardMaterial3D.new()
    shirt.albedo_color = [Color("#e46b52"), Color("#477fc5"), Color("#d6a343"), Color("#8c6ac8")][randi_range(0, 3)]
    torso.material_override = shirt
    torso.position.y = 1.05
    add_child(torso)
    body_mesh = torso

    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.27
    head_mesh.height = 0.54
    head.mesh = head_mesh
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color("#d9a47e")
    head.material_override = skin
    head.position.y = 1.82
    add_child(head)

    var hair := MeshInstance3D.new()
    var hair_mesh := SphereMesh.new()
    hair_mesh.radius = 0.275
    hair_mesh.height = 0.25
    hair.mesh = hair_mesh
    var hair_mat := StandardMaterial3D.new()
    hair_mat.albedo_color = Color("#49352b")
    hair.material_override = hair_mat
    hair.position = Vector3(0, 2.02, 0.015)
    add_child(hair)

    for side in [-1.0, 1.0]:
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.12
        arm_mesh.height = 0.72
        arm.mesh = arm_mesh
        arm.material_override = shirt
        if side < 0.0:
            left_arm = arm
        else:
            right_arm = arm
        arm.position = Vector3(side * 0.43, 1.05, -0.08)
        arm.rotation.z = side * -0.22
        add_child(arm)

        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.14
        leg_mesh.height = 0.82
        leg.mesh = leg_mesh
        var pants := StandardMaterial3D.new()
        pants.albedo_color = Color("#344253")
        leg.material_override = pants
        if side < 0.0:
            left_leg = leg
        else:
            right_leg = leg
        leg.position = Vector3(side * 0.19, 0.38, 0)
        add_child(leg)

    # Glock estilizada e pequena, apenas como elemento visual do jogo.
    var pistol := MeshInstance3D.new()
    var pistol_mesh := BoxMesh.new()
    pistol_mesh.size = Vector3(0.12, 0.14, 0.38)
    pistol.mesh = pistol_mesh
    var pistol_mat := StandardMaterial3D.new()
    pistol_mat.albedo_color = Color("#252a32")
    pistol.material_override = pistol_mat
    pistol.position = Vector3(0.38, 1.12, -0.42)
    add_child(pistol)

    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.38
    capsule.height = 1.9
    collision.shape = capsule
    collision.position.y = 0.95
    add_child(collision)

func _physics_process(delta):
    if not is_instance_valid(target):
        return

    var direction := target.global_position - global_position
    direction.y = 0
    var distance := direction.length()

    if distance > 1.8:
        var move_direction := direction.normalized()
        velocity.x = move_direction.x * speed
        velocity.z = move_direction.z * speed
        look_at(global_position + move_direction, Vector3.UP)
        move_and_slide()
        walk_phase += delta * 7.5
        left_leg.rotation.x = sin(walk_phase) * 0.48
        right_leg.rotation.x = -sin(walk_phase) * 0.48
        left_arm.rotation.x = -sin(walk_phase) * 0.30
        right_arm.rotation.x = sin(walk_phase) * 0.30
    else:
        velocity.x = move_toward(velocity.x, 0.0, speed)
        velocity.z = move_toward(velocity.z, 0.0, speed)
        reached_player.emit()
        queue_free()
        return

    # Disparo arcade simplificado: sem simulação realista.
    shoot_timer -= delta
    if distance <= shoot_range and shoot_timer <= 0.0:
        shoot_timer = 1.7
        _shoot_at_player()

func _shoot_at_player():
    if not is_instance_valid(target):
        return
    var origin := global_position + Vector3(0, 1.15, 0)
    var aim_point := target.global_position + Vector3(0, 1.0, 0)
    var direction := (aim_point - origin).normalized()

    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(origin, aim_point)
    query.exclude = [get_rid()]
    var result := space.intersect_ray(query)
    var end_point: Vector3 = result.position if result else aim_point

    var flash := MeshInstance3D.new()
    var flash_mesh := SphereMesh.new()
    flash_mesh.radius = 0.07
    flash_mesh.height = 0.14
    flash.mesh = flash_mesh
    var flash_mat := StandardMaterial3D.new()
    flash_mat.albedo_color = Color("#6fcaff")
    flash_mat.emission_enabled = true
    flash_mat.emission = Color("#258bd8")
    flash.material_override = flash_mat
    get_tree().current_scene.add_child(flash)
    flash.global_position = origin
    var tween := create_tween()
    tween.tween_property(flash, "global_position", end_point, 0.22)
    tween.finished.connect(flash.queue_free)

    # A parede bloqueia o disparo; o jogador só recebe dano se estiver visível.
    if result and result.collider == target:
        target.take_hit()

func take_hit(damage: int = 20):
    hp -= max(1, int(ceil(float(damage) / 20.0)))
    if hp <= 0:
        destroyed.emit(self)
        queue_free()
