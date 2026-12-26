# Testing

## Automatic checks

```bash
godot --headless --path game --import
godot --headless --path game res://tests/run_tests.tscn
```

The tests cover the parts where a bug costs a player something: money, ownership, saves, and content files. They also load the city and walk through
it. CI runs them on every pull request.

If you fix a bug in a service, add the test that would have caught it.

## By hand, before a pull request that touches gameplay

Ten minutes, in this order:

1. New Game. Watch the opening. Make a character.
2. Walk, sprint and jump round the plaza. Try to get stuck.
3. Buy something you can afford. Try to buy something you cannot. Try to buy it twice.
4. Ride the scooter to the fuel station and refuel. Get off next to a wall.
5. Wait for night. Wait for rain.
6. Save, quit, Continue. Outfit, sols, position and time should match.

## Reporting a bug

Use the bug template. The three things that help most are what you did, what you expected, and your graphics card.

## Performance

Press `F3` in game for frame time, draw calls and triangles.

| Profile | Target | On |
|---|---|---|
| Low | 30 fps | Browser, integrated graphics |
| Medium | 60 fps | GTX 1650, 1080p |
| High and Ultra | 60 fps | RTX 3060 and up |

Report a regression if a change costs more than 1 ms on your machine.
