extends Node
# The inventory: double click, spreading by dragging, the held drop key, and the server's copy: the same on
# both sides, refused and forged actions, lost packets both ways, races for one item, wear, death and traffic.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, shot. Not part of the game.
const DATA := "res://src/resources/item_definitions/"
const DIR := "res://src/gameplay/interactables/"
var role := OS.get_environment("T_ROLE")
var sim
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
func ui() -> InventoryUI: return main().get_node("HudLayer/HudRoot/Inventory")
func P(id) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func I(p) -> InventoryComponent: return InventoryComponent.find_in(p)
func A(p) -> InventoryActionsComponent: return InventoryActionsComponent.find_in(p)
func Y(p) -> InventorySyncComponent: return InventorySyncComponent.find_in(p)
func item(n: String) -> ItemData: return load(DATA + n + ".tres")
func dump(p) -> String:
	var out := []; var stacks := I(p).get_stacks()
	for i in stacks.size(): if !stacks[i].is_empty(): out.append("%d:%s x%d d%d" % [i, stacks[i].item_data.item_name, stacks[i].quantity, stacks[i].durability])
	return ", ".join(out)
# list: slot, item, quantity, ...  Everything else gets emptied.
func fill(p, list: Array) -> void:
	for s in I(p).get_stacks(): s.clear()
	for i in range(0, list.size(), 3):
		var s := I(p).slots[list[i]]; s.item_data = item(list[i + 1]); s.quantity = list[i + 2]; s.durability = s.item_data.get_max_durability()
	I(p).inventory_changed.emit()
func n(p, slot: int) -> int: return I(p).slots[slot].quantity
func lying(what: String) -> int:
	var sum := 0
	for i in sync().get_items():
		var c := InteractionComponent.find_in(i); if root().is_ancestor_of(i) and c.item_data == item(what): sum += c.quantity
	return sum
