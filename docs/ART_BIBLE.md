# Art bible

One sentence: **a travel poster you can walk around in.**

![Central City on a clear morning](images/city.jpg)

ROAMSA borrows its way of seeing from the painted travel posters of the railway age: flat planes of gouache, visible brush dabs, cream paper, warm light against cool
shade, a big quiet sky. The city itself has the grandeur of epic cinema, with domes and carved gates. We borrow a way of painting. We never borrow pictures, characters,
logos, lettering or places from someone else's work.

## The six rules

1. **No outlines.** Shapes are told apart by light, colour and shade. If two things melt into each other, change a colour.
2. **Planes, laid down in dabs.** Light has two or three steps, and the edge between them follows the brush. `painted()`, `brush()` and `laid_on()` in `print.gdshaderinc` do this.
3. **Warm light, cool shade.** Sunlight is cream, shade is blue-grey. Nothing goes black, and nothing is pure white: the lightest colour is paper.
4. **Big, medium, small.** One big shape, a few medium, a handful of small details at eye height. If it does not read as a silhouette, simplify it.
5. **Always morning.** The day sky is teal that fades to cream. No sunsets, no orange, pink or violet skies. A test checks this.
6. **The horizon bends.** The world is a small planet, so streets curve away. Every shader includes `planet.gdshaderinc`.

Ornament still comes from cloth: block prints, ikat, leheriya, rangoli. Use it on clothes, paving and the sun, never as noise on everything.

## Palette

The poster is printed in eight colours. You can write any colour in a model script: when the model is built, `poster()` in `tools/blender/kit.py` leans it towards the nearest of
these, and turns greys into cream or slate. Clothes are dyed the same way in the game. Skin and hair keep their own colours.

| Brick | Terracotta | Straw | Olive | Pine | Haze | Mauve | Clay rose |
|---|---|---|---|---|---|---|---|
| `#b84a36` | `#db8a57` | `#ebbf73` | `#788a4d` | `#408580` | `#6b99ab` | `#a88a8f` | `#d6806e` |

| Use | Colours |
|---|---|
| Paper, lit stone | `#f0e0bf` |
| Sky | `#74abb8` above, `#ece3c9` at the horizon |
| Menus | `#17302f` ink · `#fbf1dc` cream · `#b8402a` brick · `#e2a440` ochre · `#2f7f7a` pine |
| Night | `#16293f` sky · `#ffcf7a` windows |

A building uses one dominant colour, one partner and one accent. Neighbours must differ. The whole day of skies is one table, `DAY` in `world/atmosphere.gd`.

Letters are League Spartan for names, signs and buttons, and Jost for reading. Menus are flat and square, like a printed ticket.

## People

![The character creator](images/create.jpg)

- Adult proportions, about 6.6 heads tall. Real shoulders, hands and knees.
- The face is one smooth form with drawn eyes, brows and lips. Three face shapes, `soft`, `even` and `strong`, are one morph at 0, 0.5 and 1.
- Hair is made of heavy locks with drawn strands. You should be able to name someone from the hair alone.
- Every face, body, age and dress sense belongs here. Clothes from any culture are worn with respect, not as costume.
- Wearables are separate meshes on one shared skeleton, so any top works with any bottom.
- No real people, and no lookalikes.

## Paint kinds

All world geometry shares **one material**. Vertex colour is the paint, and `UV.x` says what the surface *does*:

| `UV.x` | Kind | Effect |
|---|---|---|
| 0 | Matte | Walls, stone, wood |
| 1 | Glossy | Vehicles, tiles, plastic |
| 2 | Window | Reflects sky by day, some light up at night. `UV.y` is a random seed |
| 3 | Lamp | Glows at night |
| 4 | Neon | Always glows, stronger at night |
| 5 | Foliage | Clumps of dabs, cool inside, ochre in the sun. Sways, `UV.y` is how much |
| 6 | Cloth | Flutters. `UV.y` is how much |
| 7 | Road | Turns wet and reflective in rain |
| 8 | Decal | Flat paint on the ground, lifted a little so it never flickers |
| 9 | Paving | Joints and scattered flowers |
| 10 | Grass | Long soft strokes |
| 11 | Sand | |
| 12 | Leg | Swings from the hip when the animal walks. `UV.y` is the hip height plus 10 times the leg (1 front left, 2 front right, 3 back left, 4 back right) |
| 13 | Wing | Beats about the body. `UV.y` is the side, -1 or 1 |

Legs and wings move only in a MultiMesh with custom data: `x` is where the animal is in its step or wing beat, `y` how fast it walks, `z` how hard it flaps.

Vertex alpha is baked occlusion. This is why a whole street draws in a few hundred calls. Please do not add a new material without a reason in
[TECHNICAL_DECISIONS.md](../TECHNICAL_DECISIONS.md).

Wearables use the same idea: `UV.x` 1, 2 or 3 picks the item's primary, secondary or trim colour, and 0 keeps the painted colour. `UV2` is centimetres
around and along the garment, which is what lets a print follow the cloth.

## Budgets

| Asset | Triangles |
|---|---|
| Landmark, or building with an interior | 55,000 |
| Building | 45,000 |
| Dressed person | 32,000 |
| Vehicle | 6,500 |
| Street prop | 2,000 |

These describe what is in the game now. Less is better. Every building also has a light twin, `<name>_far`, of 1,500 to 15,000 triangles, built by the same script.

## The rest of the planet

Five lands lie across the sea to the south, where the beach and the pier look out: desert mesas with an oasis, a snowy peak with a pine forest
and a waterfall, a glacier with icebergs, rice terraces with a village and wind turbines, and a sleeping volcano in a jungle. Because the
world is round, only their tall parts show over the horizon from the street. Climb the office or ride the big wheel to see more.

They are not modelled in Blender. `world/wilds.gd` builds them while the game loads, from a height function per land, and paints each
piece of ground by how high and how steep it is. Plants and small buildings come from `world/flora.gd`, animals, balloons and aeroplanes from
`world/fauna.gd`, all with the small kit in `world/shapes.gd`, in the same paint kinds as everything else. `world/wildlife.gd` moves the animals.

To look at one of them:

```bash
godot --path game res://tests/zoo.tscn -- out.png cow dog goat
```

## Building models

Models are generated by Python scripts in `tools/blender/`, so they can be reviewed and changed like code.

```bash
pip install bpy==5.3.1                   # needs Python 3.13
python tools/blender/build.py            # everything
python tools/blender/build.py buildings  # one group: people, buildings, far, props, vehicles, ground, rally
```

To look at the result without playing:

```bash
godot --path game res://tests/studio.tscn -- people out.png        # a row of people
godot --path game res://tests/studio.tscn -- face out.png 20 6     # one face: angle, then which look
godot --path game res://tests/tour.tscn -- out_folder plaza night  # places in the city
```

Hand-made models are just as welcome. Export a `.glb` with one mesh, vertex colours and the paint kinds above, origin at ground level, facing +Z,
1 unit = 1 metre, and put the `.blend` in `art-source/`.
