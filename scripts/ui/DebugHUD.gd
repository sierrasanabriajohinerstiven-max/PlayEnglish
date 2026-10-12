class_name DebugHUD
extends CanvasLayer
## Panel de depuración (F3 o ajuste "show_debug"): FPS, velocidad, suspensión, terreno.

var moto: Motorcycle
var _label: Label


func set_visible_panel(v: bool) -> void:
	if _label != null:
		_label.visible = v


func _ready() -> void:
	layer = 50
	_label = Label.new()
	_label.position = Vector2(24.0, 190.0)
	_label.visible = false
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_label.visible = not _label.visible


func _process(_delta: float) -> void:
	if moto == null or not _label.visible:
		return
	var p := moto.physics
	_label.text = "%d FPS | speed %4.0f px/s | wheel %5.1f rad/s | angle %4.0f° | %s%s\nsusp F %.2f R %.2f | terrain %s | air=%s" % [
		Engine.get_frames_per_second(), moto.speed(), moto.rear_wheel.angular_velocity,
		rad_to_deg(moto.chassis.rotation), "CRASH" if moto.state == Motorcycle.State.CRASHED else "OK",
		"" if p.drive_enabled else " (motor off)",
		moto.rear_susp.compression, moto.front_susp.compression,
		moto.rear_wheel.terrain_id, p.airborne]
