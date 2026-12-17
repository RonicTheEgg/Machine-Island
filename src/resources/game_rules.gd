class_name GameRules extends Resource
## Rules the host picks for a session. Every script that uses game_rules.tres
## shares the same copy, so a change counts at once. Only the host's copy
## matters; it is not synced, and nothing is saved to disk.

## Players can hurt each other.
@export var friendly_fire: bool = false
## Players keep their items when they die, instead of dropping them.
@export var keep_inventory: bool = false
