class_name CrowdView
extends Node2D
## The picture of the crowd. It reads the simulation and draws; it never
## moves an actor, decides anything or keeps time.
##
## Only FULL actors get a node (`ActorBody`). Bodies are reused: when an
## actor stops being FULL its body goes back on a spare list for the next
## one. Replace `ActorBody` with your own scene (a sprite, an animation
## player) and set it from the actor's row in `_show`.
##
## The overlay draws what the player never sees: FAR points, sleepers and
## the two rings.

const DORMANT_COLOUR := Color(0.62, 0.6, 0.72)
const FAR_COLOUR := Color(0.95, 0.71, 0.35)
const FULL_COLOUR := Color(0.56, 0.73, 0.54)

var sim: CrowdSim
var view_rect := Rect2()
var overlay := true
## How many map pixels one screen pixel covers, so the overlay keeps its
## thickness when the camera zooms out. The demo sets it.
var pixel := 1.0

var _bodies := {}  # actor id -> ActorBody
var _spare: Array[ActorBody] = []


func _process(_delta: float) -> void:
	if sim == null:
		return
	var seen := {}
	for id in sim.pool.size() if not sim.levels_on else 0:
		if sim.pool.asleep[id] == 0:
			seen[id] = true
	for id in sim.full:
		seen[id] = true
	for id: int in _bodies.keys():
		if not seen.has(id):
			var body: ActorBody = _bodies[id]
			body.visible = false
			_spare.append(body)
			_bodies.erase(id)
	for id: int in seen:
		if not _bodies.has(id):
			var body: ActorBody = _spare.pop_back() if not _spare.is_empty() else _new_body()
			body.visible = true
			_bodies[id] = body
		_show(_bodies[id], id)
	queue_redraw()


func body_count() -> int:
	return _bodies.size()


func _new_body() -> ActorBody:
	var body := ActorBody.new()
	add_child(body)
	return body


func _show(body: ActorBody, id: int) -> void:
	body.position = sim.pool.position[id]
	body.set_asleep(sim.pool.asleep[id] == 1)


func _draw() -> void:
	if sim == null or not overlay:
		return
	var pool := sim.pool
	for id in pool.size():
		if pool.level[id] == ActorPool.Level.DORMANT:
			draw_rect(Rect2(pool.position[id] - Vector2(2, 2) * pixel, Vector2(4, 4) * pixel), DORMANT_COLOUR, false, pixel)
		elif pool.level[id] == ActorPool.Level.FAR and sim.levels_on:
			draw_rect(Rect2(pool.position[id] - Vector2(2, 2) * pixel, Vector2(4, 4) * pixel), FAR_COLOUR)
	if sim.levels_on:
		draw_rect(sim.rings.inner(view_rect), FULL_COLOUR, false, 2.0 * pixel)
		draw_rect(sim.rings.outer(view_rect), Color(0.91, 0.46, 0.23), false, 2.0 * pixel)
	draw_rect(view_rect, Color(0.97, 0.93, 0.82, 0.8), false, pixel)
