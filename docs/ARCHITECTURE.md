# Architecture

ROAMSA is a Godot 4.8 project in GDScript. This page is the map. The reasons are in [TECHNICAL_DECISIONS.md](../TECHNICAL_DECISIONS.md).

## Repository

```
game/                 the Godot project
  autoload/           services that live for the whole session
  characters/         avatar assembly, faces and animation, shared by player and citizens
  player/             input, movement, camera
  citizens/           schedules, walking, talking, keeping the streets busy
  vehicles/           scooter, cars, traffic, radio
  rally/              Jugaad Rally: car physics, track pieces, levels, its own screen
  world/              city, places you can use, sky, shaders
  ui/                 menus, HUD, map, wardrobe and shop, opening film, office shift, logo
  data/               all content and balance, as JSON
  assets/             built models, audio, fonts
  web/                the page around the browser version
  tests/              automatic tests, and scripts that photograph the game
tools/                scripts that build models and audio
docs/                 you are here
```

Code is grouped by feature, so one feature is usually one folder.

## Layers

```
 UI  ·  player input            asks for things, shows things
        │ calls        ▲ signals (Events)
 Services: Ledger · Wardrobe · GameClock · SaveSystem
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
| `GameClock` | Time of day, day count, weather | `hour`, `is_night()`, `set_weather(name)` |
| `Ledger` | Sols and the transaction log | `purchase(id)`, `pay(amount, reason)`, `earn(amount, reason)` |
| `Wardrobe` | Owned items, outfit, face and colours | `owns(id)`, `equip(slot, id)`, `look()` |
| `SaveSystem` | Save files | `save_game()`, `load_game()` |
| `RallyBook` | Rally progress and prizes, in its own file | `finished(id, time)`, `collect()` |
| `Settings` | Player options, quality profile, automatic sharpness in browsers | |
| `Sfx` | Audio playback | `play(name)` |

`Ledger` returns a result (`ok`, `not_enough_sols`, `already_owned`, `unknown_item`, `invalid_amount`) and never throws or half-completes.

## The planet

The city is authored flat. A shader include, `world/shaders/planet.gdshaderinc`, wraps every vertex onto a sphere:

- `planet_origin` is the point that stays flat. It follows the player, so collision and picture always agree near them.
- `planet_radius` is 820 m in play, a gentle curve. In the main menu it shrinks to 78 m, and the whole city becomes a tiny planet. Starting a
  game grows it back, which is the fall from space after the opening film.

Physics stays flat and simple. Anything drawn in the world must use the include or it will float at a distance.

## One material

World geometry shares `world.gdshader`. Vertex colour is paint, vertex alpha is occlusion, `UV.x` is the paint kind (see the
[art bible](ART_BIBLE.md#paint-kinds)). Repeated props become `MultiMesh` batches when the city loads.

Every building has a light twin, `<name>_far.glb`, made by the same script without rounded edges and small parts. `City` draws it from a distance, and it alone casts
the building's shadow. `Settings.quality` decides how close you have to be for the full version.

## The painted look

| Piece | File | Does |
|---|---|---|
| Brush dabs, planes of light, prints, paper | `world/shaders/print.gdshaderinc` | Everything that shades a surface goes through here |
| Sky | `world/shaders/sky.gdshader` | Dabbed clouds, far hills, the rangoli sun, stitched stars |
| Day | `world/atmosphere.gd` | One table of skies by the hour, plus the sun and its shadows |

## Characters

`Avatar` builds a person from separate skinned meshes on one skeleton: body, hair, top, bottom, shoes, accessories. An outfit is a dictionary of ids, so
the same data dresses the player, a citizen, a shop preview and, later, a networked player.

## People in the streets

Named citizens follow `data/citizens.json` all day, wherever the player is. Everyone else is a passer-by: when one drifts more than 88 m away, `Crowd` brings
them back into the neighbourhood, behind the player or far up the street. Fewer return at night and in the rain. That is how 34 people fill a city.

## Vehicles

`Vehicle` holds what every vehicle shares: getting in and out, fuel, steering, walls. `Scooter` and `CityCar` add how it feels and moves. `Traffic` is separate and
simpler: cars on fixed lanes that never cross, which stop for people and for each other.

## Jugaad Rally

`Rally` runs in the same scene as the city, 4 km away, and `main.gd` hides the city while it is open. Cars are rigid bodies on sprung wheels, held to one plane. Levels
are data. See [RALLY.md](RALLY.md).

On a phone `main.gd` starts in a light mode: the city is not loaded until someone asks for it, and the menu offers the rally first.

## Things to use

`Interactable.make(parent, position, prompt, action, reach)` is all it takes to add something the player can use. `world/city_life.gd` is the list of everything in
Central City that works this way.

## Saving

One JSON file with a `version`. Each service adds its own section with `to_save()` and restores it with `from_save()`, which must accept missing or
wrong values and fall back to defaults. Saves are written to a temporary file and then swapped, and the previous save is kept as a backup.

## Room for what comes next

| Future | Already in place | Still to do |
|---|---|---|
| Multiplayer | State only changes in services, outfits and time are plain data | Replication, authority, prediction |
| Jobs, business | `Ledger` records a reason for every transaction | Contracts, payroll |
| More districts | Layout is data, props are batched | Streaming chunks |
| Mobile | Same renderer on every platform, quality profiles, touch pedals in the rally | Touch controls in the city |
