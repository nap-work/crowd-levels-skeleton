# Crowd Levels Skeleton

A small Godot 4 example of simulating thousands of actors when only a few
dozen are ever on screen: every actor is a row of data at one of three
levels, and only the ones near the camera get a node.

It is the structure behind the infected of Junkstead, rewritten from scratch
as a teaching example. The video explains the idea; this is the part you can
take.

![The demo zoomed out: sleepers as hollow squares, far actors as orange squares, the two rings round the camera](docs/demo.png)

**What this is not.** It is not Junkstead's code and holds none of its art,
content or balance. It is not a library and is not maintained as one. Read
it, copy what helps, and change it to fit your game.

## Run it

Godot 4.4 or newer (written on 4.6). No add-ons, no art files.

    godot --path . --import      # once, so Godot learns the class names
    godot --path .               # the demo

| Key | Does |
|---|---|
| Arrows, WASD | Walk |
| Z | Zoom out to the whole map |
| O | Overlay on or off |
| N | Make a noise: wakes sleepers nearby, and their neighbours |
| 1 2 3 4 | 500, 2,000, 10,000 or 50,000 actors |
| L | Levels on or off. Off: every awake actor takes the full step every tick |

The tests check every claim made below, with no scene and no window:

    godot --headless -s tests/run_tests.gd

## The idea

Simulate everything in full and the game stops. Simulate only what the
camera sees and the world is dead: nothing walks toward you and nothing
arrives. So everything is simulated, but not at the same depth.

**1. An actor is a row, not a node** (`crowd/actor_pool.gd`)

Position, goal, speed, health and level live in packed arrays. An actor is
its index. That index never changes, so nothing is lost when its level does.

| Level | What it is | What runs |
|---|---|---|
| DORMANT | asleep, off screen | nothing |
| FAR | awake, off screen | one cheap step, a few times a second |
| FULL | near the camera | every tick, and it gets a body to draw |

**2. Two rings decide who is FULL** (`crowd/level_rings.gd`)

An actor that enters the inner ring (a little larger than the view) becomes
FULL, so it has a body before you can see it. It stops being FULL only after
staying outside the wider outer ring for a moment.

With one ring, an actor standing on the line changes level again and again.
The test paces one across the line for twenty seconds: 19 changes with one
ring, 1 with two rings and a wait.

A cap limits how many are FULL at once. The rest wait at the ring as FAR
points and get a body when another one leaves.

**3. A far actor asks the map, not the physics engine** (`crowd/far_walk.gd`)

It steps toward its goal. If that cell is blocked it tries 45 degrees to each
side, then 90, starting with the side that worked last time. Far actors take
turns: each tick moves one twelfth of them.

This is not route finding. It gets round a tree and stops at a long wall. The
tests show both. Whether that is good enough depends on your game; a far
actor is one nobody is looking at.

**4. Sleepers are found, they do not look** (`ActorPool.wake_near`)

A dormant actor runs nothing, so it cannot notice the player. Instead
sleepers sit in a coarse grid of buckets, and each tick one look-up round the
player finds those close enough to wake. A woken actor wakes its sleeping
neighbours, and they wake theirs.

That is why sleepers are nearly free. On the machine this was written on, a
step with 100 sleepers took about 16 microseconds and with 50,000 about 55.

**5. The node only draws** (`view/crowd_view.gd`, `view/actor_body.gd`)

`CrowdView` gives each FULL actor a body from a spare list and sets its
position from the pool every frame. It never moves an actor or decides
anything. Delete the view and the simulation runs the same, which is what
lets the tests run headless.

**6. One step function** (`crowd/crowd_sim.gd`)

`CrowdSim.step(delta, player, view)` does all of the above in a fixed order.
Call it from `_physics_process`. Behaviour goes in `brain`, a function called
with an actor's id that sets its goal; the default walks at the player.

## What the levels save

Press L in the demo, or read the step time in the corner. Measured headless
on an Apple M1, debug build, half the crowd asleep and half walking at the
player, typical (median) time for one step:

| Actors | Levels on | Levels off |
|---|---|---|
| 2,000 | 0.6 ms | 4.5 ms |
| 10,000 | 3.8 ms | 68 ms |
| 50,000 (all awake by then) | 18 ms | 501 ms |

"Levels off" here still has no physics bodies and no nodes for far actors: it
only gives every awake actor the full step. A crowd of real
`CharacterBody2D` nodes costs far more than this column shows.

## Using it in your game

- **Your map.** `CrowdMap` is a grid of free and blocked cells. Fill
  `blocked` from your own tiles, or replace `is_free_at` with a call into
  your world.
- **Your behaviour.** Set `sim.brain`. Keep it cheap: it runs for every far
  actor on its turn. If full actors need more (attacks, animation states),
  add fields to `ActorPool` and step them in `CrowdSim._step_full`.
- **Your art.** Replace `ActorBody` with your own scene and set it up in
  `CrowdView._show`. Drive animation from the actor's row: the picture
  follows the data.
- **Player collision.** Nothing here blocks the player. If actors must, give
  the body a collision shape and move it from the pool; the simulation still
  owns the position.
- **Your numbers.** Ring margins, the wait, the cap, the far rate and the
  wake radius are plain fields with example values. Tune them for your game.
- **Saving.** The pool is arrays. Write them out and read them back.

## Limits

- Far actors do not find routes and can wait behind a wall for ever.
- Full actors here are simple: slide along blocked cells, push apart. No
  attacks, no path finding, no animation.
- `CrowdSim` rebuilds its list of far actors with a pass over the pool
  whenever a level changes. That pass grows with the pool; keep the list up
  to date in place if you need tens of thousands awake.
- One map, one player, one camera.

## Layout

    crowd/      the simulation: no nodes, runs headless
      actor_pool.gd    rows and levels, the sleeper grid, waking
      level_rings.gd   the two rings, the wait, the cap
      far_walk.gd      the cheap step
      crowd_sim.gd     one step of everything
      crowd_map.gd     free and blocked cells
    view/       the picture: nodes that only draw
    demo/       walk about and watch
    tests/      the claims above, checked

## Licence

MIT. See `LICENSE`.
