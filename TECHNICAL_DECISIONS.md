# Technical decisions

Choices that are expensive to undo, newest last. To change one, open a pull request that adds a new entry.

## 1. Godot 4.8 instead of Unreal Engine 5

*26 December 2026 · Accepted*

**Context.** The first brief chose Unreal Engine 5. Then the project was opened to contributors, on all kinds of computers.

| | Unreal Engine 5 | Godot 4.8 |
|---|---|---|
| Recommended machine | 32 GB RAM, 8 GB graphics memory ([Epic](https://dev.epicgames.com/documentation/unreal-engine/linux-development-quickstart-for-unreal-engine)) | Runs on the 16 GB, GTX 1650 reference laptop |
| Getting started | Large install, Epic account | About 70 MB, no account |
| Scenes in Git | Binary, cannot be merged | Text, can be reviewed and merged |
| Licence | Proprietary EULA with royalties | MIT |
| Photoreal rendering | Far ahead | Limited |
| Browser build | No | Yes |

**Decision.** Godot. ROAMSA is stylised, so Unreal's biggest advantage matters least here, while its costs land on exactly the people we want to welcome.

**Cost.** No Nanite, Lumen or MetaHuman. A very large streaming world will need our own work.

## 2. The Compatibility renderer everywhere

*26 December 2026 · Accepted*

One renderer (OpenGL 3 / WebGL 2) for desktop, mobile and browser means one look to test. We give up screen-space effects and real-time global
illumination, and replace them with baked occlusion and painted gradients, which suit the style anyway. If desktop needs Forward+ later, the shaders are
small enough to port.

## 3. One world material, painted in vertex colours

*26 December 2026 · Accepted*

Textures are the usual way to add detail, but they cost memory, need UV skills and make style drift. All world geometry shares one shader, with colour in the
vertices and behaviour in `UV.x`. The city draws in few calls and new models match automatically. The cost is that fine patterns must be real geometry.

## 4. A planet by shader, not by physics

*26 December 2026 · Accepted*

Real spherical gravity would complicate every system. We keep a flat simulation and wrap the picture onto a sphere around the player. The cost is that every
shader must include the wrap, and things far away are drawn in a different place from where physics has them.

## 5. Models are built by scripts

*26 December 2026 · Accepted*

Blender runs as a Python module, so models can be reviewed, recoloured and rebuilt without opening Blender. Built `.glb` files are committed so that nobody else
needs the tools. Hand-made models are welcome beside them.

## 6. Content is JSON

*26 December 2026 · Accepted*

Godot resources are nicer in the editor. JSON can be edited on the GitHub website by someone who has never opened a game engine, and that is a contributor we
want. `tests/` checks every reference.

## 7. No backend yet

*26 December 2026 · Accepted*

M1 is single player and offline. All money and ownership changes already go through services that validate, so a server can take their place in M4.

## 8. All rights reserved

*28 December 2026 · Accepted, replaces "MIT for code, CC BY 4.0 for art" of 26 December*

The owner does not want anyone else to use the game or its parts. The source stays public so that people can read it and contribute, under the terms in
[LICENSE](LICENSE). Contributors keep their copyright and give the project a permanent licence. The costs: ROAMSA is no longer open source in the usual meaning of the
words, some people will not contribute on these terms, and copies taken while the old licences applied keep them.

## 9. A painted film, not a toy box

*27 December 2026 · Accepted, replaces the first art direction*

The first version had round toy-like people and soft shading. It was cheerful and looked like many other games. The project owner asked for something of its own, in
the spirit of hand-drawn Indian animation and painted posters. People became adults, light became flat washes with hard edges, shade became violet, and every shape got an
ink line.

Outlines come from the depth picture instead of a second copy of every mesh, so they cost one full-screen pass whatever is in view. The cost is that a camera without
`Ink.on(camera)` looks unfinished, and that thin things far away can shimmer.

## 10. Passers-by are moved, not simulated

*27 December 2026 · Accepted*

Simulating a whole city would need hundreds of people to make a street look lived in. Named citizens are always where their day says. Everyone else is brought, out of sight,
to where the player is. The cost is that you cannot follow a passer-by home.

## 11. No evenings

*28 December 2026 · Accepted*

The clock goes from 16:00 in full daylight to 21:00 at night, and the sky changes in seven seconds without a sunset. The owner does not like evenings, and it also gives the
game a clean look nobody else has: a bright day or a starry night, nothing in between. Nights can be switched off. A test keeps the daytime sky blue.
