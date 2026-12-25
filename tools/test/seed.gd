extends Node
# The world seed: text and numbers, the same island for the same seed, a good spawn point on many islands,
# nothing built before Play, the same world on every peer, also for a late joiner.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shot (screenshots). Not part of the game.
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
var rules: GameRules = load("res://src/resources/game_rules.tres")
var answer = null
func _ready() -> void:
	if role == "": return
	rules.world_seed = {"sp": "hello", "shot": "hello", "host": ""}.get(role, "123")
	await get_tree().create_timer(1.0).timeout
	match role:
		"sp": sp()
		"shot": shot()
		"host": host()
		_: client()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func main() -> Node: return get_tree().current_scene
func root() -> Node: return main().get_node("World/EntityRoot")
func starter() -> WorldStarter: return main().get_node("Systems/WorldStarter")
func levels() -> int: return main().get_node("World/LevelRoot").get_child_count()
func map() -> Node: return main().get_node("World/LevelRoot").get_child(0)
func terrain() -> Terrain: return map().get_node("Terrain")
func marker() -> Vector3: return map().get_node("PlayerSpawn").global_position
func me() -> Player: return root().get_node_or_null(str(multiplayer.get_unique_id())) if NetworkHandler.using_multiplayer else root().get_child(0)
# Everything the seed decides, as numbers: ground, trees, rocks, containers, graves, spawn.
func island() -> Array:
	var t := terrain(); var ground := []; var trees := []; var rocks := []; var loot := []; var graves := []
	for x in range(-240, 241, 16): for z in range(-240, 241, 16): ground.append(snappedf(t.get_height(x, z), 0.001))
	for x in 16: for z in 16: for tr in t.get_tree_transforms(Vector2i(x, z)): trees.append(tr.origin.snappedf(0.01))
	var r := RockFieldComponent.find_in(t); r.has_rock(Vector3i.ZERO)
	for id in r._transforms: rocks.append(r._transforms[id].origin.snappedf(0.01))
	var l := LootFieldComponent.find_in(t); l.has_container(0)
	for id in l._transforms: loot.append(l._transforms[id].origin.snappedf(0.01))
	var g := GraveFieldComponent.find_in(t)
	for i in g.get_grave_count(): graves.append(g.get_grave_transform(i).origin.snappedf(0.01))
	return [hash(ground), hash(trees), hash(rocks), hash(loot), hash(graves), hash(marker().snappedf(0.01)), rocks.size(), loot.size(), graves.size()]
func use(world_seed: int) -> void:
	WorldSeedComponent.find_in(map()).apply(world_seed)
	SpawnPointComponent.find_in(map())._place()
func pick(text: String) -> int:
	var r := GameRules.new(); r.world_seed = text; return r.pick_seed()
# Part of the dry land (above the sea) that can be walked to from the spawn.
func reachable() -> float:
	var land := {}; var t := terrain(); var step := 4
	for x in range(-240, 241, step): for z in range(-240, 241, step):
		if t.get_height(x, z) > t.sea_level - 1.0: land[Vector2i(x, z)] = true
	var start := Vector2i(roundi(marker().x / step) * step, roundi(marker().z / step) * step); var queue := [start]; var seen := {start: true}
	while !queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for d in [Vector2i(step, 0), Vector2i(-step, 0), Vector2i(0, step), Vector2i(0, -step)]:
			if land.has(at + d) and !seen.has(at + d): seen[at + d] = true; queue.append(at + d)
	return seen.size() / float(land.size())
