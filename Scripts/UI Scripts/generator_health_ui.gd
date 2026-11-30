extends CanvasLayer

@export var generator: PowerGenerator

@onready var health_label: Label = %HealthLabel
@onready var health_bar: ProgressBar = %HealthBar


func _process(_delta: float) -> void:

	var health := maxi(generator.health, 0) # don't show negative health
	health_label.text = "GENERATOR  %d / %d" % [health, generator.max_health]
	health_bar.max_value = generator.max_health
	health_bar.value = health
