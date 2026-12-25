extends Node
# Hunger, starving, eating, placing a campfire, fuel, the stand, cooking, breaking it, zombies drawn to the
# fire, and the same campfire on every peer, also for a late joiner.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shot. Not part of the game.
const D := "res://src/resources/item_definitions/"
var RAW: ItemData = load(D + "zombie_meat.tres")
var COOKED: ItemData = load(D + "cooked_meat.tres")
var SMALL: ItemData = load(D + "health_potion_small.tres")
var LARGE: ItemData = load(D + "health_potion_large.tres")
var FISH: ItemData = load(D + "raw_fish.tres")
var LOG: ItemData = load(D + "log.tres")
var STONE: ItemData = load(D + "stone.tres")
var role := OS.get_environment("T_ROLE")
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
func spawner() -> EntitySpawner: return main().get_node("Systems/MultiplayerSpawner")
func clock() -> DayNightComponent: return DayNightComponent.find_for(self)
func P(id = 1) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_children().filter(func(n): return n is Player)[0]
func me() -> Player: return P(multiplayer.get_unique_id())
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func U(p) -> HungerComponent: return HungerComponent.find_in(p)
func I(p) -> InventoryComponent: return InventoryComponent.find_in(p)
func fire() -> Structure:
	for n in root().get_children(): if n is Structure and !n.is_queued_for_deletion(): return n
	return null
func F(s) -> FuelComponent: return FuelComponent.find_in(s)
func S(s) -> CampfireStandComponent: return CampfireStandComponent.find_in(s)
func K(s) -> CookingComponent: return CookingComponent.find_in(s)
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func press(a: String, t := 0.1) -> void: hold(a, true); await w(t); hold(a, false); await w(0.1)
# Puts items into the hotbar from slot 2 on and selects the first.
func give(p: Player, list: Array) -> void:
	for i in range(2, I(p).slots.size()): I(p).slots[i].clear()
	for k in list.size():
		var s := I(p).slots[2 + k]; s.item_data = list[k][0]; s.quantity = list[k][1]; s.durability = 0
	I(p).inventory_changed.emit(); I(p).select_hotbar_slot(2)
func pick(p: Player, slot: int) -> void: I(p).select_hotbar_slot(slot); await w(0.35)
func have(p: Player, item: ItemData) -> int: return I(p).count_item(item)
func lying(at: Vector3, item: ItemData) -> int:
	var n := 0
	for i in spawner().get_world_items():
		var c := InteractionComponent.find_in(i)
		if c and c.item_data == item and i.global_position.distance_to(at) < 5.0: n += c.quantity
	return n
func prompt(p: Player) -> String:
	var r: Reticle = p.get_node("GUI/Reticle"); return (r.prompt_label.text if r.main_prompt.visible else "") + "|" + (r.right_click_label.text if r.right_click_prompt.visible else "")
# Looks from the player's camera at a point.
func look(p: Player, at: Vector3) -> void:
	var c: Node3D = p.get_node("CameraRoot"); var d: Vector3 = at - c.global_position
	p.rotation.y = atan2(d.x, d.z); c.rotation.x = -atan2(d.y, Vector2(d.x, d.z).length())
	await w(0.3)
# A spot where a campfire fits, n-th one found around the player, with room for the player 3 m south of it.
func find_spot(p: Player, skip := 0) -> Vector3:
	var b := BuildComponent.find_in(p); var t := WaterComponent.find_for(self).terrain
	await get_tree().physics_frame
	for r in range(6, 90, 3):
		for a in 12:
			var o := Vector2.from_angle(a * TAU / 12) * r; var l := t.to_local(p.global_position) + Vector3(o.x, 0, o.y)
			var at := t.to_global(Vector3(l.x, t.get_surface_height(l.x, l.z), l.z)); var q := at + Vector3(0, 0, -3)
			q.y = t.to_global(Vector3(0, t.get_surface_height(t.to_local(q).x, t.to_local(q).z), 0)).y
			if b._get_problem(b.builds[0], at).is_empty() and b._get_problem(b.builds[0], q).is_empty():
				if skip <= 0: return at
				skip -= 1
	return Vector3.INF
func stand_by(p: Player, at: Vector3) -> void:
	p.global_position = at + Vector3(0, 1.0, -3); p.velocity = Vector3.ZERO; p.reset_physics_interpolation(); await w(1.0)
