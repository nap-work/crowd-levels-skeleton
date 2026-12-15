class_name ActorPool
extends RefCounted
## Every actor of the map, as rows in packed arrays. An actor is its id: the
## index of its row. The id never changes, whatever level the actor is at, so
## its health, its goal and everything else stay with it.
##
## Three levels:
##   DORMANT  asleep and off screen. A row and a place in the sleeper grid.
##            Nothing runs for it.
##   FAR      awake and off screen. A point that takes a cheap step a few
##            times a second (FarWalk).
##   FULL     near the camera. Stepped every tick, and the view gives it a
##            body to draw.
##
## No row is a node. The view (view/crowd_view.gd) reads these arrays.

enum Level { DORMANT, FAR, FULL }

## Sleepers are kept in a coarse grid so that "who is asleep near here" is a
## look-up of a few buckets, however many sleep elsewhere.
const BUCKET := 128.0

var position := PackedVector2Array()
var goal := PackedVector2Array()
var speed := PackedFloat32Array()
var health := PackedInt32Array()
var level := PackedByteArray()
var asleep := PackedByteArray()
## Which side this actor last stepped round an obstacle: 1 or 0.
var side := PackedByteArray()
## Seconds a FULL actor has spent outside the outer ring.
var outside_for := PackedFloat32Array()

var _sleepers := {}  # Vector2i bucket -> PackedInt32Array of ids
var _count := PackedInt32Array([0, 0, 0])


func size() -> int:
	return position.size()


func count(of_level: Level) -> int:
	return _count[of_level]


func add(at: Vector2, walk_speed: float, starts_asleep: bool) -> int:
	var id := position.size()
	position.append(at)
	goal.append(at)
	speed.append(walk_speed)
	health.append(100)
	asleep.append(1 if starts_asleep else 0)
	side.append(1)
	outside_for.append(0.0)
	level.append(Level.DORMANT if starts_asleep else Level.FAR)
	_count[level[id]] += 1
	if starts_asleep:
		_bucket_add(id)
	return id


func set_level(id: int, to: Level) -> void:
	if level[id] == to:
		return
	if level[id] == Level.DORMANT:
		_bucket_remove(id)
	_count[level[id]] -= 1
	level[id] = to
	_count[to] += 1
	outside_for[id] = 0.0
	if to == Level.DORMANT:
		_bucket_add(id)


## Wakes one actor. A sleeper that had no body becomes a FAR point; one that
## already had a body keeps it.
func wake(id: int) -> void:
	if asleep[id] == 0:
		return
	asleep[id] = 0
	if level[id] == Level.DORMANT:
		set_level(id, Level.FAR)


## Wakes every sleeper within `radius` of `at`, and then every sleeper within
## `chain` of one that woke, and so on. Returns the ids woken, in order.
func wake_near(at: Vector2, radius: float, chain: float) -> PackedInt32Array:
	var woken := PackedInt32Array()
	for id in sleepers_near(at, radius):
		wake(id)
		woken.append(id)
	var next := 0
	while next < woken.size() and chain > 0.0:
		for id in sleepers_near(position[woken[next]], chain):
			wake(id)
			woken.append(id)
		next += 1
	return woken


## Ids of DORMANT actors within `radius` of `at`, from the bucket grid. A
## sleeper that already has a body is FULL and is not in the grid; CrowdSim
## checks those from its own list of FULL actors.
func sleepers_near(at: Vector2, radius: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var from := Vector2i(floori((at.x - radius) / BUCKET), floori((at.y - radius) / BUCKET))
	var to := Vector2i(floori((at.x + radius) / BUCKET), floori((at.y + radius) / BUCKET))
	for by in range(from.y, to.y + 1):
		for bx in range(from.x, to.x + 1):
			var ids: PackedInt32Array = _sleepers.get(Vector2i(bx, by), PackedInt32Array())
			for id in ids:
				if position[id].distance_squared_to(at) <= radius * radius:
					found.append(id)
	return found


func _bucket_of(id: int) -> Vector2i:
	return Vector2i(floori(position[id].x / BUCKET), floori(position[id].y / BUCKET))


func _bucket_add(id: int) -> void:
	var key := _bucket_of(id)
	var ids: PackedInt32Array = _sleepers.get(key, PackedInt32Array())
	ids.append(id)
	_sleepers[key] = ids


func _bucket_remove(id: int) -> void:
	var key := _bucket_of(id)
	var ids: PackedInt32Array = _sleepers.get(key, PackedInt32Array())
	var at := ids.find(id)
	if at >= 0:
		ids.remove_at(at)
		_sleepers[key] = ids
