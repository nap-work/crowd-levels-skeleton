extends SceneTree
## The claims the README makes, checked. No scene and no window:
##   godot --headless --import
##   godot --headless -s tests/run_tests.gd

const VIEW := Rect2(1000, 1000, 480, 270)
const TICK := 1.0 / 60.0

var _failed := 0


func _init() -> void:
	_sleepers_cost_nothing()
	_identity_survives_every_level()
	_two_rings_do_not_flip()
	_far_steps_round_a_tree_and_never_into_one()
	_far_actors_take_turns()
	_a_noise_wakes_a_chain()
	_the_cap_holds()
	_the_same_start_gives_the_same_crowd()
	print("FAILED: %d" % _failed if _failed > 0 else "ALL PASSED")
	quit(1 if _failed > 0 else 0)


func _open_map() -> CrowdMap:
	return CrowdMap.create(200, 200)


func _sleepers_cost_nothing() -> void:
	var times: Array[float] = []
	for sleepers: int in [100, 50000]:
		var sim := CrowdSim.create(_open_map())
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in sleepers:
			# Asleep, and nowhere near the player or the camera.
			sim.add(Vector2(rng.randf_range(0, 800), rng.randf_range(0, 800)), 20.0, true)
		var began := Time.get_ticks_usec()
		for t in 600:
			sim.step(TICK, VIEW.get_center(), VIEW)
		times.append((Time.get_ticks_usec() - began) / 600.0)
		_check(sim.pool.count(ActorPool.Level.DORMANT) == sleepers, "%d sleepers far away all stay dormant" % sleepers)
	print("     a step with 100 sleepers: %.1f us; with 50,000: %.1f us" % [times[0], times[1]])
	_check(times[1] < 200.0, "a step with 50,000 sleepers still costs a small fraction of a millisecond")


func _identity_survives_every_level() -> void:
	var sim := CrowdSim.create(_open_map())
	var id := sim.add(VIEW.get_center() + Vector2(900, 0), 30.0, false)
	sim.pool.health[id] = 37
	var seen := {}
	var view := VIEW
	for t in 4000:
		# The camera stays put while the actor walks in, then leaves it behind.
		if t > 2400:
			view.position.x -= 4.0
		sim.step(TICK, VIEW.get_center(), view)
		seen[sim.pool.level[id]] = true
	_check(seen.has(ActorPool.Level.FAR) and seen.has(ActorPool.Level.FULL), "one actor was FAR, then FULL")
	_check(sim.pool.level[id] == ActorPool.Level.FAR, "and FAR again once the camera left it behind")
	_check(sim.pool.health[id] == 37 and sim.pool.size() == 1, "with the same id and the same health throughout")


func _two_rings_do_not_flip() -> void:
	var flips: Array[int] = []
	for two_rings: bool in [false, true]:
		var sim := CrowdSim.create(_open_map())
		sim.brain = func(_sim: CrowdSim, _id: int) -> void: pass
		if not two_rings:
			sim.rings.outer_margin = sim.rings.inner_margin
			sim.rings.wait = 0.0
		var edge := sim.rings.inner(VIEW).end.x
		var id := sim.add(Vector2(edge, VIEW.get_center().y), 60.0, false)
		var last := sim.pool.level[id]
		var count := 0
		for t in 1200:
			# Pace back and forth across the inner ring's edge.
			sim.pool.goal[id] = Vector2(edge + (40.0 if (t / 60) % 2 == 0 else -40.0), VIEW.get_center().y)
			sim.step(TICK, Vector2.ZERO, VIEW)
			if sim.pool.level[id] != last:
				count += 1
				last = sim.pool.level[id]
		flips.append(count)
	print("     level changes in 20 s on the line: %d with one ring, %d with two rings and a wait" % [flips[0], flips[1]])
	_check(flips[0] > 10, "with one ring an actor pacing on the line keeps changing level")
	_check(flips[1] <= 1, "with two rings and a wait it changes level once at most")


