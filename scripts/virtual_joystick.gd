extends Control
signal value_changed(value: Vector2)

var radius := 66.0
var knob_radius := 27.0
var value := Vector2.ZERO
var active_touch := -1
var mouse_active := false

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        # Eventos de toque chegam em coordenadas da tela; converte para o espaço local do joystick.
        var local_point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
        if event.pressed:
            if active_touch == -1:
                active_touch = event.index
                _set_from_position(local_point)
        elif event.index == active_touch:
            active_touch = -1
            _reset()
        accept_event()
    elif event is InputEventScreenDrag and event.index == active_touch:
        var local_point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
        _set_from_position(local_point)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        mouse_active = event.pressed
        if mouse_active:
            _set_from_position(event.position)
        else:
            _reset()
        accept_event()
    elif event is InputEventMouseMotion and mouse_active:
        _set_from_position(event.position)
        accept_event()

func _set_from_position(point: Vector2) -> void:
    var delta := point - size * 0.5
    value = (delta / radius).limit_length()
    value_changed.emit(value)
    queue_redraw()

func _reset() -> void:
    value = Vector2.ZERO
    value_changed.emit(value)
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    draw_circle(center, radius, Color(0.025, 0.07, 0.12, 0.58))
    draw_arc(center, radius, 0.0, TAU, 64, Color(0.35, 0.78, 1.0, 0.9), 3.0)
    draw_circle(center + value * radius, knob_radius, Color(0.16, 0.55, 0.82, 0.92))
    draw_arc(center + value * radius, knob_radius, 0.0, TAU, 48, Color(0.75, 0.94, 1.0, 0.95), 2.0)