func sp() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var u := U(p); var h := H(p); var block := BlockComponent.find_in(p)
	# Hunger
	ok("starts full, with a bar", u.hunger == 100 and main().get_node("HudLayer/HudRoot/HungerBar").visible)
	var a := u._exact; await w(4.0)
	ok("lasts 15 min (%.3f in 4 s)" % (a - u._exact), absf((a - u._exact) - 4.0 / 9.0) < 0.05)
	hold("move_forward", true); hold("sprint", true); await w(1.2); a = u._exact; await w(3.0)
	var fast := a - u._exact; hold("move_forward", false); hold("sprint", false); await w(1.2)
	ok("sprinting makes hungry about twice as fast (%.3f in 3 s)" % fast, fast > 0.5 and fast < 0.8)
	h.apply_damage(70); u._set_exact(20.0); HealthRegenComponent.find_in(p)._wait_left = 0.0; await w(3.5)
	ok("no health back while hungry (%d)" % h.health, h.health == 30 and u.is_hungry())
	u._set_exact(60.0); HealthRegenComponent.find_in(p)._wait_left = 0.0; await w(1.0)
	ok("health comes back when fed", h.health > 30)
	h.restore(15); u._set_exact(0.0); u.starve_interval = 0.4; u._starve_left = 0.4; await w(3.0)
	ok("starving stops at 10 health (%d)" % h.health, h.health == 10 and !p.is_dead); u.starve_interval = 4.0
	# Eating
	give(p, [[RAW, 2], [COOKED, 2], [FISH, 1]]); u._set_exact(50.0); h.restore(60); await w(0.5)
	ok("prompt: hold to eat (%s)" % prompt(p), prompt(p) == "|Hold to eat")
	await press("block", 0.6); ok("letting go early eats nothing", have(p, RAW) == 2 and u.hunger == 50)
	hold("block", true); await w(0.7); ok("the key eats instead of blocking", !p.is_blocking and EatComponent.find_in(p).progress > 0.3); await w(1.2); hold("block", false); await w(0.2)
	ok("raw meat: 15 hunger, -5 health (%d, %d)" % [u.hunger, h.health], have(p, RAW) == 1 and u.hunger == 65 and h.health == 55)
	h.restore(3); await press("block", 1.8); ok("raw meat never kills (%d)" % h.health, h.health == 1 and !p.is_dead)
	await pick(p, 3); h.restore(50); u._set_exact(40.0); await press("block", 1.8)
	ok("cooked meat: 40 hunger, 5 health (%d, %d)" % [u.hunger, h.health], have(p, COOKED) == 1 and u.hunger == 80 and h.health == 55)
	u.restore(); h.restore(); await pick(p, 4); await press("block", 1.8)
	ok("not when full", have(p, FISH) == 1)
	# Potions
	give(p, [[SMALL, 3], [LARGE, 3]]); u._set_exact(50.0); await w(0.5)
	ok("no drinking at full health, also when hungry", prompt(p) == "|"); await press("block", 1.8); ok("nothing drunk", have(p, SMALL) == 3)
	h.restore(30); await w(0.3); ok("prompt: hold to drink (%s)" % prompt(p), prompt(p) == "|Hold to drink")
	await press("block", 0.6); ok("letting go early drinks nothing", have(p, SMALL) == 3)
	await press("block", 1.7); var soon := h.health
	ok("heals bit by bit (%d at first)" % soon, have(p, SMALL) == 2 and soon < 40 and u.hunger == 50)
	h.apply_damage(5); await w(5.2); ok("small: 20 health, damage doesn't stop it (%d)" % h.health, h.health == 45)
	await w(1.0); ok("and no more than that", h.health == 45)
	h.restore(1); await pick(p, 3); await press("block", 1.7); await pick(p, 2); await press("block", 1.7); await w(5.5)
	ok("large and small add up to 100, up to the maximum (%d)" % h.health, h.health == 100 and have(p, LARGE) == 2 and have(p, SMALL) == 1)
	h.restore(5); HealOverTimeComponent.find_in(p).add(20, 5.0); HealOverTimeComponent.find_in(p).add(20, 5.0); await w(5.6); ok("two at once: 40, and a bit of regeneration (%d)" % h.health, h.health in [45, 46, 47])
	ok("stacks of 16 and 8", SMALL.stack_size == 16 and LARGE.stack_size == 8)
	give(p, [[RAW, 1]]); await w(0.3)
	await pick(p, 0); hold("block", true); await w(0.3); ok("an axe still blocks", p.is_blocking); hold("block", false); await w(1.0)
	# Placing
	var at := await find_spot(p); ok("found open ground", at.is_finite())
	await stand_by(p, at); await look(p, at)
	give(p, [[STONE, 3], [LOG, 10]]); await press("build")
	ok("says what is missing (%s)" % prompt(p), prompt(p) == "Campfire needs 4 Stone, 2 Log|" and !p.is_placing)
	await w(2.7); give(p, [[STONE, 5], [LOG, 10]]); await press("build"); await w(0.3)
	ok("ghost with prompts (%s)" % prompt(p), p.is_placing and prompt(p) == "Place Campfire|Cancel")
	await press("block", 0.3); ok("right click cancels and doesn't block", !p.is_placing and !p.is_blocking and have(p, STONE) == 5)
	await press("build"); await look(p, at + Vector3(0, 6, 30)); await press("attack"); ok("not where it can't stand (%s)" % prompt(p), fire() == null and p.is_placing)
	await look(p, at); var swings := [0]; ToolComponent.find_in(p).swing_started.connect(func(_t): swings[0] += 1)
	await press("attack", 0.4); await w(0.3); var f := fire()
	ok("placed, paid, no swing", f != null and have(p, STONE) == 1 and have(p, LOG) == 8 and swings[0] == 0 and !p.is_placing)
	if f == null: get_tree().quit(); return
	ok("stands where the ghost was (%.2f m)" % f.global_position.distance_to(at), f.global_position.distance_to(at) < 0.6)
	ok("burns for 2 min, with light", F(f).is_lit() and F(f).time_left > 110.0 and f.get_node("FireLight").visible and f.get_node("Flames").emitting)
	# Fuel and stand
	var top := f.global_position + Vector3.UP * 0.35; await look(p, top)
	ok("hint for the stand (%s)" % prompt(p), prompt(p) == "A stand to cook on takes 3 Log|"); await pick(p, 3)
	ok("log prompt (%s)" % prompt(p), prompt(p) == "Add fuel, hold to build a stand|")
	var left := F(f).time_left; await press("interact"); ok("a tap adds one log", have(p, LOG) == 7 and F(f).time_left > left + 118.0 and !S(f).is_built)
	await press("interact", 1.8); ok("holding builds the stand for 3 logs", have(p, LOG) == 4 and S(f).is_built and f.get_node("Stand").visible)
	for i in 3: await press("interact")
	ok("fuel stops at 10 min (%.0f s)" % F(f).time_left, have(p, LOG) == 2 or have(p, LOG) == 1); ok("and never above", F(f).time_left <= 600.0)
	# Cooking
	give(p, [[RAW, 8], [FISH, 1], [LOG, 4]]); await w(0.4)
	ok("hang prompt (%s)" % prompt(p), prompt(p).begins_with("Hang Zombie Meat"))
	for i in 7: await press("interact")
	ok("six pieces fit, the seventh press takes one (%d left)" % have(p, RAW), have(p, RAW) == 3 and K(f).slots.count(null) == 1)
	await press("interact"); ok("all six hang", K(f).slots.count(RAW) == 6 and have(p, RAW) == 2)
	await pick(p, 3); ok("fish doesn't hang (%s)" % prompt(p), !prompt(p).begins_with("Hang"))
	F(f)._show(0.3); await w(0.6); ok("goes out without fuel", !F(f).is_lit() and !f.get_node("FireLight").visible)
	K(f)._cooked_for.fill(29.5); await w(1.5); ok("nothing cooks over a dead fire", K(f).slots.count(RAW) == 6)
	await pick(p, 4); await press("interact"); await w(0.9)
	ok("a log lights it again and the meat gets done", F(f).is_lit() and K(f).slots.count(COOKED) == 6)
	await pick(p, 0); ok("take prompt (%s)" % prompt(p), prompt(p) == "Take Cooked Meat|"); await press("interact")
	ok("took one", have(p, COOKED) == 1 and K(f).slots.count(COOKED) == 5)
	# Zombies
	clock().set_time(clock().day_length + 20.0)
	var zat := f.global_position + Vector3(0, 0.5, 25); var t := WaterComponent.find_for(self).terrain; var zl := t.to_local(zat); zat.y = t.to_global(Vector3(0, t.get_surface_height(zl.x, zl.z), 0)).y + 0.1
	var z := spawner().spawn_zombie(zat, 5); SensesComponent.find_in(z).set_physics_process(false)
	var away := z.global_position.distance_to(f.global_position); await w(16.0)
	ok("a zombie walks to the fire at night (%.1f m to %.1f m)" % [away, z.global_position.distance_to(f.global_position)], z.global_position.distance_to(f.global_position) < away - 5.0 and ZombieBrainComponent.find_in(z).state == ZombieBrainComponent.State.WANDER)
	z.queue_free(); clock().set_time((clock().day_length + clock().night_length) + 60.0)
	# Breaking
	give(p, []); await pick(p, 0); await look(p, top); ok("no block prompt on a campfire (%s)" % prompt(p), !prompt(p).contains("block"))
	var where := f.global_position; hold("attack", true); await w(2.4); hold("attack", false); await w(1.0)
	ok("breaks after three axe hits", fire() == null)
	ok("drops half the cost and the food (%d stone, %d log, %d meat)" % [lying(where, STONE), lying(where, LOG), lying(where, COOKED)], lying(where, STONE) == 2 and lying(where, LOG) == 2 and lying(where, COOKED) == 5)
	u._set_exact(30.0); DeathComponent.find_in(p).kill(); await w(0.5); DeathComponent.find_in(p).revive(); await w(0.2)
	ok("full again after a respawn", u.hunger == 100)
	HealOverTimeComponent.find_in(p).add(80, 5.0); h.apply_damage(500); await w(0.3); DeathComponent.find_in(p).revive(); h.restore(50); await w(2.0)
	ok("dying ends it (%d)" % h.health, h.health == 50)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0); main().get_node("Systems/ZombieSpawner").set_process(false); Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var id: int = multiplayer.get_peers()[0]; await w(7.0)
	var c := P(id); var u := U(c); var h := H(c)
	u._set_exact(42.0); await w(0.3); ok("the owner is told its hunger", (await ask(id, "hunger")) == 42)
	cgive(id, ["zombie_meat", 3]); await w(0.4); chold.rpc_id(id, "block", 1.9); await w(2.4)
	ok("client eats: server has %d hunger, %d health" % [u.hunger, h.health], u.hunger == 57 and h.health == 95 and (await ask(id, "hunger")) == 57 and (await ask(id, "zombie_meat")) == 2)
	EatComponent.find_in(c)._last_eaten_msec = Time.get_ticks_msec() + 60000
	chold.rpc_id(id, "block", 1.9); await w(2.4); ok("refused: the food comes back", u.hunger == 57 and (await ask(id, "zombie_meat")) == 2)
	EatComponent.find_in(c)._last_eaten_msec = 0
	h.restore(20); cgive(id, ["health_potion_small", 2]); await w(0.4); chold.rpc_id(id, "block", 1.9); await w(7.5)
	ok("client drinks: %d health, both sides agree" % h.health, h.health == 40 and (await ask(id, "health")) == 40 and (await ask(id, "health_potion_small")) == 1)
	HealOverTimeComponent.find_in(c).add(80, 5.0); h.apply_damage(500); await w(3.0)
	ok("being knocked ends it", c.is_knocked and h.health == 0); KnockComponent.find_in(c)._bleed_out(); await w(5.0)
	DeathComponent.find_in(c).revive(); await w(1.0); u._set_exact(57.0)
	var at := await find_spot(P()); cgo.rpc_id(id, at); await w(2.0)
	cgive(id, ["stone", 8, "log", 20]); await w(0.3); cplace.rpc_id(id, at); await w(1.5)
	var f := fire(); ok("client placed a campfire", f != null and (await ask(id, "stone")) == 4 and (await ask(id, "log")) == 18)
	if f == null: get_tree().quit(); return
	ok("it is on the client too", (await ask(id, "fires")) == 1)
	BuildComponent.find_in(c).server_reach = 0.1; cplace.rpc_id(id, at, true); await w(1.0)
	ok("refused placing gives the materials back", (await ask(id, "stone")) == 4 and (await ask(id, "log")) == 18); BuildComponent.find_in(c).server_reach = 9.0
	ctap.rpc_id(id, 3, 1.9); await w(2.8); ok("client built the stand", S(f).is_built and (await ask(id, "log")) == 15 and (await ask(id, "stand")) == 1)
	var left := F(f).time_left; ctap.rpc_id(id, 3, 0.1); await w(1.2); ok("client adds fuel", F(f).time_left > left + 115.0 and absf((await ask(id, "fuel")) - F(f).time_left) < 0.5)
	cgive(id, ["zombie_meat", 4]); await w(0.4)
	for i in 2: ctap.rpc_id(id, 2, 0.1); await w(1.2)
	ok("client hangs two", K(f).slots.count(RAW) == 2 and (await ask(id, "zombie_meat")) == 2 and (await ask(id, "hanging_raw")) == 2)
	K(f)._cooked_for[0] = 29.9; await w(0.8); ok("cooked for the client too", K(f).slots.count(COOKED) == 1 and (await ask(id, "hanging_cooked")) == 1)
	ctap.rpc_id(id, 0, 0.1); await w(1.2); ok("client takes the cooked one", (await ask(id, "cooked_meat")) == 1 and K(f).slots.count(COOKED) == 0 and K(f).slots.count(RAW) == 1)
	ctake.rpc_id(id); await w(0.8); ok("nothing twice from one piece", (await ask(id, "cooked_meat")) == 1)
	say("late joiner window"); while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	for other in multiplayer.get_peers():
		if other == id: continue
		ok("late joiner has the fire, stand and food", (await ask(other, "fires")) == 1 and (await ask(other, "stand")) == 1 and (await ask(other, "hanging_raw")) == 1)
		ok("late joiner has the fuel", absf((await ask(other, "fuel")) - F(f).time_left) < 0.6)
	H(f).apply_damage(1000); await w(1.0); ok("broken on every peer", fire() == null and (await ask(id, "fires")) == 0)
	get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func ask(id: int, what: String):
	answer = null; casked.rpc_id(id, what)
	for i in 300:
		if answer != null: return answer
		await get_tree().process_frame
	return -1