func _far_steps_round_a_tree_and_never_into_one() -> void:
	var map := _open_map()
	for y in range(48, 53):
		map.set_blocked(Vector2i(60, y), true)
	var pool := ActorPool.new()
	var id := pool.add(Vector2(50.5, 50.5) * CrowdMap.CELL, 30.0, false)
	pool.goal[id] = Vector2(70.5, 50.5) * CrowdMap.CELL
	var inside_a_tree := false
	for t in 400:
		FarWalk.step(pool, id, map, 6.0)
		inside_a_tree = inside_a_tree or not map.is_free_at(pool.position[id])
	_check(not inside_a_tree, "a far actor never stands in a blocked cell")
	_check(pool.position[id].distance_to(pool.goal[id]) < 8.0, "and gets round a small obstacle to its goal")
	# A wall too wide to step round: it waits rather than walking through.
	for y in range(0, 200):
		map.set_blocked(Vector2i(90, y), true)
	pool.goal[id] = Vector2(110.5, 50.5) * CrowdMap.CELL
	for t in 2000:
		FarWalk.step(pool, id, map, 6.0)
	_check(pool.position[id].x < 90.0 * CrowdMap.CELL, "a wall it cannot step round stops it (the honest limit of the far step)")


func _far_actors_take_turns() -> void:
	var sim := CrowdSim.create(_open_map())
	for i in 120:
		sim.add(Vector2(100 + i * 4, 100), 20.0, false)
	var before := sim.pool.position.duplicate()
	sim.step(TICK, Vector2(3000, 3000), VIEW)
	var moved := 0
	for i in 120:
		if sim.pool.position[i] != before[i]:
			moved += 1
	_check(moved == 120 / sim.far_every, "one tick moves one slice of the far actors (%d of 120)" % moved)
	for t in sim.far_every - 1:
		sim.step(TICK, Vector2(3000, 3000), VIEW)
	moved = 0
	for i in 120:
		if sim.pool.position[i] != before[i]:
			moved += 1
	_check(moved == 120, "after a full round every far actor has moved once")


func _a_noise_wakes_a_chain() -> void:
	var sim := CrowdSim.create(_open_map())
	for i in 10:
		sim.add(Vector2(200 + i * 60, 200), 20.0, true)
	var loner := sim.add(Vector2(2000, 2000), 20.0, true)
	var woken := sim.noise(Vector2(200, 200), 30.0)
	_check(woken == 10, "a noise by the first sleeper wakes the whole row, neighbour by neighbour (%d of 10)" % woken)
	_check(sim.pool.asleep[loner] == 1, "and not the one far away")


func _the_cap_holds() -> void:
	var sim := CrowdSim.create(_open_map())
	sim.rings.cap = 50
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400:
		sim.add(VIEW.get_center() + Vector2(rng.randf_range(-600, 600), rng.randf_range(-600, 600)), 30.0, false)
	var most := 0
	for t in 1800:
		sim.step(TICK, VIEW.get_center(), VIEW)
		most = maxi(most, sim.pool.count(ActorPool.Level.FULL))
	_check(most == 50, "never more than the cap are FULL at once (most: %d of 400 walking in)" % most)
	_check(sim.full.size() == sim.pool.count(ActorPool.Level.FULL), "the list of FULL actors matches the pool")


func _the_same_start_gives_the_same_crowd() -> void:
	var prints: Array[int] = []
	for run in 2:
		var map := CrowdMap.with_groves(120, 120, 9, 40)
		var sim := CrowdSim.create(map)
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		for i in 600:
			sim.add(map.random_free(rng), rng.randf_range(18.0, 34.0), i % 3 == 0)
		var at := Vector2(900, 900)
		for t in 900:
			at.x += 0.5
			sim.step(TICK, at, Rect2(at - Vector2(240, 135), Vector2(480, 270)))
		prints.append(hash(sim.pool.position) ^ hash(sim.pool.level))
	_check(prints[0] == prints[1], "the same start and the same steps give exactly the same crowd")


func _check(ok: bool, what: String, quiet := false) -> void:
	if not ok:
		_failed += 1
		print("FAIL ", what)
	elif not quiet:
		print("ok   ", what)
