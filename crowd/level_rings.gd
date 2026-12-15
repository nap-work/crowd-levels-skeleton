class_name LevelRings
extends RefCounted
## Two rings round the camera decide which actors are FULL.
##
##   inner ring  the camera's view grown by `inner_margin`. An actor that
##               enters it becomes FULL, so it has a body before it can be
##               seen.
##   outer ring  the view grown by `outer_margin`, wider than the inner one.
##               A FULL actor stops being FULL only after it has stayed
##               outside this ring for `wait` seconds.
##
## The gap between the rings and the wait are what stop an actor that stands
## on the line from changing level again and again.
##
## `cap` limits how many actors are FULL at once. Those over the cap stay
## FAR at the ring and get their turn when another one leaves.

var inner_margin := 96.0
var outer_margin := 288.0
var wait := 2.0
var cap := 200


func inner(view: Rect2) -> Rect2:
	return view.grow(inner_margin)


func outer(view: Rect2) -> Rect2:
	return view.grow(outer_margin)


## Moves actors between levels for this tick. `full` is the caller's list of
## FULL ids and is kept up to date here. Returns how many changed level.
func update(pool: ActorPool, full: PackedInt32Array, view: Rect2, delta: float) -> int:
	var changed := 0
	var outside := outer(view)
	# FULL actors that have been away long enough step down.
	var i := 0
	while i < full.size():
		var id := full[i]
		if outside.has_point(pool.position[id]):
			pool.outside_for[id] = 0.0
			i += 1
			continue
		pool.outside_for[id] += delta
		if pool.outside_for[id] < wait:
			i += 1
			continue
		pool.set_level(id, ActorPool.Level.DORMANT if pool.asleep[id] == 1 else ActorPool.Level.FAR)
		full[i] = full[full.size() - 1]
		full.resize(full.size() - 1)
		changed += 1
	return changed


## Promotes one actor if it is inside the inner ring and there is room.
## Called by the simulation for the actors it is already looking at, so no
## separate pass over the whole pool is needed.
func try_promote(pool: ActorPool, full: PackedInt32Array, id: int, view: Rect2) -> bool:
	if pool.level[id] == ActorPool.Level.FULL or full.size() >= cap:
		return false
	if not inner(view).has_point(pool.position[id]):
		return false
	pool.set_level(id, ActorPool.Level.FULL)
	full.append(id)
	return true
