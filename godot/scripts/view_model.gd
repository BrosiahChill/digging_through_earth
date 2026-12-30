class_name ViewModel
extends Node3D
## Holds the tool in view. Shovels use the original game's digging motion;
## power tools shake or spin while they work.

var swing := 1.0  # 0 to 1 through the current scoop, 1 at rest

var _time := 0.0
var _power := ""       # which power tool is held, if any
var _running := 0.0    # 0 at rest, 1 at full speed
var _run_left := 0.0


func _ready() -> void:
	for level in range(4, Gear.SHOVELS.size()):
		var tool := PowerTools.build(Gear.SHOVELS[level].power)
		tool.name = "Tool%d" % level
		add_child(tool)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pose(0.0)


func show_level(level: int) -> void:
	for i in Gear.SHOVELS.size():
		get_node("Tool%d" % i).visible = i == level
	var power: String = Gear.SHOVELS[level].get("power", "")
	if power != _power:
		_power = power
		_run_left = 0.0
		swing = 1.0


func start(duration: float) -> void:
	if _power:
		_run_left = duration + 0.12
		return
	swing = 0.0
	create_tween().tween_property(self, "swing", 1.0, duration)


func advance(delta: float, walk: float) -> void:
	_time += delta
	if _power.is_empty():
		pose(walk)
		return
	_run_left -= delta
	_running = move_toward(_running, 1.0 if _run_left > 0.0 else 0.0, delta * 6.0)
	_pose_power(delta, walk)


func _pose_power(delta: float, walk: float) -> void:
	var y := Vector3(0.36, -0.3, 1.0).normalized()
	var x := y.cross(Vector3(0.05, 1.0, 0.0)).normalized()
	basis = Basis(x, y, x.cross(y)).scaled(Vector3.ONE * 0.36)
	var at := Vector3(0.05, -0.1, -0.36)
	if _power == "borer":
		at = Vector3(0.09, -0.2, -0.4)
	at.x += 0.005 * walk * sin(_time * 7.0)
	at.y += 0.004 * walk * sin(_time * 14.0) + 0.0014 * sin(_time * 2.1)
	var shake := 0.0011 * _running
	at += Vector3(sin(_time * 91.0), sin(_time * 113.0), 0.0) * shake
	var spin: Node3D = get_node("Tool%d/Spin" % _level())
	if _power == "jackhammer":
		var stroke := absf(sin(_time * 14.0 * PI)) * _running
		spin.position.y = -0.09 * stroke
		at += y * 0.007 * stroke
	else:
		spin.rotate_y(delta * _running * (24.0 if _power == "drill" else 9.0))
		at -= y * 0.02 * _running
	position = at


func _level() -> int:
	for level in range(4, Gear.SHOVELS.size()):
		if Gear.SHOVELS[level].power == _power:
			return level
	return 4


func pose(walk: float) -> void:
	var s := swing
	var windup := sin(PI * minf(1.0, s / 0.21)) ** 2
	var bite := smoothstep(0.105, 0.42, s) * (1.0 - smoothstep(0.42, 0.72, s))
	var lift := smoothstep(0.42, 0.69, s) * (1.0 - smoothstep(0.69, 1.0, s))
	var roll := smoothstep(0.67, 0.83, s) * (1.0 - smoothstep(0.83, 1.0, s))
	var y := Vector3(0.449 - 0.14 * bite - 0.05 * lift, -0.188 + 0.17 * bite - 0.06 * lift - 0.1 * roll, 1.0).normalized()
	var x := y.cross(Vector3(0.19 - 0.31 * lift + 0.93 * roll, 1.0, 0.0)).normalized()
	basis = Basis(x, y, x.cross(y)).scaled(Vector3.ONE * 0.34)
	position = 0.34 * Vector3(
		0.074 + 0.034 * windup - 0.096 * bite - 0.059 * lift + 0.097 * roll + 0.014 * walk * sin(_time * 7.0),
		-0.16 + 0.034 * windup - 0.149 * bite + 0.082 * lift + 0.004 * sin(_time * 2.1) + 0.012 * walk * sin(_time * 14.0),
		-0.943 + 0.058 * windup - 0.196 * bite + 0.087 * lift)
