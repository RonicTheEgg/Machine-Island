class_name Player extends CharacterBody3D
## Player entity root. Holds state its components share and wires the local
## player to the world. Runs on every peer; only the local player (is_local)
## places itself, asks for removed items and announces itself to the HUD.

var is_local : bool = false
var is_inventory_open : bool = false
## The local player types in the chat, so its keys are letters.
var is_typing : bool = false
## Set on every peer by DeathComponent. Components ignore input while it is true.
var is_dead : bool = false
## Set on every peer by KnockComponent: down at 0 health, or still getting up.
## Stays true through a death that follows, until the respawn.
var is_knocked : bool = false
## Set on every peer by CarryComponent while this player carries a knocked one.
var is_carrying : bool = false
## Set on every peer by ReviveComponent while this player kneels to revive one.
var is_reviving : bool = false
## Set on every peer by SwimComponent while the water carries this player, also
## while it is knocked or dead.
var is_swimming : bool = false
## Set on every peer by BlockComponent while the guard is up.
var is_blocking : bool = false
## Set on every peer by BlockComponent for a moment after the guard broke.
var is_staggered : bool = false
## Set on every peer by RideComponent while this player has a spot on a raft.
var is_riding : bool = false
## Set by BuildComponent on the local player while it chooses where to build.
var is_placing : bool = false
## Set on every peer by GodModeComponent: flies, can't be hurt and isn't noticed.
var is_god : bool = false
## Set by whoever spawns the player (EntitySpawner in multiplayer, LevelManager
## in singleplayer) before it enters the tree.
var level_manager : LevelManager = null
## Set by whoever spawns the player, like level_manager. Components use it to
## spawn and remove world items.
var entity_spawner : EntitySpawner = null
## Set on every peer by EntitySpawner before it enters the tree: which spot around
## the level spawn is this player's. The server picks it; always 0 in singleplayer.
var spawn_spot : int = 0

func _enter_tree() -> void:
	if !NetworkHandler.using_multiplayer:
		is_local = true
		return
	set_multiplayer_authority(name.to_int())
	is_local = is_multiplayer_authority()

func _ready() -> void:
	if !is_local:
		return
	if level_manager == null or entity_spawner == null:
		push_error("player spawned without level_manager or entity_spawner")
	Events.inventory_toggled.connect(_on_inventory_toggled)
	Events.chat_toggled.connect(_on_chat_toggled)
	# Deferred so HUD scenes later in the tree are ready to receive it.
	Events.local_player_ready.emit.call_deferred(self)
	if NetworkHandler.using_multiplayer:
		_place_at_spawn_when_ready()

## Every peer. False while dead, knocked, carrying someone, reviving or on a raft,
## when the player can't pick things up or use what stands around.
func has_free_hands() -> bool:
	return !_has_busy_hands() and !is_riding

## Every peer. Swimming leaves the hands free to pick things up, but not to
## swing or hold the selected item. On a raft it is the other way around.
func can_use_tools() -> bool:
	return !_has_busy_hands() and !is_swimming

## Every peer. The hands can use tools and aren't busy blocking, building or
## shaken from a broken guard.
func can_swing() -> bool:
	return can_use_tools() and !is_blocking and !is_staggered and !is_placing

func _has_busy_hands() -> bool:
	return is_dead or is_knocked or is_carrying or is_reviving

func _place_at_spawn_when_ready() -> void:
	if level_manager == null:
		return
	if !level_manager.has_level():
		await level_manager.level_loaded
	level_manager.place_player_at_level_spawn(self)
	if !multiplayer.is_server() and entity_spawner != null:
		entity_spawner.item_sync.request_state()

func _on_inventory_toggled(is_open : bool) -> void:
	is_inventory_open = is_open

func _on_chat_toggled(is_open : bool) -> void:
	is_typing = is_open
