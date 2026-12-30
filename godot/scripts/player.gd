class_name Player
extends CharacterBody3D
## First-person walking, looking and digging.

signal dug(removed: Dictionary)
signal blocked  # tried to dig something that can't be dug
signal struck(obstacle: int)  # hit hard or unbreakable rock, see Obstacles

const WALK_SPEED := 3.6
const SPRINT_SPEED := 6.0
const JUMP_SPEED := 4.6
const GRAVITY := 12.0
const MOUSE_SENSITIVITY := 0.0022
const REACH := 3.0
const MAX_FALL := 30.0  # metres a second, slow enough for the ground to load

var terrain: Terrain
var grass: Grass
var progress: Progress
var controls_enabled := true
var walk_amount := 0.0
var in_reach := false  # looking at ground close enough to dig
var bite := Vector3.ZERO  # centre of the next scoop, while in reach
var working := false  # a power tool is cutting right now
var cool_spot := {}  # the last place you stood that wasn't too hot
var dig_spot := {}  # where you were digging when you last went up: depth, x, z

var _look_speed := Vector2.ONE * MOUSE_SENSITIVITY  # sideways, up and down
var _toggle_dig := false
var _toggle_sprint := false
var _head_bob := true
var _digging := false
var _sprinting := false

var _cooldown := 0.0
var _since_bite := 1.0

@onready var camera: Camera3D = $Camera
@onready var headlamp: SpotLight3D = $Camera/Headlamp
@onready var shovel: ViewModel = $Camera/Shovel
@onready var clods: CPUParticles3D = $Clods
@onready var _spawn := global_position
@onready var _eye_height := camera.position.y


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_by(event.screen_relative)
	elif event.is_action_pressed("headlamp"):
		headlamp.visible = not headlamp.visible
	elif event.is_action_pressed("return_surface"):
		travel()


func apply(settings: GameSettings) -> void:
	var speed := MOUSE_SENSITIVITY * settings.factor("sensitivity")
	_look_speed = Vector2(speed, speed * settings.factor("sensitivity_vertical"))
	if settings.value("invert_y"):
		_look_speed.y = -_look_speed.y
	_toggle_dig = settings.value("toggle_dig")
	_toggle_sprint = settings.value("toggle_sprint")
	_head_bob = settings.value("head_bob")


## Turns by a mouse movement in pixels, using the mouse settings.
func look_by(pixels: Vector2) -> void:
	look(-pixels.x * _look_speed.x, -pixels.y * _look_speed.y)


func look(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	camera.rotation.x = clampf(camera.rotation.x + pitch, -1.5, 1.5)


## Up to the yard, or back down to where you were digging.
func travel() -> void:
	if depth() > 3.0:
		# Go back to where it was still bearable, not straight into the heat.
		dig_spot = cool_spot if too_hot() and cool_spot else _here()
		return_to_surface()
	elif dig_spot:
		go_to(dig_spot.depth, dig_spot.x, dig_spot.z)
	else:
		return_to_surface()


func too_hot() -> bool:
	return Geology.temperature(depth()) > progress.suit().limit


func _here() -> Dictionary:
	return {"depth": depth(), "x": global_position.x, "z": global_position.z}


func return_to_surface() -> void:
	go_to(-_spawn.y, _spawn.x, _spawn.z)


func go_to(to_depth: float, x: float, z: float) -> void:
	global_position = Vector3(x, terrain.go_to_depth(to_depth), z)
	velocity = Vector3.ZERO
	in_reach = false
	terrain.follow(global_position.y)


func depth() -> float:
	return maxf(0.0, terrain.depth_of(global_position.y))


func _physics_process(delta: float) -> void:
	# Wait for the ground to load rather than fall through it.
	if terrain == null or not terrain.follow(global_position.y):
		return
	var moved := terrain.recentre(global_position.y)
	if moved != 0.0:
		global_position.y += moved
		return
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := basis * Vector3(input.x, 0, input.y)
	_update_held_actions(input)
	var speed := SPRINT_SPEED if _sprinting else WALK_SPEED
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, 30.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		if controls_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED
	else:
		velocity.y = maxf(velocity.y - GRAVITY * delta, -MAX_FALL)
	move_and_slide()
	if is_on_floor() and depth() > 3.0 and not too_hot():
		cool_spot = _here()

	var target := _aim()
	in_reach = not target.is_empty() and terrain.is_ancestor_of(target.collider)
	if in_reach:
		bite = _bite(target)

	var power := progress.shovel().has("power")
	# Fast tools drop you out of reach for a moment between bites, so allow a gap.
	_since_bite = 0.0 if in_reach else _since_bite + delta
	working = power and _digging and _since_bite < 0.5 and not progress.backpack.is_full()
	_cooldown -= delta
	if _digging and _cooldown <= 0.0:
		_cooldown = progress.shovel().seconds
		dig()


## Works out whether the player is sprinting and digging, for both the hold
## and the press-once settings.
func _update_held_actions(input: Vector2) -> void:
	if not controls_enabled:
		_sprinting = false
		_digging = false
		return
	if not _toggle_sprint:
		_sprinting = Input.is_action_pressed("sprint")
	elif input == Vector2.ZERO:
		_sprinting = false
	elif Input.is_action_just_pressed("sprint"):
		_sprinting = not _sprinting
	if not _toggle_dig:
		_digging = Input.is_action_pressed("dig")
	elif progress.backpack.is_full():
		_digging = false
	elif Input.is_action_just_pressed("dig"):
		_digging = not _digging


func _process(delta: float) -> void:
	var moving := is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.5
	walk_amount = move_toward(walk_amount, 1.0 if moving else 0.0, delta * 5.0)
	camera.position.y = _eye_height + sin(Time.get_ticks_msec() * 0.013) * 0.021 * (walk_amount if _head_bob else 0.0)
	shovel.advance(delta, walk_amount)


func show_shovel() -> void:
	shovel.show_level(progress.shovel_level)


## Digs where the camera points. Returns false if nothing was dug.
func dig() -> bool:
	if progress.backpack.is_full():
		return false
	var hit := _aim()
	if hit.is_empty():
		return false
	if not terrain.is_ancestor_of(hit.collider):
		blocked.emit()
		return false
	shovel.start(progress.shovel().seconds)
	var radius: float = progress.shovel().radius
	var center := _bite(hit)
	var obstacle := terrain.obstacle_at(hit.position - hit.normal * 0.2)
	var removed := terrain.dig(center, radius, progress.shovel().strength)
	if obstacle:
		struck.emit(obstacle)
	if removed.is_empty():
		if not obstacle:
			blocked.emit()
		return terrain.worn
	progress.backpack.add(removed, not progress.hoist().get("belt", false))
	if terrain.base == 0:
		grass.trim(center, radius, terrain)
	# The boring machine outruns its own debris, which would fly past your face.
	var power: String = progress.shovel().get("power", "")
	if power != "borer" and not (power and clods.emitting):
		clods.global_position = hit.position
		clods.restart()
	dug.emit(removed)
	return true


## Centre of the scoop. Pulled back so each one is a wide, shallow bite.
func _bite(hit: Dictionary) -> Vector3:
	return hit.position + camera.global_basis.z * progress.shovel().radius * 0.39


## What the camera is pointing at within reach, or an empty Dictionary.
func _aim() -> Dictionary:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)
