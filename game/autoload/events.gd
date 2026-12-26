extends Node
## Signals that features use to talk without knowing each other. Nothing else lives here.

@warning_ignore_start("unused_signal")
signal sols_changed(balance: int)
signal transaction_made(entry: Dictionary)
signal item_purchased(item_id: String)
signal outfit_changed(look: Dictionary)
signal hour_passed(hour: int)
signal weather_changed(state: String)
signal prompt_changed(text: String)
signal toast_requested(text: String, kind: String)
signal dialogue_requested(speaker: String, job: String, line: String)
signal shop_opened(shop_id: String)
signal wardrobe_opened
signal elevator_opened(stops: Array)
signal vehicle_entered(vehicle: Node3D)
signal vehicle_left(vehicle: Node3D)
signal station_changed(station: String, line: String)
signal place_entered(place_name: String)
signal quality_changed(profile: String)
signal game_started
signal game_saved
@warning_ignore_restore("unused_signal")
