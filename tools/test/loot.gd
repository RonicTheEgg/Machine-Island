extends Node
# Loot: what containers and zombies drop, crystals (the currency) as items, opened by a client, picked up by
# the client, dropped or kept on death, late joiners.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shot (screenshots). Not part of the game.
const DIR := "res://src/gameplay/interactables/"
const DATA := "res://src/resources/item_definitions/"
const LOOT := "res://src/resources/loot_definitions/"
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
var answer = null
func _ready() -> void:
	if role == "": return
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
func sync() -> ItemSync: return main().get_node("Systems/ItemSync")
func spawner() -> EntitySpawner: return main().get_node("Systems/MultiplayerSpawner")
func P(id = 1) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func me() -> Player: return P(multiplayer.get_unique_id())
func H(n) -> HealthComponent: return HealthComponent.find_in(n)
func registry() -> LootRegistryComponent: return LootRegistryComponent.find_in(P().level_manager.get_level())
func has(p: Player, what: String) -> int:
	var n := 0
	for s in InventoryComponent.find_in(p).slots: if !s.is_empty() and s.item_data.item_name == what: n += s.quantity
	return n
# How many of an item lie in the world, without the level's own test items.
func lying(what: String) -> int:
	var n := 0
	for i in sync().get_items():
		var c := InteractionComponent.find_in(i)
		if c.item_data.item_name == what: n += c.quantity
	return n
func first(what: String) -> RigidBody3D:
	for i in sync().get_items(): if InteractionComponent.find_in(i).item_data.item_name == what: return i
	return null
func clear() -> void:
	for i in sync().get_items().duplicate(): spawner().remove_world_item(i)
# Ids of the containers of a kind.
func containers(kind: String) -> Array:
	var out := []; var f := registry().field; var id := 0
	while f.has_container(id):
		if f.get_data(id).container_name == kind: out.append(id)
		id += 1
	return out
# [how often there were any, the fewest and the most at once]
func rolls(data: LootData, n: int, what := "Crystal") -> Array:
	var some := 0; var least := 99; var most := 0
	for i in n:
		var count := data.roll_items().filter(func(x): return x.item_name == what).size()
		if count > 0: some += 1
		least = mini(least, count); most = maxi(most, count)
	return [float(some) / n, least, most]
