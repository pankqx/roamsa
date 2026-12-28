# Game design

## The loop

**Minute:** move, notice something, touch it. Movement alone must feel good.
**Session:** earn or find some coins, spend them on expressing yourself, see the city at a new hour.
**Week:** know people by name, own things, change the city a little.

## Pillars and what they mean in practice

| Pillar | Do | Avoid |
|---|---|---|
| Flow | Generous jump buffer and coyote time, no stop-start animation | Long pick-up animations, input lock |
| Discovery | Put something to notice every 15 metres | Map icons that replace looking |
| Expression | Every outfit colour-coordinates, preview before buying | Stats on clothes |
| Life | Citizens go somewhere for a reason | Crowds that spin in place |

## Movement

| Value | Target |
|---|---|
| Walk / run / sprint | 1.9 / 4.6 / 7.4 m/s |
| Jump height | about 1.25 m, higher while held |
| Coyote time / jump buffer | 0.12 s / 0.14 s |
| Ground acceleration | reaches run speed in about 0.2 s |

All of it lives in `game/data/balance.json`.

## Time and weather

One in-game day lasts 24 real minutes by default. There are no evenings: full daylight until 16:00, then night from 21:00, and nights can be switched off. Weather moves between clear, cloudy and rain. Rain wets the streets, opens umbrellas
later in the roadmap, and never stops the player doing anything.

## Work

| Job | Where | Pays |
|---|---|---|
| Parcels | Any red postbox | ◎40 plus distance, and a ◎30 tip if quick |
| Permit desk | Zenith House, Level 12, 8:00 to 16:00, twice a day | ◎12 for each right stamp, ◎40 more for a perfect shift |

A job is something you do, never a bar that fills. The permit desk takes under a minute: a rule, fourteen building permits, approve or send back, and the
rule changes halfway.

## Jugaad Rally

Short physics levels with two pedals, from the menu or the gate on the promenade. A try takes ten to thirty seconds, a mistake costs one second, and after eight tries you may skip. The
first finish of a level pays ◎40. It is the part of ROAMSA for a phone and a five-minute break. See [RALLY.md](RALLY.md).

## Money

The currency is the **sol** (◎). A new player starts with ◎1,200.

- Every change to a balance goes through one service, `Ledger`, which checks it and writes a record. UI can ask, never set.
- Buying is all-or-nothing: the item and the charge happen together, or neither does.
- That boundary is where a multiplayer server will sit later, so nothing on the client side may bypass it.

Design intent: clothes are cheap and frequent, fuel is a small rhythm, homes are goals. No loot boxes. No real-money purchase of sols.

## Citizens

Citizens run on schedules and simple states, with no language-model calls. A citizen has a name, a job, a look, a day and a few lines.
They look at you when you come near, wave back, and move aside when you run at them. See `game/data/citizens.json`.

## Vehicles

The player owns a scooter, and can borrow any parked car. Both are arcade, not simulation: forgiving steering, visible lean, a handbrake that lets a car
slide. They use fuel, show it, and crawl when it runs out instead of stranding the player. Every vehicle has a radio with three stations.

## Open-world feel

What the big open-world games get right is that the city does not wait for you. We take that feeling and leave the crime out.

- The game opens as a film, then the camera falls from space to your door.
- A map in the corner turns with you. Places stick to its edge.
- Traffic stops for people. People step aside, smile, wave back, dance in the market at night.
- Anything that looks usable should be usable.

## Accessibility

- Camera sensitivity and invert Y. Remappable input is planned.
- Camera shake and field-of-view kick can be turned off.
- Meaning is never carried by colour alone.
- Text is at least 18 px at 1080p and passes 4.5:1 contrast.
