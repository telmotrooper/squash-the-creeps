class_name FadeTransition
extends ColorRect

signal faded_in
signal faded_out

@export var duration = 1 # seconds

func _ready() -> void:
	modulate.a = 0.0
	hide()
	SceneLoader.register_fade(self)

# Black out the screen instantly, for the game's first load.
func cover() -> void:
	modulate.a = 1.0
	show()

func show_loading_indicator() -> void:
	$LoadingIndicator.show()

func fade_in() -> void:
	$LoadingIndicator.hide()
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, duration)
	tween.tween_callback(func():
		hide()
		faded_in.emit()
	)

func fade_out() -> void:
	show()
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, duration)
	tween.tween_callback(func(): faded_out.emit())