func sp() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P()
	var crystal: ItemData = load(DATA + "crystal.tres")
	var barrel := rolls(load(LOOT + "barrel.tres"), 2000); var box := rolls(load(LOOT + "cardboard_box.tres"), 4000)
	ok("a barrel always has 1 to 3 crystals %s" % [barrel], barrel == [1.0, 1, 3])
	ok("a box has 1 in a quarter of them %s" % [box], absf(box[0] - 0.25) < 0.04 and box[1] == 0 and box[2] == 1)
	var small := rolls(load(LOOT + "barrel.tres"), 4000, "Small Health Potion"); var large := rolls(load(LOOT + "barrel.tres"), 4000, "Large Health Potion")
	ok("barrel potions: small 25%%, large 10%% %s %s" % [small, large], absf(small[0] - 0.25) < 0.04 and absf(large[0] - 0.1) < 0.03 and small[2] == 1 and large[2] == 1)
	small = rolls(load(LOOT + "cardboard_box.tres"), 4000, "Small Health Potion"); large = rolls(load(LOOT + "cardboard_box.tres"), 4000, "Large Health Potion")
	ok("box potions: small 8%%, no large %s %s" % [small, large], absf(small[0] - 0.08) < 0.025 and large[0] == 0.0)
	var plain := true
	for i in 500: plain = plain and (load(LOOT + "barrel.tres") as LootData).roll_items().filter(func(x): return x.item_name != "Crystal" and !x.item_name.ends_with("Potion")).size() in [3, 4, 5]
	ok("the normal loot of a barrel stays 3 to 5", plain)
	# A real barrel.
	var barrels := containers("barrel"); ok("barrels and boxes are there (%d, %d)" % [barrels.size(), containers("box").size()], barrels.size() == 30 and containers("box").size() == 80)
	registry().open(barrels[0], 1, spawner()); await w(3.0)
	var out := lying("Crystal")
	ok("an opened barrel drops %d crystals" % out, out >= 1 and out <= 3)
	ok("it opens only once", !registry().open(barrels[0], 1, spawner()) and lying("Crystal") == out)
	clear(); await w(0.5)
	# A rare chest.
	var chests := registry().field.get_chest_ids(); var rare: LootData = load(LOOT + "rare_chest.tres")
	var crystals := rolls(rare, 2000); var potions := rolls(rare, 2000, "Large Health Potion")
	ok("a rare chest has 8 to 15 crystals and 1 or 2 large potions %s %s" % [crystals, potions], crystals == [1.0, 8, 15] and potions == [1.0, 1, 2])
	registry().open(chests[0], 1, spawner()); await w(0.3)
	var stacks := sync().get_items().filter(func(i): return InteractionComponent.find_in(i).item_data == crystal).size()
	ok("%d crystals and %d potions come out, in %d stacks" % [lying("Crystal"), lying("Large Health Potion"), stacks], lying("Crystal") >= 8 and lying("Crystal") <= 15 and lying("Large Health Potion") in [1, 2] and stacks == ceili(lying("Crystal") / 4.0))
	ok("a chest opens only once", !registry().open(chests[0], 1, spawner()))
	clear(); await w(0.5)
	# Zombies.
	var with := 0; var too_many := 0; var meat := 0; var n := 80
	for i in n:
		var z := spawner().spawn_zombie(p.global_position + Vector3(30, 5, 0), i)
		var before := lying("Crystal"); var meat_before := lying("Zombie Meat")
		H(z).apply_damage(1000)
		var got := lying("Crystal") - before
		if got == 1: with += 1
		elif got != 0: too_many += 1
		if lying("Zombie Meat") - meat_before == BodyVariationComponent.find_in(z).drop_count: meat += 1
		H(z).apply_damage(1000)
		if lying("Crystal") - before != got: too_many += 1
		z.queue_free()
		if i % 10 == 9: clear(); await w(0.1)
	ok("zombies drop 1 crystal half of the time (%d of %d)" % [with, n], with > 24 and with < 56 and too_many == 0)
	ok("and still their meat", meat == n)
	clear(); await w(0.5)
	# As an item.
	var o := p.global_position
	for i in 3: sync().spawn_item(DIR + "crystal.tscn", o + Vector3(6 + 0.3 * i, 1.5, 0), Vector3.ZERO, 1)
	await w(4.0)
	ok("three crystals slide into one stack (%d)" % sync().get_items().size(), sync().get_items().size() == 1 and lying("Crystal") == 3)
	var item := first("Crystal")
	var ground: float = p.level_manager.get_level().find_children("*", "Terrain", true, false)[0].get_height(item.global_position.x, item.global_position.z)
	ok("lies on the ground (%.2f m above)" % (item.global_position.y - ground), absf(item.global_position.y - ground) < 0.35)
	var mesh := item.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var material := mesh.get_active_material(0) as StandardMaterial3D
	ok("glows", material.emission_enabled and material.emission_energy_multiplier > 0.0)
	InteractionController.find_in(p)._perform_pickup(item.get_path()); await w(0.3)
	ok("picked up into the inventory", has(p, "Crystal") == 3 and lying("Crystal") == 0)
	ok("no food, tool or durability", crystal.food_data == null and crystal.tool_data == null and crystal.stack_size == 64)
	var inv := InventoryComponent.find_in(p)
	var slot := inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data == crystal)
	inv.select_hotbar_slot(slot); await w(0.3)
	ok("shown in the hand", HeldItemComponent.find_in(p).get_held_item() == crystal)
	InventoryActionsComponent.find_in(p).drop(slot); await w(0.5)
	ok("can be dropped again", has(p, "Crystal") == 2 and lying("Crystal") == 1)
	load("res://src/resources/game_rules.tres").keep_inventory = true
	H(p).apply_damage(500); await w(0.5); ok("kept on death with keep inventory", has(p, "Crystal") == 2)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit(); main().get_node("Systems/ZombieSpawner").set_process(false)
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(6.0)
	var them := P(c); var id: int = containers("barrel")[1]
	await ask(c, "open", [id]); await w(0.5)
	ok("a client too far away can't open a barrel", lying("Crystal") == 0)
	await ask(c, "go", [registry().field.get_container_transform(id).origin + Vector3(2, 1, 0)]); await w(1.5)
	await ask(c, "open", [id]); await w(3.5)
	var out := lying("Crystal")
	ok("a client opens a barrel: %d crystals" % out, out >= 1 and out <= 3)
	var theirs = await ask(c, "lying"); ok("the client sees the same (%s)" % [theirs], theirs == out)
	# On an isolated island: the server has nothing built around it, the client swims there.
	var chest: int = registry().field.get_chest_ids()[0]; clear(); await w(0.5)
	await ask(c, "go", [registry().field.get_container_transform(chest).origin + Vector3(2, 1, 0)]); await w(3.0)
	await ask(c, "open", [chest]); await w(2.5)
	out = lying("Crystal"); theirs = await ask(c, "lying")
	ok("a client opens a rare chest: %d crystals, it sees %s" % [out, theirs], out >= 8 and out <= 15 and theirs == out)
	theirs = await ask(c, "chest", [chest]); ok("the client sees it open", theirs == true)
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	for other in multiplayer.get_peers():
		if other != c: theirs = await ask(other, "lying"); ok("a late joiner too (%s)" % [theirs], theirs == out)
	while lying("Crystal") > 0:
		var left := lying("Crystal"); await ask(c, "pickup"); await w(0.7)
		if lying("Crystal") == left: break
	theirs = await ask(c, "has")
	ok("the client picks them up, both sides agree (%s)" % [theirs], theirs == out and has(them, "Crystal") == out and lying("Crystal") == 0)
	H(them).apply_damage(1000); KnockComponent.find_in(them)._bleed_out(); await w(6.0)
	theirs = await ask(c, "has")
	ok("dropped when it dies (%d lying, %s left)" % [lying("Crystal"), theirs], lying("Crystal") == out and has(them, "Crystal") == 0 and theirs == 0)
	theirs = await ask(c, "lying"); ok("on the client too (%s)" % [theirs], theirs == out)
	await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func ask(id: int, what: String, args := []):
	answer = null; _ask.rpc_id(id, what, args)
	for i in 100:
		if answer != null: return answer
		await w(0.02)
	return answer
