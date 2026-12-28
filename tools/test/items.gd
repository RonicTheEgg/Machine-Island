extends Node
# World items: merging, the same items on every peer, pickups, lost batches, late joiners, traffic under the
# relay's limits (relay_sim.gd), and ending the session instead of freezing.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late. Not part of the game.
const DIR := "res://src/gameplay/interactables/"
const DATA := "res://src/resources/item_definitions/"
var role := OS.get_environment("T_ROLE")
var sim
var answer = null
func _ready() -> void:
	if role == "": return
	await get_tree().create_timer(1.0).timeout
	match role:
		"sp": sp()
		"host": host()
		_: client()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func root() -> Node: return get_tree().current_scene.get_node("World/EntityRoot")
func sync() -> ItemSync: return get_tree().current_scene.get_node("Systems/ItemSync")
func P(id) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func comp(i) -> InteractionComponent: return InteractionComponent.find_in(i)
# {name: [item, quantity, position]} without the level's own test items
func world() -> Dictionary:
	var out := {}
	for i in sync().get_items(): out[str(i.name)] = [comp(i).item_data.item_name, comp(i).quantity, i.global_position]
	return out
func total(what: String) -> int:
	var n := 0
	for v in world().values(): if v[0] == what: n += v[1]
	return n
func stacks(what: String) -> Array:
	var out := []
	for v in world().values(): if v[0] == what: out.append(v[1])
	out.sort(); return out
func same(a: Dictionary, b: Dictionary) -> String:
	if a.size() != b.size(): return "%d items here, %d there" % [a.size(), b.size()]
	for k in a:
		if !b.has(k): return "%s is missing" % k
		if a[k][1] != b[k][1]: return "%s holds %d here, %d there" % [k, a[k][1], b[k][1]]
		if a[k][2].distance_to(b[k][2]) > 0.05: return "%s is %.2f m off" % [k, a[k][2].distance_to(b[k][2])]
	return ""
# Waits until everything lies still here and the peer has the same: a pile may take a while.
func difference(id: int, limit := 10.0) -> String:
	var diff := ""; var end := Time.get_ticks_msec() + limit * 1000.0
	while true:
		diff = same(world(), await ask(id, "world"))
		if diff == "" and !sync().get_items().all(func(i): return i.freeze): diff = "still moving"
		if diff == "" or Time.get_ticks_msec() > end: return diff
		await w(0.5)
	return diff
func drop(item: String, at: Vector3, n := 1, q := 1) -> void:
	for i in n: sync().spawn_item(DIR + item + ".tscn", at + Vector3(0.25 * (i % 3), 0.5 + 0.5 * i, 0.25 * (i % 2)), Vector3.ZERO, q)
