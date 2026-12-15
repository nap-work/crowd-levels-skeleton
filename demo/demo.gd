extends Node2D
## Walk about in a crowd and watch the levels change.
##
##   Arrows, WASD  walk
##   Z             zoom out to the whole map
##   O             overlay on or off
##   N             make a noise (wakes sleepers nearby)
##   1 2 3 4       500, 2,000, 10,000, 50,000 actors
##   L             levels on or off (off: every awake actor takes the full step)
##
## `godot --path . -- --zoom` starts zoomed out.

const MAP_CELLS := Vector2i(320, 180)
const COUNTS: Array[int] = [500, 2000, 10000, 50000]
const VIEW := Vector2(480, 270)
const PLAYER_SPEED := 110.0

var map: CrowdMap
var sim: CrowdSim
var view: CrowdView
var camera: Camera2D
var label: Label
var player := Vector2.ZERO
var zoomed_out := false
var count_at := 1
var _step_ms: Array[float] = []
var _dot: Node2D


func _ready() -> void:
	map = CrowdMap.with_groves(MAP_CELLS.x, MAP_CELLS.y, 7, 260)
	add_child(_ground())
	view = CrowdView.new()
	add_child(view)
	_dot = Node2D.new()
	_dot.draw.connect(func() -> void: _dot.draw_circle(Vector2.ZERO, 6.0, Color(0.55, 0.77, 0.91)))
	add_child(_dot)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color(0.07, 0.063, 0.11, 0.8)
	panel.size = Vector2(560, 148)
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	label = Label.new()
	label.position = Vector2(24, 18)
	layer.add_child(label)
	zoomed_out = OS.get_cmdline_user_args().has("--zoom")
	_populate()


## The map as one small image, a pixel per cell, scaled up.
func _ground() -> Sprite2D:
	var image := Image.create(map.width, map.height, false, Image.FORMAT_RGB8)
	for y in map.height:
		for x in map.width:
			var free := map.is_free(Vector2i(x, y))
			image.set_pixel(x, y, Color(0.2, 0.36, 0.22) if free else Color(0.1, 0.2, 0.14))
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.centered = false
	sprite.scale = Vector2(CrowdMap.CELL, CrowdMap.CELL)
	return sprite


## Half the crowd asleep, half awake and walking at the player.
func _populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var levels_on := sim == null or sim.levels_on
	sim = CrowdSim.create(map)
	sim.levels_on = levels_on
	player = map.size_px() * 0.5
	while not map.is_free_at(player):
		player.x += CrowdMap.CELL
	for i in COUNTS[count_at]:
		sim.add(map.random_free(rng), rng.randf_range(18.0, 34.0), i % 2 == 0)
	view.sim = sim
	_step_ms.clear()


func _physics_process(delta: float) -> void:
	var move := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if move == Vector2.ZERO:
		move = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	var next := player + move * PLAYER_SPEED * delta
	if map.is_free_at(next):
		player = next
	var seen := Rect2(player - VIEW * 0.5, VIEW)
	var began := Time.get_ticks_usec()
	sim.step(delta, player, seen)
	_step_ms.append((Time.get_ticks_usec() - began) / 1000.0)
	if _step_ms.size() > 60:
		_step_ms.pop_front()
	view.view_rect = seen
	_dot.position = player


func _process(_delta: float) -> void:
	var size := get_viewport_rect().size
	if zoomed_out:
		var fit := minf(size.x / map.size_px().x, size.y / map.size_px().y)
		camera.zoom = Vector2(fit, fit)
		camera.position = map.size_px() * 0.5
	else:
		var fit := size.x / VIEW.x
		camera.zoom = Vector2(fit, fit)
		camera.position = player
	view.pixel = maxf(1.0, 2.0 / camera.zoom.x)
	var worst := 0.0
	var sum := 0.0
	for ms in _step_ms:
		worst = maxf(worst, ms)
		sum += ms
	var pool := sim.pool
	label.text = "\n".join([
		"%d actors    levels %s" % [pool.size(), "ON" if sim.levels_on else "OFF (every awake actor in full)"],
		"dormant %d    far %d    full %d    bodies drawn %d" % [pool.count(ActorPool.Level.DORMANT),
				pool.count(ActorPool.Level.FAR), pool.count(ActorPool.Level.FULL), view.body_count()],
		"simulation step: %.2f ms average, %.2f ms worst (last second)" % [sum / maxf(1.0, _step_ms.size()), worst],
		"Z zoom   O overlay   N noise   1-4 crowd size   L levels",
	])


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_Z:
			zoomed_out = not zoomed_out
		KEY_O:
			view.overlay = not view.overlay
		KEY_N:
			sim.noise(player, 240.0)
		KEY_L:
			sim.levels_on = not sim.levels_on
			_populate()
		KEY_1, KEY_2, KEY_3, KEY_4:
			count_at = key.physical_keycode - KEY_1
			_populate()
