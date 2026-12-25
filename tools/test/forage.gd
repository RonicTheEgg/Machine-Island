extends Node
# Wild plants, seeds, mushrooms and their effects, bushes that slow, the health bar's trail.
const DATA := "res://src/resources/item_definitions/"
const FX := "res://src/resources/effect_definitions/mushroom_%s.tres"
const LOOT := "res://src/resources/loot_definitions/"
const NAMES := ["Berries", "??? Mushroom", "Carrot", "Beet", "Wheat", "Apples", "Bamboo"]
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT")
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
func E(n) -> StatusEffectComponent: return StatusEffectComponent.find_in(n)
func fx(n) -> StatusEffectData: return load(FX % n)
func registry() -> ForageRegistryComponent: return ForageRegistryComponent.find_in(P().level_manager.get_level())
func field() -> ForageFieldComponent: return ForageFieldComponent.find_for(self)
func hud(n) -> Node: return main().get_node("HudLayer/HudRoot/" + n)
func has(p: Player, what: String) -> int:
	var n := 0
	for s in InventoryComponent.find_in(p).slots: if !s.is_empty() and s.item_data.item_name == what: n += s.quantity
	return n
func lying(what: String) -> int:
	var n := 0
	for i in sync().get_items():
		var c := InteractionComponent.find_in(i)
		if c.item_data.item_name == what: n += c.quantity
	return n
func hold(action: String, pressed: bool) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = pressed; Input.parse_input_event(e)
func of_kind(k: int) -> Array: return field().get_plant_ids().filter(func(i): return i / 1000 == k)
func at(id: int) -> Vector3: return field().get_plant_transform(id).origin
# Stands next to a plant and looks at the middle of it.
func face(p: Player, id: int, away := 2.4, up := 0.5) -> void:
	p.global_position = at(id) + Vector3(0, 0.3, -away); p.velocity = Vector3.ZERO; p.rotation.y = 0.0
	await w(1.2)
	var cam: Node3D = p.get_node("%CameraRoot"); var to := at(id) + Vector3.UP * up - cam.global_position
	cam.rotation.x = atan2(-to.y, Vector2(to.x, to.z).length()); p.rotation.y = atan2(to.x, to.z)
	await w(0.4)
func speed_of(p: Player, t := 0.6) -> float:
	hold("move_forward", true); await w(0.25)
	var a := p.global_position; var t0 := Time.get_ticks_msec(); await w(t)
	var b := p.global_position; hold("move_forward", false)
	return Vector2(b.x - a.x, b.z - a.z).length() / ((Time.get_ticks_msec() - t0) / 1000.0)
