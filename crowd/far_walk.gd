class_name FarWalk
extends RefCounted
## How a FAR actor moves: one cheap step toward its goal.
##
## It tries straight ahead. If the cell it would land on is blocked it tries
## 45 degrees to one side, then the other, then 90 degrees each way, starting
## with the side that worked last time so it does not dither in front of a
## wall. If nothing is free it stays where it is.
##
## This is not route finding. It gets round small things and gets stuck in
## front of large ones. That is the price of the FAR level; an actor that
## matters is FULL by the time the player can see it.

const TURNS: Array[float] = [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]


## Moves actor `id` up to `distance` toward its goal. Returns false if it
## could not move.
static func step(pool: ActorPool, id: int, map: CrowdMap, distance: float) -> bool:
	var from := pool.position[id]
	var to_goal := pool.goal[id] - from
	var left := to_goal.length()
	if left < 1.0:
		return true
	var ahead := to_goal / left * minf(distance, left)
	var prefer := -1.0 if pool.side[id] == 0 else 1.0
	for turn in TURNS:
		var at := from + ahead.rotated(turn * prefer)
		if map.is_free_at(at):
			pool.position[id] = at
			if turn != 0.0:
				pool.side[id] = 1 if turn * prefer > 0.0 else 0
			return true
	return false
