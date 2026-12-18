class_name DeathComponent extends Node
## Keeps track of whether the player is dead and tells every peer.
## Server: the only one that starts and ends a death.
## Every other peer: follows the server.

## Every peer. Emitted once per death. drops_items is the host's rule at that
## moment; only the owning peer needs it.
signal died(drops_items: bool)
## Every peer. Emitted when the player is alive again.
signal respawned

# How long the owning peer waits for the death after its health reached 0.
const MISSED_DEATH_TIME: float = 2.0

@export var parent: Player
@export var health: HealthComponent
@export var rules: GameRules
## Optional. In multiplayer, 0 health knocks the player down first and the death
## comes when it bleeds out.
@export var knock: KnockComponent

# Server. Kept for peers that ask later.
var _drops_items: bool = false
# Server. Set during kill().
var _skips_knock: bool = false

func _ready() -> void:
	if !parent or !health or !rules:
		push_error("death component is missing a reference")
		return
	health.died.connect(_on_health_died)
	if knock:
		knock.bled_out.connect(_die)
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		request_state.rpc_id(1)
		if parent.is_local:
			health.health_changed.connect(_on_health_changed)

static func find_in(node: Node) -> DeathComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DeathComponent:
			return child as DeathComponent
	return null

## Server and singleplayer. Ends the death with full health.
func revive() -> void:
	if !parent.is_dead:
		return
	health.restore()
	_show_respawn()
	if NetworkHandler.using_multiplayer:
		_receive_respawn.rpc()

## Server and singleplayer. Kills at once, without a knock first.
func kill(kind: HealthComponent.DamageKind = HealthComponent.DamageKind.HIT) -> void:
	_skips_knock = true
	health.apply_damage(health.health, kind)
	_skips_knock = false

# Server and singleplayer.
func _on_health_died() -> void:
	if !_skips_knock and knock and knock.try_knock():
		return
	_die()

# Server and singleplayer.
func _die() -> void:
	_drops_items = !rules.keep_inventory
	_show_death(_drops_items)
	if NetworkHandler.using_multiplayer:
		_receive_death.rpc(_drops_items)

func _show_death(drops_items: bool) -> void:
	if parent.is_dead:
		return
	parent.is_dead = true
	# First, because closing the inventory puts the stack on the cursor back.
	if parent.is_local:
		Events.local_player_died.emit()
	died.emit(drops_items)

func _show_respawn() -> void:
	if !parent.is_dead:
		return
	parent.is_dead = false
	respawned.emit()
	if parent.is_local:
		Events.local_player_respawned.emit()

# Owning client. The relay can lose a packet, and without its death the player
# would be stuck at 0 health.
func _on_health_changed(current: int, _maximum: int) -> void:
	if current > 0 or parent.is_knocked:
		return
	await get_tree().create_timer(MISSED_DEATH_TIME).timeout
	if health.health == 0 and !parent.is_dead and !parent.is_knocked:
		request_state.rpc_id(1)

## Server. Tells the asking peer if this player is dead. For late joiners and
## after lost packets.
@rpc("any_peer", "call_remote", "reliable")
func request_state() -> void:
	if !multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if parent.is_dead:
		_receive_death.rpc_id(sender_id, _drops_items)
	else:
		_receive_respawn.rpc_id(sender_id)

# Other peers. any_peer, because a player's nodes belong to its owner.
@rpc("any_peer", "call_remote", "reliable")
func _receive_death(drops_items: bool) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_death(drops_items)

@rpc("any_peer", "call_remote", "reliable")
func _receive_respawn() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_respawn()