func sp() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	ok("numbers stay as they are", pick("0") == 0 and pick(" 42 ") == 42 and pick("2147483647") == GameRules.MAX_SEED)
	var odd := ["-5", "2147483648", "99999999999999999999", "hello", "1.5", "é ü"]
	ok("other text gives a valid seed, always the same", odd.all(func(s): return pick(s) == pick(s) and pick(s) >= 0 and pick(s) <= GameRules.MAX_SEED) and pick("hello") != pick("Hello"))
	ok("empty is random", pick("") != pick("  ") and pick("") >= 0)
	ok("the world uses the typed seed", starter().get_seed() == pick("hello") and terrain().noise.seed == pick("hello"))
	var p := me()
	ok("the player stands at the spawn (%.2f m off)" % p.global_position.distance_to(marker()), p.global_position.distance_to(marker()) < 0.6 and p.is_on_floor())
	var first := island(); use(7); var other := island(); use(pick("hello"))
	ok("another seed changes everything", range(6).all(func(i): return first[i] != other[i]))
	ok("the same seed gives the same island again", island() == first)
	var bad := []; var far := 0.0; var fewest := [999, 999, 999]; var least := 1.0
	var spawns := {}; var slowest := 0
	for i in 60:
		var s := i if i < 10 else pick("island %d" % i)
		var t0 := Time.get_ticks_msec(); use(s); var c := island(); slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		var at := marker(); var t := terrain(); var ground := t.get_surface_height(at.x, at.z)
		var trees_ok := SpawnPointComponent.find_in(map())._is_clear_of_trees(Vector2(at.x, at.z))
		if ground < t.get_land_floor() or at.y - ground > 0.5 or !trees_ok: bad.append(s)
		far = maxf(far, Vector2(at.x, at.z).length()); spawns[at] = true
		for k in 3: fewest[k] = mini(fewest[k], c[6 + k])
		var share := reachable(); least = minf(least, share)
		if share < 0.5: say("seed %d: only %.0f%% of the land in reach" % [s, share * 100])
	ok("60 islands: good spawn on each %s, at most %.0f m from the middle" % [bad, far], bad.is_empty() and far < 120 and spawns.size() == 60)
	ok("rocks, containers and graves on each, fewest %s" % [fewest], fewest[0] >= 240 and fewest[1] >= 50 and fewest[2] >= 10)
	say("least land in reach %.0f%%, slowest island %d ms" % [least * 100, slowest])
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var id: int = multiplayer.get_peers()[0]
	await w(4.0)
	ok("no world and no players before Play", levels() == 0 and root().get_child_count() == 0 and !starter().has_started())
	ok("the client waits too", await ask(id) == [])
	Events.host_play_requested.emit(); Events.host_play_requested.emit()
	await w(6.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var mine := island(); var theirs = await ask(id)
	ok("a random seed (%d), not the client's own" % starter().get_seed(), starter().get_seed() > 0 and theirs[0] == starter().get_seed())
	ok("the client built the same island", theirs[1] == mine)
	ok("each player is there once %s" % [names()], names() == ["1", str(id)] or names() == [str(id), "1"])
	ok("the client stands at the spawn (%.2f m off)" % theirs[2], theirs[2] < 2.5 and theirs[3])
	var y: Player = root().get_node(str(id)); ok("also on the host", y.global_position.distance_to(marker()) < 2.5)
	ok("the menu is gone on both", !main().get_node("HudLayer/HudRoot/MainMenu").visible and theirs[4])
	ok("the same items in the same places", theirs[5] == items())
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	for other in multiplayer.get_peers():
		if other == id: continue
		theirs = await ask(other)
		ok("late joiner: same seed, island and items", theirs[0] == starter().get_seed() and theirs[1] == mine and theirs[5] == items())
		ok("late joiner: at the spawn, menu gone", theirs[2] < 2.5 and theirs[3] and theirs[4] and root().has_node(str(other)))
	await w(1.0); get_tree().quit()
func names() -> Array: return root().get_children().filter(func(n): return n is Player).map(func(n): return str(n.name))
func items() -> Array:
	var out: Array = main().get_node("Systems/ItemSync").get_items().map(func(i): return i.global_position.snappedf(0.1)); out.sort(); return out
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func ask(id: int):
	answer = null; casked.rpc_id(id)
	for i in 600:
		if answer != null: return answer
		await get_tree().process_frame
	return ["no answer", [], 99.0, false, false, []]
@rpc("any_peer") func casked():
	if levels() == 0: reply.rpc_id(1, [] if root().get_child_count() == 0 else ["players without a world"]); return
	reply.rpc_id(1, [starter().get_seed(), island(), me().global_position.distance_to(marker()) if me() else 99.0, me() != null and me().is_on_floor(), !main().get_node("HudLayer/HudRoot/MainMenu").visible, items()])
@rpc("any_peer") func reply(value): answer = value
func shot() -> void:
	await w(6.0)
	main().get_node("HudLayer").visible = false
	var cam := Camera3D.new(); add_child(cam); cam.far = 2000.0
	for s in ["0", "hello", "machine", "42"]:
		use(pick(s)); cam.global_position = Vector3(0, 330, 200); cam.look_at(Vector3.ZERO); cam.make_current(); await w(4.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_above.png" % s)
		cam.global_position = marker() + Vector3(0, 1.7, 0); cam.look_at(marker() + Vector3(10, 1, 0)); await w(6.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_spawn.png" % s)
	get_tree().quit()