@rpc("any_peer") func casked(what: String):
	var p := me(); var r = -2; var f := fire()
	match what:
		"hunger": r = U(p).hunger
		"health": r = H(p).health
		"fires": r = root().get_children().filter(func(n): return n is Structure).size()
		"stand": r = int(S(f).is_built and f.get_node("Stand").visible)
		"fuel": r = F(f).time_left
		"hanging_raw": r = K(f).slots.count(RAW)
		"hanging_cooked": r = K(f).slots.count(COOKED)
		_: r = have(p, load(D + what + ".tres"))
	reply.rpc_id(1, r)
@rpc("any_peer") func reply(value): answer = value
func cgive(id: int, list: Array):
	var l := []
	for i in range(0, list.size(), 2): l.append([load(D + list[i] + ".tres"), list[i + 1]])
	give(P(id), l); cselect.rpc_id(id, 2)
@rpc("any_peer") func cselect(slot: int): I(me()).select_hotbar_slot(slot)
@rpc("any_peer") func chold(a: String, t: float): press(a, t)
@rpc("any_peer") func cgo(at: Vector3): stand_by(me(), at)
@rpc("any_peer") func cplace(at: Vector3, force := false):
	if force:
		InventorySyncComponent.find_in(me()).request(&"build", [0, at + Vector3(5, 0, 0), 0.0]); return
	await look(me(), at); await press("build"); await w(0.3); await press("attack")