@rpc("any_peer") func _ask(what: String, args: Array):
	var reply_value = true
	match what:
		"open": LootComponent.find_in(me())._request(args[0])
		"go": me().global_position = args[0]
		"lying": reply_value = lying("Crystal")
		"chest": reply_value = registry().field.get_lootable(args[0]).is_open
		"has": reply_value = has(me(), "Crystal")
		"pickup": InventorySyncComponent.find_in(me()).request(&"pickup", [first("Crystal").get_path()])
	_reply.rpc_id(1, reply_value)
@rpc("any_peer") func _reply(value): answer = value
func snap(n) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
func shot() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var clock := DayNightComponent.find_for(self); var inv := InventoryComponent.find_in(p)
	var ahead := p.global_basis.z
	for i in 2: sync().spawn_item(DIR + "crystal.tscn", p.global_position + ahead * 2.6 + p.global_basis.x * (0.8 * i - 0.4) + Vector3.UP, Vector3.ZERO, 1 + 11 * i)
	sync().spawn_item(DIR + "stone.tscn", p.global_position + ahead * 3.2 + p.global_basis.x * 1.4 + Vector3.UP, Vector3.ZERO, 1)
	p.get_node("%CameraRoot").rotation.x = 0.55
	inv.add_item(load(DATA + "crystal.tres"), 12)
	inv.select_hotbar_slot(inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data.item_name == "Crystal"))
	await w(3.0); await snap("crystal_day")
	var close := Camera3D.new(); add_child(close); close.fov = 50.0
	var at := first("Crystal").global_position
	close.look_at_from_position(at + p.global_basis.x * 0.4 - ahead * 0.9 + Vector3.UP * 1.3, at + p.global_basis.x * 0.4)
	close.make_current(); await snap("crystal_close")
	p.get_node("%Camera3D").make_current()
	clock.set_time(clock.day_length + clock.night_length * 0.5); await w(2.0); await snap("crystal_night")
	close.make_current(); await snap("crystal_night_close"); p.get_node("%Camera3D").make_current()
	inv.add_item(load(DATA + "stone.tres"), 5); inv.select_hotbar_slot(inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data.item_name == "Stone"))
	clock.set_time(clock.day_length * 0.4); await w(2.0); await snap("stone_in_hand")
	main().get_node("HudLayer/HudRoot/Inventory")._set_inventory_open(true); await w(1.0); await snap("crystal_inventory")
	get_tree().quit()