func key(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func at(slot: int) -> Vector2: return get_viewport().get_screen_transform() * ui()._slot_widgets[slot].get_global_rect().get_center()
func move(to: Vector2) -> void:
	if role == "shot": Input.warp_mouse(to)   # a real window looks at the real pointer
	var e := InputEventMouseMotion.new(); e.position = to; e.global_position = to; Input.parse_input_event(e); await w(0.05)
func click(where: Vector2, button: MouseButton, on: bool, double := false) -> void:
	var e := InputEventMouseButton.new(); e.position = where; e.global_position = where; e.button_index = button; e.pressed = on; e.double_click = double
	Input.parse_input_event(e); await w(0.05)
func tap(where: Vector2, button := MOUSE_BUTTON_LEFT, double := false) -> void: await click(where, button, true, double); await click(where, button, false)
func sp() -> void:
	await w(4.0); var p := P(1); var inv := I(p)
	ok("starts with axe and pickaxe (%s)" % dump(p), inv.get_item_at(0) == item("starter_axe") and inv.get_item_at(1) == item("starter_pickaxe"))
	ui()._set_inventory_open(true); await w(0.2)
	# Double click, through the real mouse events.
	fill(p, [2, "stone", 10, 12, "stone", 64, 20, "stone", 30, 30, "log", 5])
	await move(at(2)); await tap(at(2)); ok("click takes the stack", inv.held_slot.quantity == 10 and n(p, 2) == 0)
	await tap(at(2), MOUSE_BUTTON_LEFT, true)
	ok("double click gathers up to 64, small stacks first (%s)" % dump(p), inv.held_slot.quantity == 64 and n(p, 20) == 0 and n(p, 12) == 40 and n(p, 30) == 5)
	# Spreading. One fast move over several slots.
	fill(p, [3, "log", 2, 5, "stone", 64, 8, "stone", 1]); inv.held_slot.item_data = item("stone"); inv.held_slot.quantity = 10; inv.inventory_changed.emit()
	await move(at(2)); await click(at(2), MOUSE_BUTTON_RIGHT, true); await move(at(8)); await move(at(6)); await move(at(8)); await click(at(8), MOUSE_BUTTON_RIGHT, false)
	ok("drag puts one in every slot it passed, once (%s)" % dump(p), n(p, 2) == 1 and n(p, 3) == 2 and n(p, 4) == 1 and n(p, 5) == 64 and n(p, 6) == 1 and n(p, 7) == 1 and n(p, 8) == 2 and inv.held_slot.quantity == 5)
	await move(at(20)); ok("nothing after letting go", n(p, 20) == 0)
	await tap(at(21)); ok("the rest goes down", n(p, 21) == 5 and inv.held_slot.is_empty())
	await click(at(21), MOUSE_BUTTON_RIGHT, true); await move(at(23)); await click(at(23), MOUSE_BUTTON_RIGHT, false)
	ok("a drag that took half the stack spreads nothing", inv.held_slot.quantity == 3 and n(p, 21) == 2 and n(p, 23) == 0)
	fill(p, [12, "stone", 40, 13, "stone", 1, 0, "log", 5]); await move(at(13)); await move(at(12))
	ok("hint shows both (%s)" % ui().inventory_hint.drop_label.text, ui().inventory_hint.hint_label.text == "Take half" and ui().inventory_hint.drop.visible)
	# The drop key over a slot.
	key("drop", true); await w(0.1); key("drop", false); await w(0.1); ok("Q drops one from the hovered slot", n(p, 12) == 39 and n(p, 0) == 5)
	key("drop", true); await w(0.4); ok("waits before it goes on", n(p, 12) == 38)
	await w(1.1); var left := n(p, 12); ok("then about 10 a second (%d)" % left, left >= 25 and left <= 31)
	await move(at(13)); await w(0.5); ok("another slot ends it", n(p, 13) == 1); key("drop", false)
	await move(at(12)); fill(p, [12, "stone", 8, 13, "stone", 5, 0, "log", 5]); key("drop", true); await w(2.0); key("drop", false)
	ok("stops with the stack (%s)" % dump(p), n(p, 12) == 0 and n(p, 13) == 5 and n(p, 0) == 5)
	await move(at(30)); key("drop", true); await w(0.1); key("drop", false); ok("nothing over an empty slot", n(p, 0) == 5)
	ui()._set_inventory_open(false); await w(0.1)
	key("drop", true); await w(0.9); key("drop", false); ok("closed: from the hand (%d)" % n(p, 0), n(p, 0) < 3)
	# Closing with a full inventory.
	var full := []; for i in 36: full.append_array([i, "log", 64])
	fill(p, full); inv.held_slot.item_data = item("scrap_metal"); inv.held_slot.quantity = 7; ui()._set_inventory_open(true); ui()._set_inventory_open(false)
	ok("closing drops what has no room", inv.held_slot.is_empty() and lying("scrap_metal") == 7)
	get_tree().quit()
func ask(c: int, what: String, args := []) -> Variant:
	answer = null; _ask.rpc_id(c, what, args)
	for i in 100:
		if answer != null: break
		await w(0.05)
	return answer
func same(c: int) -> String:
	var here := dump(P(c)); var there = await ask(c, "dump")
	return "" if here == there else "host has %s; client has %s" % [here, there]
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799)
	sim = load("res://_test/relay_sim.gd").new(); sim.setup(e); multiplayer.multiplayer_peer = sim
	await w(2.0); main().get_node("Systems/ZombieSpawner").set_process(false); Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]; await w(6.0)
	var me := P(1); var p := P(c); var d := ""
	d = await same(c); ok("the client got its starting items %s" % d, d == "" and I(p).get_item_at(0) == item("starter_axe"))
	ok("nobody else knows them", !(await ask(c, "knows_host")))
	# Moving.
	fill(p, [2, "stone", 10, 12, "stone", 64, 20, "stone", 30]); await w(0.4)
	var before := dump(p); var quick = await ask(c, "moves"); ok("its own moves show at once (%s)" % quick, quick != before)
	await w(0.4); d = await same(c); ok("and the host has the same %s" % d, d == "" and dump(p) == quick)
	await ask(c, "back"); await w(0.4); d = await same(c); ok("cursor put back %s" % d, d == "" and I(p).held_slot.is_empty())
	await ask(c, "select", [4]); await w(0.3); ok("the host knows the hotbar slot", I(p).selected_hotbar_index == 4)
	# Refused.
	fill(p, [0, "stone", 5]); await w(0.3); A(p)._drops_left = -1000.0
	var after = await ask(c, "drop", [0, 2]); await w(0.4); ok("a refused drop shows, then undoes itself (%s)" % after, after == "0:Stone x3 d0" and dump(p) == "0:Stone x5 d0" and (await same(c)) == "" and lying("stone") == 0)
	A(p)._drops_left = 30.0
	await ask(c, "forge"); await w(0.5); d = await same(c)
	ok("forged actions do nothing %s" % d, d == "" and dump(p) == "0:Stone x5 d0" and lying("stone") == 0 and lying("scrap_metal") == 0)
	await ask(c, "far_drop"); await w(0.5); var far := 0.0
	for i in sync().get_items(): if root().is_ancestor_of(i): far = maxf(far, i.global_position.distance_to(p.global_position))
	ok("a drop can't land far away (%.1f m)" % far, lying("stone") == 1 and far < 8.0); d = await same(c); ok("still the same %s" % d, d == "")
	# Lost packets.
	fill(p, [0, "stone", 60]); await w(0.4)
	await ask(c, "lose_one"); await w(0.6); d = await same(c); ok("a lost action comes again with the next one %s" % d, d == "" and n(p, 0) == 57 and lying("stone") == 4)
	await ask(c, "lose_last"); await w(0.6); ok("lost without a next one: not there yet", n(p, 0) == 57)
	await w(1.8); d = await same(c); ok("comes again by itself, once %s" % d, d == "" and n(p, 0) == 56 and lying("stone") == 5)
	sim.lose = 1; I(p).add_item(item("log"), 3); await w(0.3); var missed := (await same(c)) != ""
	await w(2.0); d = await same(c); ok("a lost answer is noticed %s %s" % [missed, d], missed and d == "")
	sim.lose = 1; I(p).add_item(item("log"), 3); await w(0.2); await ask(c, "drop", [0, 1]); await w(1.0); d = await same(c)
	ok("a lost answer with an action after it %s" % d, d == "" and n(p, 0) == 55)
	# Picking up.
	for i in sync().get_items(): if root().is_ancestor_of(i): sync().remove_item(i)
	var full := []; for i in 36: full.append_array([i, "log", 64])
	full[2] = 60; fill(p, full); var it := sync().spawn_item(DIR + "log.tscn", p.global_position + Vector3(1, 1, 0), Vector3.ZERO, 10); await w(1.0)
	await ask(c, "pick", [str(it.name)]); await w(0.4); d = await same(c)
	ok("takes what fits, the rest stays %s" % d, d == "" and n(p, 0) == 64 and lying("log") == 6)
	fill(p, []); fill(me, []); await w(0.3); var path := it.get_path()
	pick2.rpc_id(c, str(it.name)); Y(me).request(&"pickup", [path]); await w(0.5); d = await same(c)
	ok("one item, two players: nothing doubled %s" % d, d == "" and I(me).count_item(item("log")) + I(p).count_item(item("log")) == 6 and lying("log") == 0)
	# Wear.
	fill(p, [0, "starter_axe", 1]); I(p).slots[0].durability = 2; I(p).inventory_changed.emit(); await ask(c, "select", [0]); await w(0.4)
	ToolComponent.find_in(p).wear_held_tool(); await w(0.3); d = await same(c); ok("wear arrives %s" % d, d == "" and I(p).slots[0].durability == 1)
	ToolComponent.find_in(p).wear_held_tool(); await w(0.4); ok("and it breaks, with a sound", dump(p) == "" and (await same(c)) == "" and (await ask(c, "broke")) == 1)
	ok("bare hands then", !ToolComponent.find_in(p).has_tool())
	# Traffic: the drop key held for 6 s.
	fill(p, [0, "stone", 64]); await w(3.5); sim.reset(); await ask(c, "hold", [6.0]); await w(6.5); say("Q held for 6 s: " + sim.line(c, 6.5))
	d = await same(c); ok("held drop key: the same, far below the limit (%d left) %s" % [n(p, 0), d], d == "" and n(p, 0) < 12 and sim.stat(c).dropped == 0 and sim.stat(c).peak < 4000)
	await w(4.0); HungerComponent.find_in(p).set_process(false); HungerComponent.find_in(me).set_process(false); sim.reset(); await w(3.0); ok("nothing sent at rest", sim.stat(c).reliable == 0 and !Y(p).is_processing())
	# Death with a stack on the cursor.
	for i in sync().get_items(): if root().is_ancestor_of(i): sync().remove_item(i)
	fill(p, [0, "starter_axe", 1, 5, "planks", 9]); await w(0.3); await ask(c, "left", [5]); await w(0.3)
	HealthComponent.find_in(p).apply_damage(1000); KnockComponent.find_in(p)._bleed_out(); await w(1.5); d = await same(c)
	ok("death drops everything, cursor too %s" % d, d == "" and dump(p) == "" and lying("planks") == 9 and lying("starter_axe") == 1)
	await ask(c, "bye"); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	await w(4.0)
