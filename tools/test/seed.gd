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
	for x in range(-760, 761, 40): for z in range(-760, 761, 40): ground.append(snappedf(t.get_height(x, z), 0.001))
	for x in 48: for z in 48: for tr in t.get_tree_transforms(Vector2i(x, z)): trees.append(tr.origin.snappedf(0.01))
	var r := RockFieldComponent.find_in(t); r.has_rock(Vector3i.ZERO)
	for id in r._transforms: rocks.append(r._transforms[id].origin.snappedf(0.01))
	var l := LootFieldComponent.find_in(t); l.has_container(0)
	for id in l._transforms: loot.append(l._transforms[id].origin.snappedf(0.01))
	var g := GraveFieldComponent.find_in(t)
	for i in g.get_grave_count(): graves.append(g.get_grave_transform(i).origin.snappedf(0.01))
	var s := StatueFieldComponent.find_in(t); var statues := s.get_statue_ids().map(func(id): return s.get_statue_transform(id).origin.snappedf(0.01))
	return [hash(ground), hash(trees), hash(rocks), hash(loot), hash(graves), hash(marker().snappedf(0.01)), rocks.size(), loot.size(), graves.size(), hash(t.get_isolated_islands().map(func(i): return i.snappedf(0.01))), hash(statues)]
func use(world_seed: int) -> void:
	WorldSeedComponent.find_in(map()).apply(world_seed)
	SpawnPointComponent.find_in(map())._place()
func pick(text: String) -> int:
	var r := GameRules.new(); r.world_seed = text; return r.pick_seed()
# [islands, chests, statues, fewest graves on one, land that is outside of its circle, chests or statues in the wrong place, shortest and longest way from land to land]
func isles() -> Array:
	var t := terrain(); var l := LootFieldComponent.find_in(t); var g := GraveFieldComponent.find_in(t); var s := StatueFieldComponent.find_in(t)
	var all := t.get_isolated_islands(); var fewest := 99; var out := 0; var wrong := 0; var near := 999.0; var far := 0.0
	var on := func(at: Vector3, i: Vector3) -> bool: return Vector2(at.x - i.x, at.z - i.y).length() <= i.z and t.get_height(at.x, at.z) >= t.get_land_floor()
	for i in all:
		var here := 0
		for k in g.get_grave_count(): if on.call(g.get_grave_transform(k).origin, i): here += 1
		fewest = mini(fewest, here)
		if !l.get_chest_ids().any(func(id): return on.call(l.get_container_transform(id).origin, i)): wrong += 1
		for a in 36:
			var d := Vector2.from_angle(TAU * a / 36.0)
			if t.get_height(i.x + d.x * (i.z + 1), i.y + d.y * (i.z + 1)) > t.sea_level: out += 1
		# The closest dry land of the main island.
		var best := 999.0
		for x in range(-240, 241, 6): for z in range(-240, 241, 6):
			var at := Vector2(i.x + x, i.y + z); var away := at.distance_to(Vector2(i.x, i.y)) - i.z
			if away > 1.0 and away < best and t.get_height(at.x, at.y) > t.sea_level and !all.any(func(o): return at.distance_to(Vector2(o.x, o.y)) <= o.z): best = away
		near = minf(near, best); far = maxf(far, best)
	for id in s.get_statue_ids(): if id > 0 and !on.call(s.get_statue_transform(id).origin, all[id - 1]): wrong += 1
	return [all.size(), l.get_chest_ids().size(), s.get_statue_ids().size(), fewest, out, wrong, near, far]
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
	ok("another seed changes everything", (range(6) + [9, 10]).all(func(i): return first[i] != other[i]))
	ok("the same seed gives the same island again", island() == first)
	var bad := []; var far := 0.0; var fewest := [999, 999, 999]; var least := 1.0
	var spawns := {}; var slowest := 0; var features := true; var widest := 0.0
	var amounts := {}; var isles_ok := []; var ways := [999.0, 0.0]
	for i in 60:
		var s := i if i < 10 else pick("island %d" % i)
		var t0 := Time.get_ticks_msec(); use(s); var c := island(); slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		var at := marker(); var t := terrain(); var ground := t.get_height(at.x, at.z)
		var trees_ok := SpawnPointComponent.find_in(map())._is_clear_of_trees(Vector2(at.x, at.z))
		if ground < t.get_land_floor() or at.y - ground > 0.5 or !trees_ok: bad.append(s)
		far = maxf(far, Vector2(at.x, at.z).length()); spawns[at] = true
		for k in 3: fewest[k] = mini(fewest[k], c[6 + k])
		features = features and t.shape.get_mountains().size() == 2 and t.shape.get_lakes().size() >= 2
		for a in 90: for r in range(480, 768, 8):
			var d := Vector2.from_angle(TAU * a / 90.0) * r
			if t.get_height(d.x, d.y) > t.sea_level: widest = maxf(widest, r)
		var o := isles(); amounts[o[0]] = true; ways = [minf(ways[0], o[6]), maxf(ways[1], o[7])]
		if o[0] < 3 or o[0] > 6 or o[1] < o[0] or o[1] > o[0] * 2 or o[2] != 4 or o[3] < 1 or o[4] > 0 or o[5] > 0: isles_ok.append([s, o])
		var share := reachable(); least = minf(least, share)
		if share < 0.5: say("seed %d: only %.0f%% of the land in reach" % [s, share * 100])
	ok("60 islands: good spawn on each %s, at most %.0f m from the middle" % [bad, far], bad.is_empty() and far < 120 and spawns.size() == 60)
	ok("rocks, containers and graves on each, fewest %s" % [fewest], fewest[0] >= 480 and fewest[1] >= 105 and fewest[2] >= 40)
	ok("two mountains and at least two lakes on each, land up to %.0f m out (the current starts at %.0f)" % [widest, WaterComponent.find_for(self).current_start], features and widest < WaterComponent.find_for(self).current_start)
	ok("3 to 6 isolated islands, each with a chest and graves, 4 statues %s" % [isles_ok], isles_ok.is_empty() and amounts.size() == 4)
	ok("the main island is %.0f to %.0f m away from their circles" % ways, ways[0] > 40.0 and ways[1] < 220.0)
	await far_trees()
	var statues := StatueFieldComponent.find_in(terrain())
	var isle := terrain().get_isolated_islands()[0]; var sea := WaterComponent.find_for(self); var off := Vector3(isle.x, 0, isle.y) * (1.0 + (isle.z + 10.0) / Vector2(isle.x, isle.y).length())
	ok("who swims off an isolated island finds back to it", sea.get_nearest_island(off).distance_to(Vector3(isle.x, 0, isle.y)) < 0.1 and sea.get_nearest_island(Vector3(200, 0, 0)).length() < 0.1)
	ok("the statues stand there", statues.get_statue_ids().all(func(id): return statues.get_statue(id) != null and statues.get_statue(id).global_position.is_equal_approx(statues.get_statue_transform(id).origin)))
	ok("nothing else came with the model", statues.get_statue(0).find_children("*", "Camera3D", true, false).is_empty() and statues.get_statue(0).find_children("*", "Light3D", true, false).is_empty())
	say("least land in reach %.0f%%, slowest island %d ms" % [least * 100, slowest])
	get_tree().quit()
