class_name ZombieSpawnerComponent extends Node
## Brings zombies out of the ground at night, a few at a time, near the players
## and mostly from graves. More come each night, up to a limit; both grow with
## the number of players. Server only. The zombies burrow by themselves after
## sunrise.

@export var entity_spawner: EntitySpawner
@export var level_manager: LevelManager

## Prints what the spawner does to the Output panel.
@export var debug_log: bool = false

@export_group("Count")
## Zombies out at once on the first night, for each player.
@export_range(0, 100) var first_night: int = 6
## More each night after that, for each player.
@export_range(0, 100) var per_night: int = 3
## Most at once, for each player.
@export_range(0, 100) var per_player_cap: int = 15
## Most at once in total, for the relay's bandwidth.
@export_range(0, 500) var total_cap: int = 60

@export_group("Timing")
## A night's zombies are all out by this part of the night.
@export_range(0.05, 1.0, 0.05) var spread: float = 0.4
## Wait after sunset before the first one, in seconds.
@export var first_delay: Vector2 = Vector2(3.0, 10.0)

@export_group("Place")
## Distance from a player, in metres.
@export_range(0.0, 200.0, 1.0, "suffix:m") var min_distance: float = 10.0
@export_range(0.0, 200.0, 1.0, "suffix:m") var max_distance: float = 30.0
## Part of the zombies that come out of a grave, when one is in range.
@export_range(0.0, 1.0, 0.05) var grave_share: float = 0.75

var _clock: DayNightComponent = null
var _night: int = 0
var _spawn_left: float = 0.0
var _report_left: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	print("ZombieSpawner: ready, multiplayer %s, server %s" % [NetworkHandler.using_multiplayer, multiplayer.is_server()])
	set_process(false)
	if !entity_spawner or !level_manager:
		push_error("zombie spawner component is missing a reference")
		return
	_rng.randomize()
	level_manager.level_unloading.connect(_remove_all)
	set_process(true)

func _process(delta: float) -> void:
	# The host's connection may not be up yet when the scene loads, so this is
	# checked every frame and not in _ready.
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	if debug_log:
		_report_left -= delta
		if _report_left <= 0.0:
			_report_left = 5.0
			print("ZombieSpawner: running, clock %s, night %s, players %d" % [_clock, _clock.is_night() if _clock else "-", _get_players().size()])
	if !_watch_clock() or !_clock.is_night():
		return
	_spawn_left -= delta
	if _spawn_left > 0.0:
		return
	var players := _get_players()
	var wanted := get_wanted_count(players.size(), _night)
	if count_zombies() >= wanted:
		_spawn_left = 2.0
		return
	if debug_log:
		print("ZombieSpawner: night %d, %d players, %d wanted, %d out" % [_night, players.size(), wanted, count_zombies()])
	_spawn_left = _clock.night_length * spread / maxi(wanted, 1) * _rng.randf_range(0.6, 1.4)
	_spawn_near(players[_rng.randi() % players.size()], players)

static func find_in(node: Node) -> ZombieSpawnerComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ZombieSpawnerComponent:
			return child as ZombieSpawnerComponent
	return null

## Every peer. How many zombies should be out at once on a night (1 is the first)
## with this many players.
func get_wanted_count(players: int, night: int) -> int:
	if players <= 0:
		return 0
	var each := mini(first_night + per_night * maxi(night - 1, 0), per_player_cap)
	return mini(each * players, total_cap)

## Server. Zombies that are out and alive.
func count_zombies() -> int:
	var count := 0
	for node: Node in entity_spawner.get_entity_root().get_children():
		var zombie := node as Zombie
		if zombie and !zombie.is_dead and !zombie.is_queued_for_deletion():
			count += 1
	return count

## Server. Brings one zombie out near player, unless no spot is found. Returns it.
func spawn_near(player: Player) -> Zombie:
	return _spawn_near(player, _get_players())

func _spawn_near(player: Player, players: Array[Player]) -> Zombie:
	var graves := GraveFieldComponent.find_for(self)
	if graves == null:
		print("ZombieSpawner: no GraveFieldComponent found")
		return null
	for attempt: int in 5:
		var spot := graves.find_spawn_spot(player.global_position, min_distance, max_distance, grave_share, _rng)
		if spot.is_finite() and _is_away_from(spot, players):
			var zombie := entity_spawner.spawn_zombie(spot, _rng.randi())
			if debug_log:
				print("ZombieSpawner: spawned %s at %s" % [zombie, spot])
			return zombie
		if debug_log:
			print("ZombieSpawner: attempt %d found no spot (%s)" % [attempt, spot])
	return null

# Not too close to any player, not only the one it came for.
func _is_away_from(spot: Vector3, players: Array[Player]) -> bool:
	for player: Player in players:
		if player.global_position.distance_to(spot) < min_distance:
			return false
	return true

func _get_players() -> Array[Player]:
	var players: Array[Player] = []
	for node: Node in entity_spawner.get_entity_root().get_children():
		var player := node as Player
		if player and !player.is_dead:
			players.append(player)
	return players

# Finds the level's clock once. True while there is one.
func _watch_clock() -> bool:
	if is_instance_valid(_clock):
		return true
	_clock = DayNightComponent.find_for(self)
	if _clock == null:
		return false
	_clock.phase_changed.connect(_on_phase_changed)
	_on_phase_changed(_clock.get_day(), _clock.is_night())
	return true

func _on_phase_changed(day: int, is_night: bool) -> void:
	if debug_log:
		print("ZombieSpawner: phase changed, day %d, night %s" % [day, is_night])
	if is_night:
		_night = day
		_spawn_left = _rng.randf_range(first_delay.x, first_delay.y)

func _remove_all() -> void:
	for node: Node in entity_spawner.get_entity_root().get_children():
		if node is Zombie:
			node.queue_free()
