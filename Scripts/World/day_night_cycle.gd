class_name DayNightCycle
extends Node

signal day_started
signal night_started

@export var day_length := 300.0
@export var night_length := 300.0
@export var start_time := 60.0 ## seconds into the first day, so the game doesn't start in the dark sunrise

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment
@export var wave_spawner: WaveSpawner

@export var night_sky_color := Color(0.08, 0.11, 0.24)
@export var night_horizon_color := Color(0.2, 0.25, 0.4)

var is_night := false
var day := 1
var night := 0
var time := 0.0 # seconds since this day or night started
var paused: bool = false

var sky: ProceduralSkyMaterial
var day_sky_color: Color
var day_horizon_color: Color


func _ready() -> void:
	sky = world_environment.environment.sky.sky_material
	day_sky_color = sky.sky_top_color
	day_horizon_color = sky.sky_horizon_color
	time = start_time


func _process(delta: float) -> void:
	if paused:
		return

	time += delta

	if time >= get_length():
		time = 0.0
		is_night = not is_night
		if is_night:
			night += 1
			night_started.emit()
			start_wave()
		else:
			day += 1
			day_started.emit()

	update_lights()


func get_length() -> float:
	if is_night:
		return night_length
	return day_length


func get_time_left() -> float:
	return get_length() - time


func start_wave() -> void:
	# night 1 is wave 0; after the last wave, keep repeating the last one
	var wave := mini(night - 1, wave_spawner.waves.size() - 1)
	wave_spawner.start_wave(wave)


func update_lights() -> void:
	var progress := time / get_length() # 0 at the start of the day or night, 1 at the end
	var angle := progress * PI # the sun (or moon) goes from one side of the sky to the other

	sun.visible = not is_night
	moon.visible = is_night
	sun.rotation = Vector3(-angle, deg_to_rad(30), 0)
	moon.rotation = Vector3(-angle, deg_to_rad(30), 0)

	# 0 at night, 1 during the day, fading in over the first 15% of the day and out over the last 15%
	var daylight := 0.0
	if not is_night:
		daylight = smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.85, 1.0, progress))

	sun.light_energy = daylight
	sun.light_color = Color(1.0, 0.6, 0.35).lerp(Color.WHITE, daylight) # orange at sunrise and sunset
	sky.sky_top_color = night_sky_color.lerp(day_sky_color, daylight)
	sky.sky_horizon_color = night_horizon_color.lerp(day_horizon_color, daylight)
	sky.ground_horizon_color = sky.sky_horizon_color
