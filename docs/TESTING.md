# Testing

## Automatic checks

```bash
godot --headless --path game --import
godot --headless --path game res://tests/run_tests.tscn
```

The tests cover the parts where a bug costs a player something: money, ownership, saves, and content files. They also load the city and walk through
it, ride, drive, deliver a parcel and work a shift. GitHub runs them on every pull request.

If you fix a bug in a service, add the test that would have caught it.

For bigger changes, let a clumsy robot play for a while. It presses random buttons, uses everything it finds, and reports errors, falls out of the world and places
where it got stuck:

```bash
godot --headless --path game --fixed-fps 60 res://tests/monkey.tscn -- 12 1   # minutes of play, random seed
```

## By hand, before a pull request that touches gameplay

Ten minutes, in this order:

1. New Game. Watch the opening. Make a character.
2. Walk, sprint and jump round the plaza. Try to get stuck.
3. Buy something you can afford. Try to buy something you cannot. Try to buy it twice.
4. Ride the scooter to the fuel station and refuel. Get off next to a wall.
5. Drive a parked car. Slide it round a corner. Deliver a parcel. Work a shift on Level 12.
6. Wait for night. Wait for rain.
7. Open Jugaad Rally. Finish a level, fail one, skip one.
8. Save, quit, Continue. Outfit, sols, position and time should match.

## Reporting a bug

Use the bug template. The three things that help most are what you did, what you expected, and your graphics card.

## Performance

Press `F3` in game for frame time, draw calls and triangles.

| Profile | Target | On |
|---|---|---|
| Low | 30 fps in the city, 60 fps in the rally | Browser, integrated graphics |
| Medium | 60 fps | GTX 1650, 1080p |
| High and Ultra | 60 fps | RTX 3060 and up |

In a browser the 3D picture also gets sharper or softer by itself, so that slow computers keep up. The rule is in `autoload/settings.gd`.

Report a regression if a change costs more than 1 ms on your machine.
