extends CanvasLayer

@export var day_night: DayNightCycle
@export var day_color := Color(0.95, 0.75, 0.3)
@export var night_color := Color(0.45, 0.55, 1.0)

@onready var title_label: Label = %TitleLabel
@onready var time_label: Label = %TimeLabel
@onready var time_bar: ProgressBar = %TimeBar


func _process(_delta: float) -> void:
	var seconds_left := ceili(day_night.get_time_left())
	var minutes := int(seconds_left / 60.0)
	var seconds := seconds_left % 60
	var clock := "%d:%02d" % [minutes, seconds] # for example 4:05

	var bar_fill: StyleBoxFlat = time_bar.get_theme_stylebox("fill")
	if day_night.is_night:
		title_label.text = "NIGHT %d" % day_night.night
		time_label.text = "Sunrise in " + clock
		bar_fill.bg_color = night_color
	else:
		title_label.text = "DAY %d" % day_night.day
		time_label.text = "Night falls in " + clock
		bar_fill.bg_color = day_color

	time_bar.value = day_night.get_time_left() / day_night.get_length()
