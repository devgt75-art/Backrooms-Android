extends Control
class_name VirtualJoystick

signal vector_changed(value: Vector2)

@export var radius := 64.0
@export var deadzone := 12.0
var finger_id := -1
var value := Vector2.ZERO
var knob := Vector2.ZERO
var active := false

func _ready() -> void:
    custom_minimum_size = Vector2(176, 176)
    mouse_filter = Control.MOUSE_FILTER_STOP
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and finger_id == -1:
            finger_id = event.index
            active = true
            _update_value(event.position)
            accept_event()
        elif not event.pressed and event.index == finger_id:
            _release()
            accept_event()
    elif event is InputEventScreenDrag and event.index == finger_id:
        _update_value(event.position)
        accept_event()

func _update_value(point: Vector2) -> void:
    var center := size * 0.5
    var delta := point - center
    if delta.length() > radius:
        delta = delta.normalized() * radius
    knob = delta
    value = Vector2(delta.x / radius, -delta.y / radius)
    if value.length() < deadzone / radius:
        value = Vector2.ZERO
    vector_changed.emit(value)
    queue_redraw()

func _release() -> void:
    finger_id = -1
    active = false
    value = Vector2.ZERO
    knob = Vector2.ZERO
    vector_changed.emit(value)
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    draw_circle(center, radius + 8.0, Color(0.015, 0.018, 0.015, 0.38))
    draw_arc(center, radius, 0.0, TAU, 64, Color(0.80, 0.73, 0.52, 0.62), 2.0, true)
    draw_circle(center, radius - 4.0, Color(0.08, 0.075, 0.055, 0.22))
    draw_circle(center + knob, 29.0, Color(0.78, 0.72, 0.54, 0.82 if active else 0.58))
    draw_arc(center + knob, 29.0, 0.0, TAU, 48, Color(0.96, 0.88, 0.65, 0.95), 2.0, true)