@rpc("any_peer") func ctap(slot: int, t: float):
	await look(me(), fire().global_position + Vector3.UP * 0.35); await pick(me(), slot); await press("interact", t)
@rpc("any_peer") func ctake():
	for i in 2: InventorySyncComponent.find_in(me()).request(&"campfire", [fire().get_path(), CampfireUseComponent.Action.TAKE, 0, COOKED.resource_path])
func snap(n: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("T_OUT") + "/" + n + ".png"); say("shot " + n)
func shot() -> void:
	await w(6.0); main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var at := await find_spot(p); await stand_by(p, at); p.global_position += Vector3(0.4, 0, -0.6); await look(p, at + Vector3.UP * 0.4)
	give(p, [[STONE, 9], [LOG, 20], [RAW, 9], [COOKED, 3]]); U(p)._set_exact(64.0)
	hold("build", true); await w(0.5); hold("build", false); await w(1.5); await snap("ghost")
	hold("attack", true); await w(0.5); hold("attack", false); await w(3.0); await snap("pit")
	var f := fire(); S(f).build(); for i in 6: K(f).hang(RAW)
	for i in 3: K(f).slots[i] = COOKED
	K(f)._send(); await look(p, f.global_position + Vector3.UP * 1.1); await w(2.0); await snap("stand")
	clock().set_time(clock().day_length + clock().night_length * 0.5); await w(2.0); await snap("night")
	clock().set_time(120.0); await look(p, f.global_position + Vector3(1.0, 3.0, 6.0)); await pick(p, 5); await w(1.0); await snap("cooked_held")
	hold("block", true); await w(0.7); await snap("eating"); hold("block", false)
	H(p).restore(20); give(p, [[SMALL, 9], [LARGE, 5]]); await w(1.0); await snap("small_held"); await pick(p, 3); await w(1.0); await snap("large_held")
	hold("block", true); await w(0.9); await snap("drinking"); hold("block", false); await w(0.6)
	p.position.y += 0.0; await look(p, p.global_position + p.global_basis.z * 2.0)
	for i in 2: spawner().spawn_dropped_item(([SMALL, LARGE][i] as ItemData).world_scene_path, p.global_position + p.global_basis.z * 2.2 + p.global_basis.x * (i - 0.5) + Vector3.UP, Vector3.ZERO, 1)
	await w(3.0); await snap("potions_lying")
	get_tree().quit()
