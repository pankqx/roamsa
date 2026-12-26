# Architecture

ROAMSA is a Godot 4.8 project in GDScript. This page is the map. The reasons are in [TECHNICAL_DECISIONS.md](../TECHNICAL_DECISIONS.md).

## Repository

```
game/                 the Godot project
  autoload/           services that live for the whole session
  characters/         avatar assembly and animation, shared by player and citizens
  player/             input, movement, camera
  citizens/           schedules, walking, talking
  vehicles/           scooter, traffic, sky-rail
  world/              city, planet shader, sky, time, weather
  shop/  ui/          screens
  data/               all content and balance, as JSON
  assets/             built models, audio, fonts
  tests/              headless tests
tools/                scripts that build models and audio
docs/                 you are here
```

Code is grouped by feature, so one feature is usually one folder.

## Layers

```
 UI  ·  player input            asks for things, shows things
        │ calls        ▲ signals (Events)
 Services: Ledger · Wardrobe · GameClock · Weather · SaveSystem
        │ read         ▲
 Data: Catalog  ←  game/data/*.json
```

- **UI never changes state.** It calls a service and redraws when `Events` says something changed.
- **Services never know about UI or scenes.** That is what lets them move to a server later.
- **Features do not reach into each other's nodes.** They use `Events` or a service.

## Services

| Autoload | Owns | Main calls |
|---|---|---|
| `Events` | Signals only | |
| `Catalog` | Read-only content from `data/` | `item(id)`, `balance(path)` |
| `GameClock` | Time of day, day count | `hour`, `is_night()` |
| `Ledger` | Sols and the transaction log | `purchase(id)`, `pay(amount, reason)`, `earn(amount, reason)` |
| `Wardrobe` | Owned items, outfit, looks | `owns(id)`, `equip(id)` |
| `SaveSystem` | Save files | `save_game()`, `load_game()` |
| `Settings` | Player options, quality profile | |
| `Sfx` | Audio playback | `play(name)` |

`Ledger` returns a result (`ok`, `not_enough_sols`, `already_owned`, `unknown_item`, `invalid_amount`) and never throws or half-completes.

## The planet

The city is authored flat. A shader include, `world/shaders/planet.gdshaderinc`, wraps every vertex onto a sphere:

- `planet_origin` is the point that stays flat. It follows the player, so collision and picture always agree near them.
- `planet_radius` is about 1,300 m in play, a gentle curve. In the main menu it shrinks to about 60 m, and the whole city becomes a tiny planet. Starting a
  game grows it back, which is the opening shot.

Physics stays flat and simple. Anything drawn in the world must use the include or it will float at a distance.

## One material

World geometry shares `world.gdshader`. Vertex colour is paint, vertex alpha is occlusion, `UV.x` is the paint kind (see the
[art bible](ART_BIBLE.md#paint-kinds)). Repeated props become `MultiMesh` batches when the city loads.

## Characters

`Avatar` builds a person from separate skinned meshes on one skeleton: body, hair, top, bottom, shoes, accessories. An outfit is a dictionary of ids, so
the same data dresses the player, a citizen, a shop preview and, later, a networked player.

## Saving

One JSON file with a `version`. Each service adds its own section with `to_save()` and restores it with `from_save()`, which must accept missing or
wrong values and fall back to defaults. Saves are written to a temporary file and then swapped, and the previous save is kept as a backup.

## Room for what comes next

| Future | Already in place | Still to do |
|---|---|---|
| Multiplayer | State only changes in services, outfits and time are plain data | Replication, authority, prediction |
| Jobs, business | `Ledger` records a reason for every transaction | Contracts, payroll |
| More districts | Layout is data, props are batched | Streaming chunks |
| Mobile | Same renderer on every platform, quality profiles | Touch controls |
