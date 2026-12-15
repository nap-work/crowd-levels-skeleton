class_name CrowdMap
extends RefCounted
## The ground the crowd walks on: a grid of cells, each free or blocked.
## Actors ask this grid whether a cell is free. Nothing here is a node and
## nothing uses the physics engine.

const CELL := 16.0

var width: int
var height: int
var blocked: PackedByteArray


static func create(cells_wide: int, cells_high: int) -> CrowdMap:
	var map := CrowdMap.new()
	map.width = cells_wide
	map.height = cells_high
	map.blocked = PackedByteArray()
	map.blocked.resize(cells_wide * cells_high)
	return map


## A map with groves of blocked cells, the same for the same seed.
static func with_groves(cells_wide: int, cells_high: int, map_seed: int, groves: int) -> CrowdMap:
	var map := create(cells_wide, cells_high)
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	for g in groves:
		var centre := Vector2i(rng.randi_range(0, cells_wide - 1), rng.randi_range(0, cells_high - 1))
		var radius := rng.randi_range(2, 7)
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var cell := centre + Vector2i(dx, dy)
				if map.in_bounds(cell) and dx * dx + dy * dy <= radius * radius and rng.randf() < 0.45:
					map.blocked[cell.y * cells_wide + cell.x] = 1
	return map


func size_px() -> Vector2:
	return Vector2(width, height) * CELL


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func cell_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


func set_blocked(cell: Vector2i, is_blocked: bool) -> void:
	blocked[cell.y * width + cell.x] = 1 if is_blocked else 0


func is_free(cell: Vector2i) -> bool:
	return in_bounds(cell) and blocked[cell.y * width + cell.x] == 0


func is_free_at(at: Vector2) -> bool:
	return is_free(cell_of(at))


## A free position, drawn with the caller's dice.
func random_free(rng: RandomNumberGenerator) -> Vector2:
	for attempt in 1000:
		var cell := Vector2i(rng.randi_range(0, width - 1), rng.randi_range(0, height - 1))
		if is_free(cell):
			return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
	return size_px() * 0.5
