# Jugaad Rally

Short driving levels with two pedals. Gas lifts the nose, reverse drops it, on the ground and in the air. If the car breaks, you are back at the start in about a second.
Open it from the main menu, or walk to the gate on the promenade.

Every level is data in `game/data/rally.json`, so you can add one without writing code.

## Add a level

Copy an entry in `levels` and change it:

```json
{ "id": "my_level", "name": "My Level", "hint": "One short line of advice.", "car": "car", "start": [0, 0], "finish": [60.0, 0.0],
  "pieces": [
    {"t": "ground", "c": "coral", "p": [[-12, 0], [30, 0], [36, 1.6]]},
    {"t": "tabla", "x": 40, "y": 0, "v": 9},
    {"t": "ground", "c": "teal", "p": [[46, 0], [70, 0]]}
  ] }
```

- Distances are metres. `x` runs to the right, `y` is up. Start about 12 m of ground behind the car and leave 9 m of road after the finish.
- `car` is `car`, `rickshaw`, `van` or `bus`.
- Optional: `gravity` (1 is normal), `zoom` (above 1 shows more), `lead` (how far ahead the camera looks).
- Give the level one idea. Teach it safely first, then use it once where it counts.

## Pieces

| `t` | What it is | Settings |
|---|---|---|
| `ground` | Road that follows points from left to right | `p` points, `c` paint, `h` thickness |
| `crate`, `stack` | A box, a wall of boxes | `x y w h m`, or `x y cols rows s m` |
| `matka` | Clay pot that breaks | `x y r` |
| `laddoo` | A sweet that rolls | `x y r m`, `vx` starting speed |
| `plank` | Loose plank | `x y w` |
| `seesaw` | Tips around its middle | `x y w tilt m` |
| `bridge` | Rope bridge | `x y w n` |
| `crumble` | Biscuit that falls after you touch it | `x y w wait` |
| `lift` | Platform that travels | `x y w to s o` |
| `spin` | Turning planks | `x y r arms s o` |
| `bell` | Temple bell swinging on a rope | `x y len swing s o r` |
| `tabla` | Drum that throws you up | `x y v w` |
| `mirchi` | Chillies that make you very fast | `x y w v` |
| `steam` | Pressure cooker that blows you upwards | `x y w h f on off o` |
| `sign` | A board with words | `x y text` |

The comment above each `_make_…` function in `game/rally/rally_track.gd` has the details.

## Prove that it can be finished

Nobody should get stuck on a level that is impossible. The solver learns to drive yours, then stores the drive in the level:

```bash
godot --headless --path game --fixed-fps 60 res://tests/rally_solve.tscn -- my_level 40 write
```

It prints how forgiving the level is: how often the same drive still works when the timing is a little off. Aim for 60% or more. Under 40% feels unfair.
The tests replay every stored drive, so run the solver again after changing a level.

To see your level without playing it (needs a screen):

```bash
godot --path game res://tests/rally_shot.tscn -- some_folder 25        # level number, pictures along the stored drive
godot --path game res://tests/rally_shot.tscn -- some_folder 25 0 20   # pictures at x = 0 and x = 20
```

## How it works

| File | Does |
|---|---|
| `rally/rally.gd` | One run: start, drive, fail, win, camera |
| `rally/rally_car.gd` | The vehicle: a body on two sprung wheels, held to one plane |
| `rally/rally_track.gd` | Builds the pieces |
| `rally/rally_hud.gd` | Level list, pedals for touch screens, results |
| `autoload/rally_book.gd` | Progress and prizes |

Physics runs at 120 steps a second while the rally is open, with slightly stronger gravity than the city. A first finish pays 40 sols, through the
`Ledger` like all other money.
