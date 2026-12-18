extends Node3D

@export var rotation_duration: float = 0.4

var is_rotating := false

func _input(event):
	if is_rotating:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT:
			rotate_cube(-90)
		elif event.keycode == KEY_LEFT:
			rotate_cube(90)

func rotate_cube(degrees: float):
	is_rotating = true

	var tween = create_tween()

	tween.tween_property(
		self,
		"rotation_degrees:y",
		rotation_degrees.y + degrees,
		rotation_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.finished.connect(func():
		is_rotating = false
	)