func sp() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var inv := InventoryComponent.find_in(p); var f := field(); var clock := DayNightComponent.find_for(self); var home := p.global_position
	# Placing.
	var counts := []; for k in 7: counts.append(of_kind(k).size())
	ok("every kind grows %s" % [counts], range(7).all(func(k): return counts[k] >= f.plants[k].count * 0.9))
	var t: Terrain = f.terrain; var bad := 0
	for id in f.get_plant_ids():
		var o := t.to_local(at(id)); var beach := t.get_height(o.x, o.z) < t.get_land_floor()
		if beach != (id / 1000 == 6) or t.get_height(o.x, o.z) < t.sea_level + 0.5 or absf(o.y - t.get_height(o.x, o.z)) > 0.1: bad += 1
	ok("bamboo on the beach, the rest above it (%d wrong)" % bad, bad == 0)
	var before := {}; for id in f.get_plant_ids(): before[id] = at(id)
	f.rebuild(); var t0 := Time.get_ticks_msec(); f.get_plant_ids(); var took := Time.get_ticks_msec() - t0
	ok("the same plants again, placed in %d ms" % took, before.size() == f.get_plant_ids().size() and before.keys().all(func(i): return before[i] == at(i)))
	var fewest := 1.0
	for s in [1, 7, 99, 1234, 777777]:
		f.forage_seed = s; t.tree_seed = s
		for k in 7: fewest = minf(fewest, of_kind(k).size() / float(f.plants[k].count))
	f.forage_seed = 0; t.tree_seed = 0
	ok("other seeds have room too (%.2f)" % fewest, fewest > 0.7)
	await w(1.0)
	# Picking with the key.
	var bush: int = of_kind(0)[3]
	await face(p, bush, 2.4, 0.9)
	var forage := ForageComponent.find_in(p)
	ok("looks at the bush (%s)" % [forage.target.data.plant_name if forage.target else "nothing"], forage.target != null and forage.target.id == bush)
	ok("prompt (%s)" % p.get_node("GUI/Reticle").prompt_label.text, p.get_node("GUI/Reticle").prompt_label.text == "Pick Berries")
	hold("interact", true); await w(0.3); hold("interact", false); await w(0.2)
	var got := has(p, "Berries"); ok("2 to 4 berries (%d)" % got, got >= 2 and got <= 4)
	var plant := f.get_forageable(bush)
	ok("the bush shows it", !plant.is_ripe and plant.picked_model.visible and !plant.ripe_model.visible and forage.target == null)
	forage._perform_pick(bush); ok("only once", has(p, "Berries") == got)
	var far: int = of_kind(0).filter(func(i): return at(i).distance_to(p.global_position) > 20)[0]
	ok("not from far away", !forage._perform_pick(far) and registry().is_ripe(far))
	# Slower inside.
	p.rotation.y = 0.0
	ok("bush slows (%.2f), next to it not (%.2f)" % [f.get_speed_factor(at(bush)), f.get_speed_factor(at(bush) + Vector3(3, 0, 0))], f.get_speed_factor(at(bush)) == 0.6 and f.get_speed_factor(at(bush) + Vector3(3, 0, 0)) == 1.0)
	p.global_position = at(bush) + Vector3(0, 0.3, -1.0); await w(0.6); p.global_position = at(bush) + Vector3(0, 0.1, -1.0)
	var slow := await speed_of(p, 0.3); ok("walks through it slower (%.1f m/s)" % slow, slow > 2.4 and slow < 3.7)
	# Growing back.
	var carrot: int = of_kind(2)[0]; p.global_position = at(carrot) + Vector3(1, 0.5, 0); await w(1.5)
	forage._perform_pick(carrot); await w(0.3)
	ok("a carrot is pulled out", has(p, "Carrot") == 1 and !f.get_forageable(carrot).ripe_model.visible)
	clock.set_time(clock.get_time() + 1190.0); await w(0.8); ok("the bush is not ripe before 2 days", !registry().is_ripe(bush))
	clock.set_time(clock.get_time() + 20.0); await w(0.8)
	ok("ripe after 2 days, the carrot never", registry().is_ripe(bush) and !registry().is_ripe(carrot))
	p.global_position = at(bush) + Vector3(0, 0.5, -3); await w(2.0); ok("shown ripe", f.get_forageable(bush).is_ripe)
	# Seeds and luck.
	var data: ForageData = f.plants[2]; var plain := 0; var lucky := 0
	for i in 4000: plain += int(data.roll_seed()); lucky += int(data.roll_seed(0.5))
	ok("seeds 35%%, 52%% with luck (%.2f, %.2f)" % [plain / 4000.0, lucky / 4000.0], absf(plain / 4000.0 - 0.35) < 0.04 and absf(lucky / 4000.0 - 0.525) < 0.04)
	var barrel: LootData = load(LOOT + "barrel.tres"); var tools := [0, 0]; var potions := [0, 0]
	for i in 3000:
		for l in 2:
			for item in barrel.roll_items(0.5 * l):
				if item.tool_data: tools[l] += 1
				if item.item_name.ends_with("Potion"): potions[l] += 1
	ok("luck: more tools %s and potions %s from barrels" % [tools, potions], tools[1] > tools[0] * 1.6 and potions[1] > potions[0] * 1.25)
	# Full inventory.
	for s in inv.slots: if s.is_empty(): inv.add_item(load(DATA + "stone.tres"), 64)
	var apple: int = of_kind(5)[0]; p.global_position = at(apple) + Vector3(2, 0.5, 0); await w(1.5); forage._perform_pick(apple); await w(0.5)
	ok("no room: it falls to the ground (%d)" % lying("Apple"), lying("Apple") >= 2 and has(p, "Apple") == 0)
	inv.take_all(); p.global_position = home; await w(1.5)
	# Effects.
	var list: EffectList = hud("EffectList")
	inv.add_item(load(DATA + "mystery_mushroom.tres"), 3); inv.select_hotbar_slot(0); await w(0.4)
	ok("a mushroom can be eaten when full", EatComponent.find_in(p).is_useful())
	hold("block", true); await w(1.9); hold("block", false); await w(0.3)
	ok("eaten, one effect", has(p, "??? Mushroom") == 2 and E(p).get_active().size() == 1)
	ok("shown with a timer (%s)" % (list.get_child(0).text if list.get_child_count() > 0 else ""), list.get_child_count() == 1 and ":" in list.get_child(0).text)
	E(p).clear(); H(p).restore(); await w(0.2); ok("cleared from the screen", list.get_child_count() == 0)
	var kinds := {}
	for i in 60: kinds[(load(DATA + "mystery_mushroom.tres") as ItemData).food_data.random_effects.pick_random().kind] = true
	ok("all five can come", kinds.size() == 5)
	p.get_node("%CameraRoot").rotation.x = 0.0
	var walk := await speed_of(p); p.global_position = home; E(p).add(fx("speed")); var fast := await speed_of(p)
	ok("speed: %.2f to %.2f m/s" % [walk, fast], fast > walk * 1.1 and fast < walk * 1.2)
	var st := StaminaComponent.find_in(p); var cost := []
	for i in 2:
		p.global_position = home; st.restore(); if i == 1: E(p).add(fx("stamina"))
		hold("sprint", true); hold("move_forward", true); await w(1.0); hold("move_forward", false); hold("sprint", false); cost.append(100.0 - st.stamina); await w(0.2)
	ok("stamina: sprinting costs less (%.1f to %.1f)" % cost, cost[1] < cost[0] * 0.75 and cost[1] > cost[0] * 0.5)
	E(p).clear(); H(p).apply_damage(60); await w(0.1)
	var bar: ProgressBar = hud("HealthBar").get_node("%Bar"); var trail: ProgressBar = hud("HealthBar").get_node("%Trail")
	await w(0.15); ok("lost health stays white (%d, %d)" % [bar.value, trail.value], bar.value < 45 and trail.value > 90 and trail.theme_type_variation == &"HealthBarLoss")
	await w(1.0); ok("then goes", absf(trail.value - bar.value) < 1.0)
	H(p).heal(30); await w(0.1); ok("health that comes back is green first (%d, %d)" % [bar.value, trail.value], bar.value < 45 and trail.value == 70 and trail.theme_type_variation == &"HealthBarGain")
	await w(1.0); ok("then red", absf(bar.value - 70) < 1.0)
	E(p).add(fx("healing")); await w(8.6); ok("healing gives 8 (%d)" % H(p).health, H(p).health == 78 and E(p).get_active().is_empty())
	E(p).add(fx("poison")); await w(10.6); ok("poison takes 10 (%d)" % H(p).health, absi(H(p).health - 68) <= 1)
	H(p).apply_damage(H(p).health - 3); E(p).add(fx("poison")); E(p).add(fx("luck")); await w(4.5)
	ok("poison can kill, death ends the effects", p.is_dead and E(p).get_active().is_empty())
	# Zombies in bushes.
	var z := spawner().spawn_zombie(at(bush) + Vector3(0, 0.5, 0), 1); await w(0.2)
	ok("bushes slow zombies too", WalkerComponent.find_in(z)._get_speed_factor() == 0.6)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit(); main().get_node("Systems/ZombieSpawner").set_process(false)
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(7.0)
	var them := P(c); var bush: int = of_kind(0)[1]
	ok("the same plants on the client", await ask(c, "hash") == plants_hash())
	await ask(c, "pick", [bush]); await w(0.5); ok("a client too far away can't pick", registry().is_ripe(bush))
	await ask(c, "go", [at(bush) + Vector3(2, 0.5, 0)]); await w(1.5)
	await ask(c, "pick", [bush]); await w(0.8)
	var got := has(them, "Berries"); var theirs = await ask(c, "has", ["Berries"])
	ok("a client picks berries, both agree (%d, %s)" % [got, theirs], got >= 2 and theirs == got)
	theirs = await ask(c, "ripe", [bush]); ok("picked on both sides", theirs == false and !registry().is_ripe(bush))
	# The host is second.
	P().global_position = at(bush) + Vector3(-2, 0.5, 0); await w(0.6)
	ForageComponent.find_in(P())._perform_pick(bush); ok("the second player gets nothing", has(P(), "Berries") == 0)
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(10.0)
	for other in multiplayer.get_peers():
		if other != c: theirs = await ask(other, "ripe", [bush]); ok("a late joiner sees it picked (%s)" % [theirs], theirs == false)
	# Effects reach their owner.
	E(them).add(fx("speed")); await w(0.4); theirs = await ask(c, "strength", [StatusEffectData.Kind.SPEED]); ok("the client knows its speed (%s)" % [theirs], is_equal_approx(theirs, 0.15))
	H(them).apply_damage(H(them).health - 2); E(them).add(fx("poison")); await w(4.0)
	theirs = await ask(c, "strength", [StatusEffectData.Kind.SPEED])
	ok("poison knocks it down and the effects end on both sides", them.is_knocked and theirs == 0.0 and E(them).get_active().is_empty())
	var clock := DayNightComponent.find_for(self); clock.set_time(clock.get_time() + 1210.0); await w(1.5)
	theirs = await ask(c, "ripe", [bush]); ok("ripe again on both sides", theirs == true and registry().is_ripe(bush))
	await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func plants_hash() -> int:
	var all := []
	for id in field().get_plant_ids(): all.append([id, at(id).snapped(Vector3.ONE * 0.01)])
	return hash(all)