func sp() -> void:
	await w(4.0)
	var p := P(1); var o := p.global_position
	drop("stone", o + Vector3(6, 1, 0), 2); await w(3.0)
	ok("two stay separate %s" % [stacks("Stone")], stacks("Stone") == [1, 1])
	drop("stone", o + Vector3(6, 1, 0)); await w(3.0)
	ok("three merge %s" % [stacks("Stone")], stacks("Stone") == [3])
	drop("scrap_metal", o + Vector3(-6, 1, 0), 2); drop("planks", o + Vector3(-6, 2.5, 0), 2); drop("starter_axe", o + Vector3(-6, 4, 0), 4); await w(4.0)
	ok("different kinds stay separate %s %s" % [stacks("Scrap Metal"), stacks("Starter Axe")], stacks("Scrap Metal") == [1, 1] and stacks("Starter Axe") == [1, 1, 1, 1])
	drop("stone", o + Vector3(6, 1, 0), 3, 30); await w(4.0)
	ok("stacks stop at 64, the full one counts as one of three %s" % [stacks("Stone")], stacks("Stone") == [29, 64])
	for q in [64, 64, 5]: drop("scrap_metal", o + Vector3(6, 1, -8), 1, q)
	await w(4.0)
	ok("one stack next to two full ones stays %s" % [stacks("Scrap Metal")], stacks("Scrap Metal") == [1, 1, 5, 64, 64])
	var inv := InventoryComponent.find_in(p); inv.add_item(load(DATA + "stone.tres"), 64)
	var slot := inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data.item_name == "Stone")
	for i in 64: InventoryActionsComponent.find_in(p).drop(slot); await w(0.05)
	await w(5.0); ok("64 dropped one by one: nothing lost %s" % [stacks("Stone")], total("Stone") == 157 and stacks("Stone").size() <= 6)
	# The right click line under the inventory.
	var ui: InventoryUI = get_tree().current_scene.get_node("HudLayer/HudRoot/Inventory")
	inv.add_item(load(DATA + "stone.tres"), 10); ui._set_inventory_open(true)
	var stone := inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data.item_name == "Stone")
	var empty := inv.slots.find_custom(func(s): return s.is_empty())
	ui._hovered_index = stone; await w(0.1)
	ok("hint: take half, under the panel", ui.inventory_hint.visible and ui.inventory_hint.hint_label.text == "Take half" and ui.inventory_hint.position.y > ui.inventory_panel.get_global_rect().end.y)
	ui._hovered_index = 0; await w(0.1); ok("hint: take a single item", ui.inventory_hint.hint_label.text == "Take")
	inv.click_right(stone)
	ui._hovered_index = empty; await w(0.1); ok("hint: place one", ui.inventory_hint.hint_label.text == "Place one")
	ui._hovered_index = 0; await w(0.1); ok("hint: only the drop key on another item", !ui.inventory_hint.right_click.visible and ui.inventory_hint.drop.visible)
	ui._hovered_index = -1
	ok("hint: drop one outside the panels", ui._get_right_click_text() == ("Drop one" if ui._is_mouse_outside_panels() else ""))
	ui._set_inventory_open(false); await w(0.1); ok("hint: hidden when closed", !ui.inventory_hint.visible)
	get_tree().quit()
func ask(c: int, what: String, args := []) -> Variant:
	answer = null; _ask.rpc_id(c, what, args)
	for i in 100:
		if answer != null: break
		await w(0.05)
	return answer
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799)
	sim = load("res://_test/relay_sim.gd").new(); sim.setup(e); multiplayer.multiplayer_peer = sim
	await w(2.0); Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]; await w(6.0)
	var me := P(1); var them := P(c); var o := me.global_position
	ok("level items match: %s" % same(world(), await ask(c, "world")), same(world(), await ask(c, "world")) == "" and world().size() == 4)
	# Both players drop 64 stones one by one, as fast as they can.
	for p in [me, them]: p.rotation.y = 0.0
	for p in [me, them]: InventoryComponent.find_in(p).add_item(load(DATA + "stone.tres"), 64)
	await w(0.5)
	sim.reset(); flood.rpc_id(c); await flood(); await w(1.0)
	say("2 x 64 dropped in 3 s: " + sim.line(c, 4.2))
	ok("far below the relay's limit, nothing dropped", sim.stat(c).peak < 6000 and sim.stat(c).dropped == 0 and !sim.stat(c).dead)
	await w(5.0)
	var diff := await difference(c)
	ok("nothing lost, merged on both peers %s %s" % [stacks("Stone"), diff], total("Stone") == 128 and stacks("Stone").size() <= 8 and diff == "")
	# Hunger sends the client a packet every 9 s, which is not what this measures.
	for p in [me, them]: HungerComponent.find_in(p).set_process(false)
	sim.reset(); await w(3.0); say("at rest: " + sim.line(c, 3.0)); ok("items at rest cost nothing", sim.stat(c).reliable == 0)
	# A client picks up, only in reach.
	drop("planks", them.global_position + Vector3(1.0, 1, 0), 1, 20); await w(2.5)
	var plank: Node3D = null
	for i in sync().get_items(): if comp(i).item_data.item_name == "Planks" and comp(i).quantity == 20: plank = i
	ok("client picks it up (%s)" % [await ask(c, "pick", [str(plank.name)])], plank == null or plank.is_queued_for_deletion() or !is_instance_valid(plank))
	drop("planks", them.global_position + Vector3(25, 8, 0), 1, 21); await w(3.0)
	for i in sync().get_items(): if comp(i).item_data.item_name == "Planks" and comp(i).quantity == 21: plank = i
	await ask(c, "pick", [str(plank.name)]); ok("but not from 25 m away", is_instance_valid(plank) and !plank.is_queued_for_deletion())
	# The relay loses a batch.
	sim.lose = 1; drop("scrap_metal", o + Vector3(8, 2, 3)); await w(0.5)
	var lost: bool = !(await ask(c, "world")).has(str(sync().get_items().back().name))
	await w(6.0); diff = await difference(c)
	ok("a lost batch is noticed and fixed: %s %s" % [lost, diff], lost and diff == "")
	# Removing under a pile lets the rest fall, the same on both.
	drop("starter_axe", o + Vector3(8, 1, -4), 5); await w(4.0)
	for i in sync().get_items(): if comp(i).item_data.item_name == "Starter Axe": sync().remove_item(i); break
	await w(4.0); diff = await difference(c); ok("pile falls the same: %s" % diff, diff == "")
	# A level item is gone before the late joiner comes.
	for i in sync().get_items(): if !root().is_ancestor_of(i): sync().remove_item(i); break
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	var l: int = Array(multiplayer.get_peers()).filter(func(id): return id != c)[0]
	await w(4.0); drop("stone", o + Vector3(-8, 1, 0), 2); await w(8.0)
	diff = await difference(l); ok("late joiner has the same items: %s" % diff, diff == "")
	diff = await difference(c); ok("and so has the other client: %s" % diff, diff == "")
	await ask(l, "bye")
	# The relay ends the client's session. It has to notice, also without a word from the relay.
	await ask(c, "watch"); sim.stat(c).dead = true; say("session cut"); await w(14.0); get_tree().quit()
