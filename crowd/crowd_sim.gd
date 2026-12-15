class_name CrowdSim
extends RefCounted
## One step of the whole crowd. Call `step` once per physics tick.
##
## What each level costs per tick:
##   DORMANT  nothing. Sleepers are only touched by the two bucket look-ups
##            below (who wakes, who enters the inner ring).
##   FAR      one in every `far_every` ticks, one FarWalk step.
##   FULL     every tick: a move that slides along blocked cells, and a push
##            apart from neighbours.
##
## Nothing here is a node, so a test can build a pool, call `step` and read
## the arrays, with no scene and no window (tests/run_tests.gd).
##
## `brain` decides where an awake actor wants to go. It is called with
## (sim, id) when the actor is stepped and sets `pool.goal[id]`. The default
## walks at the player. Put your own behaviour there.

var pool := ActorPool.new()
var map: CrowdMap
var rings := LevelRings.new()
var brain: Callable = _walk_at_player

## A FAR actor is stepped once every this many ticks (12 at 60 ticks a second
## is five times a second).
var far_every := 12
## A sleeper wakes when the player comes this close, and wakes its sleeping
## neighbours within `wake_chain`.
var wake_radius := 56.0
var wake_chain := 72.0
## FULL actors closer than this are pushed apart.
var personal_space := 10.0
## Turn the levels off to see what they save: every awake actor then takes
## the FULL step every tick.
var levels_on := true

var player := Vector2.ZERO
var tick := 0
var full := PackedInt32Array()
var _far := PackedInt32Array()
var _far_dirty := true


static func create(on_map: CrowdMap) -> CrowdSim:
	var sim := CrowdSim.new()
	sim.map = on_map
	return sim


func add(at: Vector2, walk_speed: float, starts_asleep: bool) -> int:
	_far_dirty = true
	return pool.add(at, walk_speed, starts_asleep)


func step(delta: float, player_at: Vector2, view: Rect2) -> void:
	player = player_at
	_wake_round_player()
	_sleepers_into_view(view)
	if levels_on:
		_step_far(delta, view)
		_step_full(delta)
		if rings.update(pool, full, view, delta) > 0:
			_far_dirty = true
	else:
		_step_everyone_full(delta)
	tick += 1


## A noise: wakes sleepers within `radius`, and their neighbours by chain.
func noise(at: Vector2, radius: float) -> int:
	var woken := pool.wake_near(at, radius, wake_chain)
	for id in full:
		if pool.asleep[id] == 1 and pool.position[id].distance_to(at) <= radius:
			pool.wake(id)
	_far_dirty = _far_dirty or not woken.is_empty()
	return woken.size()


func _walk_at_player(sim: CrowdSim, id: int) -> void:
	sim.pool.goal[id] = sim.player


func _wake_round_player() -> void:
	if not pool.wake_near(player, wake_radius, wake_chain).is_empty():
		_far_dirty = true
	for id in full:
		if pool.asleep[id] == 1 and pool.position[id].distance_to(player) <= wake_radius:
			pool.wake(id)


## A sleeper the camera is about to show gets a body, still asleep.
func _sleepers_into_view(view: Rect2) -> void:
	if not levels_on:
		return
	var inside := rings.inner(view)
	var reach := inside.size.length() * 0.5
	for id in pool.sleepers_near(inside.get_center(), reach):
		rings.try_promote(pool, full, id, view)


func _far_list() -> PackedInt32Array:
	if _far_dirty:
		_far.clear()
		for id in pool.size():
			if pool.level[id] == ActorPool.Level.FAR:
				_far.append(id)
		_far_dirty = false
	return _far


## FAR actors take turns: each tick steps one slice of them, and the step is
## as long as the time since that actor's last turn.
func _step_far(delta: float, view: Rect2) -> void:
	var far := _far_list()
	var slice := tick % far_every
	var i := slice
	while i < far.size():
		var id := far[i]
		i += far_every
		if pool.level[id] != ActorPool.Level.FAR:
			continue
		brain.call(self, id)
		FarWalk.step(pool, id, map, pool.speed[id] * delta * far_every)
		if rings.try_promote(pool, full, id, view):
			_far_dirty = true


func _step_full(delta: float) -> void:
	for id in full:
		if pool.asleep[id] == 1:
			continue
		brain.call(self, id)
		_slide(id, pool.speed[id] * delta)
	_push_apart(full)


func _step_everyone_full(delta: float) -> void:
	var awake := PackedInt32Array()
	for id in pool.size():
		if pool.asleep[id] == 0:
			awake.append(id)
			brain.call(self, id)
			_slide(id, pool.speed[id] * delta)
	_push_apart(awake)


## Walks toward the goal; where a blocked cell is in the way, keeps whichever
## of the sideways or the up-and-down part of the move is still free.
func _slide(id: int, distance: float) -> void:
	var from := pool.position[id]
	var to_goal := pool.goal[id] - from
	var left := to_goal.length()
	if left < 1.0:
		return
	var move := to_goal / left * minf(distance, left)
	if map.is_free_at(from + move):
		pool.position[id] = from + move
	elif map.is_free_at(from + Vector2(move.x, 0.0)):
		pool.position[id] = from + Vector2(move.x, 0.0)
	elif map.is_free_at(from + Vector2(0.0, move.y)):
		pool.position[id] = from + Vector2(0.0, move.y)


## Any two of `ids` closer than `personal_space` move half the overlap away
## from each other, unless that would put one in a blocked cell. Neighbours
## are found through a grid, so the cost grows with the crowd, not its square.
func _push_apart(ids: PackedInt32Array) -> void:
	var grid := {}
	for id in ids:
		var key := Vector2i((pool.position[id] / personal_space).floor())
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		grid[key].append(id)
	for id in ids:
		var key := Vector2i((pool.position[id] / personal_space).floor())
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var near: PackedInt32Array = grid.get(key + Vector2i(dx, dy), PackedInt32Array())
				for other in near:
					if other <= id:
						continue
					var apart := pool.position[other] - pool.position[id]
					var gap := apart.length()
					if gap >= personal_space:
						continue
					var push := (apart / gap if gap > 0.001 else Vector2.RIGHT) * (personal_space - gap) * 0.5
					if map.is_free_at(pool.position[id] - push):
						pool.position[id] -= push
					if map.is_free_at(pool.position[other] + push):
						pool.position[other] += push