var broke := 0
# As if the relay had lost the packet: everything but the RPC.
func lost(p, action: StringName, args: Array) -> void:
	var y := Y(p); y._run(y._actions[action].predict, args); y._last_requested += 1
	if y._pending.is_empty(): y._retry_wait = y.retry_time; y._retry_left = y.retry_time
	y._pending.append([action, args]); y.set_process(true)
@rpc("any_peer", "call_remote", "reliable") func pick2(name_: String) -> void: Y(P(multiplayer.get_unique_id())).request(&"pickup", [NodePath(str(root().get_path()) + "/" + name_)])
@rpc("any_peer", "call_remote", "reliable") func _ask(what: String, args: Array) -> void:
	var p := P(multiplayer.get_unique_id()); var out: Variant = true; var a := A(p); var y := Y(p); var here := p.global_position + Vector3.UP
	match what:
		"dump":
			if !I(p).item_broke.is_connected(_count): I(p).item_broke.connect(_count)
			out = dump(p)
		"broke": out = broke
		"knows_host": out = I(P(1)).has_slots()
		"moves": a.click_right(2); a.click_left(0); a.click_right(20); a.click_right(4); a.click_left(20); a.click_right(20); a.click_left(4); a.gather(4); a.click_right(21); out = dump(p)
		"back": a.put_cursor_back()
		"select": I(p).select_hotbar_slot(args[0])
		"left": a.click_left(args[0])
		"drop": a.drop(args[0], args[1]); out = dump(p)
		"forge":
			for x in [[&"drop", [0, 64, here, Vector3.ZERO]], [&"drop", [0, -5, here, Vector3.ZERO]], [&"drop", [99, 1, here, Vector3.ZERO]], [&"drop", ["0", 1, here, Vector3.ZERO]], [&"drop", []], [&"left", [-1]], [&"left", [500]], [&"nonsense", [1]], [&"eat", [0]], [&"build", [0, here, 0.0]], [&"build", [-3, here, 0.0]], [&"campfire", [NodePath("/root"), 1, 0, ""]], [&"pickup", [NodePath("/root")]]]:
				y._last_requested += 1; y._pending.append(x); y._receive_actions.rpc_id(1, y._last_requested, [x])
			for x in [5, [], [1, 2], [&"drop"]]: y._last_requested += 1; y._pending.append([&"select", [0]]); y._receive_actions.rpc_id(1, y._last_requested, [x])
			y.set_process(true)
			# Another player's inventory.
			var other := Y(P(1)); other._receive_actions.rpc_id(1, 1, [[&"left", [0]]]); other._request_state.rpc_id(1)
		"far_drop": y.request(&"drop", [0, 1, p.global_position + Vector3(100, 5, 0), Vector3(0, 0, 900)])
		"lose_one": lost(p, &"drop", [0, 1, here, Vector3.ZERO]); a.drop(0); a.drop(0)
		"lose_last": lost(p, &"drop", [0, 1, here, Vector3.ZERO])
		"pick": y.request(&"pickup", [NodePath(str(root().get_path()) + "/" + args[0])])
		"hold": key("drop", true); get_tree().create_timer(args[0]).timeout.connect(key.bind("drop", false))
		"bye": _answer.rpc_id(1, true); await w(0.3); get_tree().quit(); return
	_answer.rpc_id(1, out)
func _count(_item) -> void: broke += 1
@rpc("any_peer", "call_remote", "reliable") func _answer(out: Variant) -> void: answer = out
func shot() -> void:
	await w(6.0); var p := P(1); fill(p, [0, "starter_axe", 1, 2, "stone", 12, 12, "log", 30, 20, "stone", 5]); ui()._set_inventory_open(true); await w(0.5)
	await move(at(12)); await w(0.5); await snap("hover")
	await tap(at(2)); await move(at(14)); await click(at(14), MOUSE_BUTTON_RIGHT, true); await w(1.0); await move(at(17)); await w(1.5); await snap("spread"); ok("dragged with the real pointer (%s)" % dump(p), n(p, 15) == 1 and n(p, 16) == 1 and n(p, 17) == 1); await click(at(17), MOUSE_BUTTON_RIGHT, false)
	await move(at(12)); await w(0.5); await snap("only_q"); get_tree().quit()
func snap(name_: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("T_OUT") + "/" + name_ + ".png"); say("shot " + name_)
