class_name GameRules extends Resource
## Rules the host picks for a session. Every script that uses game_rules.tres
## shares the same copy, so a change counts at once. Only the host's copy
## matters; it is not synced, and nothing is saved to disk.

## Highest world seed. Noise and hashes only take 32 bits.
const MAX_SEED: int = 0x7fffffff

## Decides the whole island. A number or any text; empty picks a random one.
@export var world_seed: String = ""
## Players can hurt each other.
@export var friendly_fire: bool = false
## Players keep their items when they die, instead of dropping them.
@export var keep_inventory: bool = false

## Server and singleplayer. The seed for a new world, from 0 to MAX_SEED. The same
## text always gives the same seed.
func pick_seed() -> int:
	var text := world_seed.strip_edges()
	if text.is_empty():
		return randi() & MAX_SEED
	# Ten digits hold every seed. Longer numbers count as text.
	if text.length() <= 10 and text.is_valid_int():
		var number := text.to_int()
		if number >= 0 and number <= MAX_SEED:
			return number
	return text.hash() & MAX_SEED
