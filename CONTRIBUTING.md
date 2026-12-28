# Contributing to ROAMSA

Thank you for being here. This page gets you from nothing to a first pull request.

## Set up

1. Install [Godot 4.8](https://godotengine.org/download) standard. That is all you need to change code, data or scenes.
2. Fork and clone the repository, then import `game/project.godot` in Godot.
3. Press F5. If Central City loads, you are ready.

Only people who change models need more: Python 3.13 and `pip install bpy==5.3.1`. See the [art bible](docs/ART_BIBLE.md#building-models).

## Pick something

- Issues labelled **good first issue** are small and explained.
- Issues labelled **help wanted** are bigger and open to anyone.
- For a new system or anything that changes how the game feels, open an issue first. It saves you from building something that will not fit.

Comment on an issue to claim it. If there is no update for two weeks, someone else may pick it up.

## First contributions that need no code

### Add a citizen

Open `game/data/citizens.json` and copy an existing entry:

```json
{
  "id": "meenakshi",
  "name": "Meenakshi",
  "job": "Kite maker",
  "look": {
    "skin": "#a8693f", "eyes": "#3b2415", "hair_color": "#2b1a14", "face": "soft",
    "hair": "hair_bun", "beard": "", "top": "kurta_marigold", "bottom": "joggers_sand", "shoes": "sneaker_chalk", "accessory": ""
  },
  "day": [ [6, "home_west"], [9, "market"], [17, "beach"], [21, "home_west"] ],
  "lines": [ "Wind is good today. The sky wants company." ]
}
```

- `look` uses item ids from `game/data/catalog.json`. `face` is `soft`, `even` or `strong`. `beard` and `accessory` may be empty.
- `day` lists the hour a citizen sets off and the place they go. Place names are in `game/data/places.json`.
- Two to four `lines` is ideal. Keep each under 90 characters. Write people, not jokes about people.

### Add a shop item

Open `game/data/catalog.json`. An item is a wearable mesh plus colours and a price:

```json
{ "id": "hoodie_monsoon", "name": "Monsoon Hoodie", "slot": "top", "mesh": "top_hoodie", "price": 340, "colors": ["#1f6f8b", "#f2f5f7", "#ffb703"], "print": "leheriya" }
```

Colours are primary, secondary, trim. `print` is optional and drawn in the trim colour: `buti` (small flowers), `stripes`, `ikat`, `checks` or
`leheriya` (diagonal waves). Look at it in the Loom & Lane shop before you send it.

### Add a rule for the permit desk

The office job on Level 12 of Zenith House asks the player to approve or send back building permits. Each rule is one line in `game/data/shifts.json`:

```json
{ "id": "flat_not_rose", "text": "Approve flat roofs, unless they are rose.", "yes": [{ "roof": ["flat"] }], "no": [{ "color": ["rose"] }] }
```

A permit passes if it matches something in `yes` and nothing in `no`. Roofs are `dome`, `flat`, `spire`; colours are `teal`, `gold`, `rose`, `violet`;
floors are 2 to 5. The tests refuse a rule that says yes or no to nearly everything.

### Add a rally level

A level is a list of ramps, drums, pots and bridges in `game/data/rally.json`. [docs/RALLY.md](docs/RALLY.md) lists every piece, and a solver checks that your level
can be finished.

Never put prices, names or balance numbers in code.

## Pull requests

1. Branch from `main`: `feature/kite-shop`, `fix/scooter-reverse`, `data/citizen-meenakshi`.
2. Keep one idea per pull request.
3. Run the checks:

   ```bash
   godot --headless --path game --import
   godot --headless --path game res://tests/run_tests.tscn
   ```

4. Fill in the template. For anything visible, add a screenshot or short clip.
5. A maintainer reviews it. Expect questions, not judgement.

## Code style

- GDScript with static types. Run no formatter wars: follow the file you are in.
- Files and folders `snake_case`, classes `PascalCase`, signals in the past tense (`item_purchased`).
- Comment *why*, not *what*.
- Features talk through the `Events` bus or a service, not by reaching into each other's nodes.

## Rules that protect the project

- **ROAMSA is not open source.** You may read it and change it to contribute, and nothing else. By sending a contribution you agree to section 3 of the
  [licence](LICENSE): you keep your copyright, and the project may use your work for good. Please read it first.
- **Only add work you made or that is clearly CC0, CC BY, MIT or OFL.** Name the source in `game/assets/CREDITS.md`.
- **No characters, logos, music or designs from other games, films or brands.** "Inspired by" means feeling, never copying.
- If you used an AI tool to make an asset, say so in the pull request, and check that the result is not a lookalike of existing work.
- No real people. No real brands on signs.

## How decisions are made

Small choices belong to whoever does the work. Choices that are hard to undo go in
[TECHNICAL_DECISIONS.md](TECHNICAL_DECISIONS.md) through a pull request, with the options and the reason.
[@pankqx](https://github.com/pankqx) has the final say while the project is young. Regular contributors are invited to become maintainers.