func ask(id: int, what: String, args := []):
	answer = null; _ask.rpc_id(id, what, args)
	for i in 100:
		if answer != null: return answer
		await w(0.02)
	return answer
@rpc("any_peer") func _ask(what: String, args: Array):
	var reply_value = true
	match what:
		"hash": reply_value = plants_hash()
		"go": me().global_position = args[0]
		"pick": InventorySyncComponent.find_in(me()).request(&"forage", args)
		"has": reply_value = has(me(), args[0])
		"ripe": reply_value = registry().is_ripe(args[0])
		"strength": reply_value = E(me()).get_strength(args[0])
	_reply.rpc_id(1, reply_value)
@rpc("any_peer") func _reply(value): answer = value
func snap(n) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
func shot() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var inv := InventoryComponent.find_in(p); var clock := DayNightComponent.find_for(self); clock.set_time(150.0)
	for k in 7:
		var id: int = of_kind(k)[4 if k != 5 else 0]
		await face(p, id, [4.0, 2.2, 3.0, 3.0, 4.0, 7.0, 7.0][k], [0.8, 0.2, 0.3, 0.3, 0.7, 2.6, 2.6][k]); await w(5.0); await snap("plant_%d" % k)
	p.get_node("%CameraRoot").rotation.x = 0.25
	inv.take_all()
	for n in ["berries", "apple", "carrot", "beet", "wheat", "bamboo", "mystery_mushroom", "carrot_seeds", "beet_seeds"]: inv.add_item(load(DATA + n + ".tres"), 5)
	E(p).add(fx("speed")); E(p).add(fx("luck")); H(p).apply_damage(40)
	for i in 9: inv.select_hotbar_slot(i); await w(2.0); await snap("held_%d" % i)
	for i in 9: inv.select_hotbar_slot(i); 
	var a := p.global_basis.z
	var n := 0
	for k in ["berries", "apple", "carrot", "beet", "wheat", "bamboo", "mystery_mushroom", "berry_seeds", "apple_seeds", "carrot_seeds", "beet_seeds", "wheat_seeds", "bamboo_shoot", "mushroom_spores"]:
		sync().spawn_item("res://src/gameplay/interactables/%s.tscn" % k, p.global_position + a * (2.4 + 0.9 * (n / 7)) + p.global_basis.x * (0.75 * (n % 7) - 2.2) + Vector3.UP, Vector3.ZERO, 1); n += 1
	p.get_node("%CameraRoot").rotation.x = 0.7; await w(8.0); await snap("lying")
	get_tree().quit()