# The ground is one with its collision, and the far trees are exactly where there are no real ones.
func far_trees() -> void:
	use(pick("hello")); await w(8.0)
	var t := terrain(); var far := FarTreesComponent.find_in(t); var worst := 0.0; var body := t.get_node("StaticBody3D")
	for i in 400:
		var at := Vector3(randf_range(-750, 750), 150, randf_range(-750, 750)); var skip: Array[RID] = []; var hit := {}
		while true:
			var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 250, 1); q.exclude = skip; hit = t.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or hit.collider == body: break
			skip.append(hit.rid)
		worst = maxf(worst, absf(hit.position.y - t.get_height(at.x, at.z)) if hit else 99.0)
	ok("the collision is the ground (%.3f m off at most)" % worst, worst < 0.02)
	ok("every far tree is built", far.is_done())
	var wrong := 0; var near := 0; var real := Vector2i(-1, -1)
	for x in 48: for z in 48:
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
	for x in 48: for z in 48:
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
	for s in ["0", "hello"]:
		use(pick(s)); var t := terrain(); var isle := t.get_isolated_islands()[0]; var statues := StatueFieldComponent.find_in(t); var loot := LootFieldComponent.find_in(t); await w(2.0)
		var at := Vector3(isle.x, 0, isle.y); var home := -at.normalized()
		cam.make_current(); cam.global_position = at + home * (isle.z + 60) + Vector3.UP * 25; cam.look_at(at); await w(8.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/isle_%s.png" % s)
		at = statues.get_statue_transform(1).origin; cam.global_position = at + home * 16 + Vector3.UP * 4; cam.look_at(at + Vector3.UP * 4); await w(6.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/statue_%s.png" % s)
		var chest := loot.get_container_transform(loot.get_chest_ids()[0]); cam.global_position = chest * Vector3(1.0, 1.8, 2.6); cam.look_at(chest.origin + Vector3.UP * 0.5); await w(6.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/chest_%s.png" % s)
		loot.get_lootable(loot.get_chest_ids()[0]).show_open(false); await w(1.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/chest_%s_open.png" % s)
	for s in ["0", "hello", "machine", "42"]:
		use(pick(s)); cam.global_position = Vector3(0, 1150, 700); cam.look_at(Vector3.ZERO); cam.make_current(); await w(4.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_above.png" % s)
		cam.global_position = marker() + Vector3(0, 1.7, 0); cam.look_at(marker() + Vector3(10, 1, 0)); await w(6.0)
		get_viewport().get_texture().get_image().save_png(out_dir + "/seed_%s_spawn.png" % s)
	get_tree().quit()
