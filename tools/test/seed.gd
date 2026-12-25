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
	for x in range(-600, 601, 40): for z in range(-600, 601, 40): ground.append(snappedf(t.get_height(x, z), 0.001))
	for x in 40: for z in 40: for tr in t.get_tree_transforms(Vector2i(x, z)): trees.append(tr.origin.snappedf(0.01))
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
	var land := {}; var t := terrain(); var step := 8
	for x in range(-600, 601, step): for z in range(-600, 601, step):
		if t.get_height(x, z) > t.sea_level - 1.0 and t.get_normal(x, z).y > 0.6: land[Vector2i(x, z)] = true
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
	ok("the world uses the typed seed", starter().get_seed() == pick("hello") and terrain().shape.island_seed == pick("hello"))
	var p := me()
	ok("the player stands at the spawn (%.2f m off)" % p.global_position.distance_to(marker()), p.global_position.distance_to(marker()) < 0.6 and p.is_on_floor())
	var first := island(); use(7); var other := island(); use(pick("hello"))
	ok("another seed changes everything", range(6).all(func(i): return first[i] != other[i]))
	ok("the same seed gives the same island again", island() == first)
	var bad := []; var far := 0.0; var fewest := [999, 999, 999]; var least := 1.0
	var spawns := {}; var slowest := 0; var features := true; var widest := 0.0
	for i in 60:
		var s := i if i < 10 else pick("island %d" % i)
		var t0 := Time.get_ticks_msec(); use(s); var c := island(); slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		var at := marker(); var t := terrain(); var ground := t.get_height(at.x, at.z)
		var trees_ok := SpawnPointComponent.find_in(map())._is_clear_of_trees(Vector2(at.x, at.z))
		if ground < t.get_land_floor() or at.y - ground > 0.5 or !trees_ok: bad.append(s)
		far = maxf(far, Vector2(at.x, at.z).length()); spawns[at] = true
		for k in 3: fewest[k] = mini(fewest[k], c[6 + k])
		features = features and t.shape.get_mountains().size() == 2 and t.shape.get_lakes().size() >= 2
		for a in 90: for r in range(480, 640, 8):
			var d := Vector2.from_angle(TAU * a / 90.0) * r
			if t.get_height(d.x, d.y) > t.sea_level: widest = maxf(widest, r)
		var share := reachable(); least = minf(least, share)
		if share < 0.5: say("seed %d: only %.0f%% of the land in reach" % [s, share * 100])
	ok("60 islands: good spawn on each %s, at most %.0f m from the middle" % [bad, far], bad.is_empty() and far < 120 and spawns.size() == 60)
	ok("rocks, containers and graves on each, fewest %s" % [fewest], fewest[0] >= 480 and fewest[1] >= 105 and fewest[2] >= 40)
	ok("two mountains and at least two lakes on each, land up to %.0f m out (the current starts at %.0f)" % [widest, WaterComponent.find_for(self).current_start], features and widest < WaterComponent.find_for(self).current_start)
	await far_trees()
	say("least land in reach %.0f%%, slowest island %d ms" % [least * 100, slowest])
	get_tree().quit()
# The ground is one with its collision, and the far trees are exactly where there are no real ones.
func far_trees() -> void:
	use(pick("hello")); await w(8.0)
	var t := terrain(); var far := FarTreesComponent.find_in(t); var worst := 0.0; var body := t.get_node("StaticBody3D")
	for i in 400:
		var at := Vector3(randf_range(-600, 600), 150, randf_range(-600, 600)); var skip: Array[RID] = []; var hit := {}
		while true:
			var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 250, 1); q.exclude = skip; hit = t.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or hit.collider == body: break
			skip.append(hit.rid)
		worst = maxf(worst, absf(hit.position.y - t.get_height(at.x, at.z)) if hit else 99.0)
	ok("the collision is the ground (%.3f m off at most)" % worst, worst < 0.02)
	ok("every far tree is built", far.is_done())
	var wrong := 0; var near := 0; var real := Vector2i(-1, -1)
	for x in 40: for z in 40:
		var cell := Vector2i(x, z)
		if t.get_tree_transforms(cell).is_empty(): continue
		if t.has_tree_chunk(cell): near += 1; real = cell
		if !far._chunks.has(cell) or far._chunks[cell].visible == t.has_tree_chunk(cell): wrong += 1
	ok("each cell shows either real or far trees (%d real, %d wrong)" % [near, wrong], near > 10 and wrong == 0)
	t.remove_tree(Vector3i(real.x, real.y, 0))
	t.tree_view_distance = 60.0; await w(1.0); t.tree_view_distance = 160.0; await w(5.0)
	ok("a cut tree stays a stump when its chunk comes back", t.get_tree_node(Vector3i(real.x, real.y, 0)) == null)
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
	# The host builds what is solid around a client that is far away from it.
	var t := terrain(); var lone := Vector2i(-1, -1)
	for x in 40: for z in 40:
		var c := t.chunk_center(Vector2i(x, z), 32.0)
		if c.distance_to(Vector2(marker().x, marker().z)) > 300.0 and t.get_tree_transforms(Vector2i(x, z)).size() > 2: lone = Vector2i(x, z)
	var spot := t.get_tree_transform(Vector3i(lone.x, lone.y, 0)).origin + Vector3(2, 2, 0)
	ok("no trees there yet on the host", !t.has_tree_chunk(lone))
	go.rpc_id(id, spot); await w(5.0)
	ok("the host has solid trees around a client %.0f m away" % spot.distance_to(marker()), y.global_position.distance_to(spot) < 6.0 and t.get_tree_node(Vector3i(lone.x, lone.y, 0)) != null)
	ok("but only a few (%d chunks)" % t.get_node("TreeChunks").get_child_count(), t.get_node("TreeChunks").get_child_count() < 110)
	go.rpc_id(id, marker() + Vector3(0, 1, 0)); await w(3.0)
	ok("and drops them when it leaves", !t.has_tree_chunk(lone))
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
@rpc("any_peer") func go(at: Vector3): me().global_position = at; me().velocity = Vector3.ZERO
@rpc("any_peer") func reply(value): answer = value
func shot() -> void:
	await w(6.0)
	main().get_node("HudLayer").visible = false
	var cam := Camera3D.new(); add_child(cam); cam.far = 2000.0
	# Only a renderer keeps the transforms of a MultiMesh, so this can't be checked headless.
	var far := FarTreesComponent.find_in(terrain()); while !far.is_done(): await get_tree().process_frame
	for cell in far._chunks:
		if !far._chunks[cell].visible: continue
		terrain().remove_tree(Vector3i(cell.x, cell.y, 0))
		ok("a cut tree is gone from the far trees too", far._chunks[cell].multimesh.get_instance_transform(0).basis.get_scale().length() < 0.01)
		break
	for s in ["0", "hello", "machine", "42"]:
		use(pick(s)); cam.global_position = Vector3(0, 620, 520); cam.look_at(Vector3.ZERO); cam.make_current(); await w(4.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_above.png" % s)
		cam.global_position = marker() + Vector3(0, 1.7, 0); cam.look_at(marker() + Vector3(10, 1, 0)); await w(6.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_spawn.png" % s)
	get_tree().quit()
