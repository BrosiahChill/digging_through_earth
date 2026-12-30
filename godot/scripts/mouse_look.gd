class_name MouseLook
extends Node
## Holds the mouse during play and turns its movement into looking around.
##
## A mouse plugged into this PC reports how far it moved, so it is simply captured.
## Remote desktop programs report where the pointer is instead. That pointer can't
## be re-centred and stops at the screen's edge, so there the game follows the
## pointer and keeps turning while it rests against an edge.

signal moved(pixels: Vector2)

enum Kind { UNKNOWN, NORMAL, REMOTE }

const EDGE := 0.04  # share of the window, on each side, that keeps turning
const EDGE_SPEED := Vector2(1100, 500)  # pixels a second at the very edge
const VOTES := 3

var kind := Kind.UNKNOWN
var active := false

# Where the pointer and window are, replaceable so tests can pretend to be a mouse.
var read_pointer := func() -> Vector2: return Vector2(DisplayServer.mouse_get_position())
var move_pointer := func(to: Vector2) -> void:
	DisplayServer.warp_mouse(Vector2i(to) - DisplayServer.window_get_position())
var read_window := func() -> Rect2:
	return Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())

var _setting := "Automatic"
var _last := Vector2.ZERO  # where the pointer was
var _before_warp := Vector2.INF  # where a remote pointer would still be after re-centring
var _votes := 0  # up for each sign of a remote pointer, down for a normal mouse


func apply(settings: GameSettings) -> void:
	_setting = settings.value("mouse_type")


## Takes the mouse. Checks what kind it is each time, since you may have moved
## from the PC to a remote connection in the meantime.
func start() -> void:
	active = true
	kind = Kind.UNKNOWN
	if _setting == "Normal":
		kind = Kind.NORMAL
	elif _setting == "Remote desktop":
		kind = Kind.REMOTE
	_before_warp = Vector2.INF
	_votes = 0
	_hold()
	_last = read_pointer.call()


func stop() -> void:
	active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if active and get_window().has_focus():
		step(delta)


func step(delta: float) -> void:
	var window: Rect2 = read_window.call()
	# Other programs can clear the lock without telling the game: take it back.
	if not window.has_point(read_pointer.call()):
		_hold()
	if kind == Kind.NORMAL:
		return  # the player reads its movement events directly

	var at: Vector2 = read_pointer.call().clamp(window.position, window.end - Vector2.ONE)
	if at != _last:
		var from := _last
		if _before_warp != Vector2.INF:
			# A remote pointer jumps back to where it was, as if never re-centred.
			var jumped_back := at.distance_to(_before_warp) < at.distance_to(_last)
			if jumped_back:
				from = _before_warp
			_votes += 1 if jumped_back else -1
			_before_warp = Vector2.INF
		_last = at
		moved.emit(at - from)
		if kind == Kind.UNKNOWN and absi(_votes) >= VOTES:
			kind = Kind.REMOTE if _votes > 0 else Kind.NORMAL
			if kind == Kind.NORMAL:
				_hold()
				return

	if kind == Kind.REMOTE:
		var push := _edge_push(at, window)
		if push != Vector2.ZERO:
			moved.emit(push * EDGE_SPEED * delta)
	elif _before_warp == Vector2.INF and _last.distance_to(window.get_center()) > window.size.y * 0.15:
		_before_warp = _last
		move_pointer.call(window.get_center().floor())
		_last = read_pointer.call()


## How hard the pointer is against each edge, from -1 to 1.
func _edge_push(at: Vector2, window: Rect2) -> Vector2:
	var margin := window.size.x * EDGE
	var push := Vector2.ZERO
	for axis in 2:
		var low := at[axis] - window.position[axis]
		var high := window.end[axis] - 1.0 - at[axis]
		push[axis] = clampf(1.0 - high / margin, 0.0, 1.0) - clampf(1.0 - low / margin, 0.0, 1.0)
	return push


func _hold() -> void:
	# Setting the mode it already has does nothing, so step through another one.
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if kind == Kind.NORMAL else Input.MOUSE_MODE_CONFINED_HIDDEN
