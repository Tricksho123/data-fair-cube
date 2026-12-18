extends Node3D

@export var rotation_duration: float = 0.2
@export var rotation_cooldown: float = 0.2

var is_rotating := false

func _input(event):
	if is_rotating:
		return

	if event.is_action_pressed("ui_right"):
		rotate_cube(-90)

	elif event.is_action_pressed("ui_left"):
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
		await get_tree().create_timer(rotation_cooldown).timeout
		is_rotating = false
	)