@rpc("any_peer", "call_remote", "reliable") func flood() -> void:
	var inv := InventoryComponent.find_in(P(multiplayer.get_unique_id()))
	var slot := inv.slots.find_custom(func(s): return !s.is_empty() and s.item_data.item_name == "Stone")
	for i in 64: InventoryActionsComponent.find_in(P(multiplayer.get_unique_id())).drop(slot); await w(0.05)
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	await w(0.1)
@rpc("any_peer", "call_remote", "reliable") func _ask(what: String, args: Array) -> void:
	var me := P(multiplayer.get_unique_id()); var out: Variant = true
	match what:
		"world": out = world()
		"pick":
			InventorySyncComponent.find_in(me).request(&"pickup", [NodePath(str(root().get_path()) + "/" + args[0])]); await w(0.8)
		"watch": watch()
		"bye": _answer.rpc_id(1, true); await w(0.3); get_tree().quit(); return
	_answer.rpc_id(1, out)
@rpc("any_peer", "call_remote", "reliable") func _answer(out: Variant) -> void: answer = out
# Stands in for NetworkHandler's own room state, which needs the real relay.
func watch() -> void:
	var ended := [];
	Events.session_ended.connect(func(r): ended.append(r)); NetworkHandler.state = NetworkHandler.State.IN_ROOM; NetworkHandler._silence = 0.0
	var t := 0.0
	while ended.is_empty() and t < 13.0: NetworkHandler._exchange_beats(get_process_delta_time()); await get_tree().process_frame; t += get_process_delta_time()
	ok("silent relay: session ends after %.0f s instead of freezing (%s)" % [t, ended], t > 5.0 and t < 12.5 and ended == ["Lost connection to the server."])
	NetworkHandler.state = NetworkHandler.State.IN_ROOM; ended.clear(); NetworkHandler._on_peer_error("Session limit reached"); await w(0.3)
	ok("relay error in a room ends the session with a reason", ended.size() == 1 and ended[0].contains("too much traffic"))
	get_tree().quit()
