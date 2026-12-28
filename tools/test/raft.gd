extends Node
# The raft: choosing it with B, placing it on the water, boarding and leaving, paddling, shores and the current,
# what a rider can do, breaking it, zombies reaching aboard, the same raft on every peer, lost key packets,
# the last spot, a late joiner and its traffic.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late. Not part of the game.
const D := "res://src/resources/item_definitions/"
var LOG: ItemData = load(D + "log.tres")
var BAMBOO: ItemData = load(D + "bamboo.tres")
var STONE: ItemData = load(D + "stone.tres")
var PADDLE: ItemData = load(D + "paddle.tres")
var RAFT: BuildData = load("res://src/resources/build_definitions/raft.tres")
var role := OS.get_environment("T_ROLE")
var answer = null
var sim
func _ready() -> void:
	if role == "": return
	await get_tree().create_timer(1.0).timeout
	match role:
		"sp": sp()
		"host": host()
		"shost": shost()
		_: client()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func main() -> Node: return get_tree().current_scene
func root() -> Node: return main().get_node("World/EntityRoot")
func spawner() -> EntitySpawner: return main().get_node("Systems/MultiplayerSpawner")
func clock() -> DayNightComponent: return DayNightComponent.find_for(self)
func P(id = 1) -> Player:
	if NetworkHandler.using_multiplayer: return root().get_node_or_null(str(id))
	return root().get_children().filter(func(n): return n is Player)[0]
func me() -> Player: return P(multiplayer.get_unique_id())
func H(n) -> HealthComponent: return HealthComponent.find_in(n)
func I(p) -> InventoryComponent: return InventoryComponent.find_in(p)
func R(p) -> RideComponent: return RideComponent.find_in(p)
func S(r) -> RaftSeatsComponent: return RaftSeatsComponent.find_in(r)
func M(r) -> RaftMovementComponent: return RaftMovementComponent.find_in(r)
func W() -> WaterComponent: return WaterComponent.find_for(self)
func rafts() -> Array:
	return root().get_children().filter(func(n): return n is Structure and n.data.floats and !n.is_queued_for_deletion())
func raft() -> Structure:
	var l := rafts()
	return null if l.is_empty() else l[0]
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func press(a: String, t := 0.1) -> void: hold(a, true); await w(t); hold(a, false); await w(0.15)
func give(p: Player, list: Array) -> void:
	for i in range(2, I(p).slots.size()): I(p).slots[i].clear()
	for k in list.size():
		var s := I(p).slots[2 + k]; s.item_data = list[k][0]; s.quantity = list[k][1]; s.durability = 0
	I(p).inventory_changed.emit(); I(p).select_hotbar_slot(2)
func pick(p: Player, slot: int) -> void: I(p).select_hotbar_slot(slot); await w(0.4)
func have(p: Player, item: ItemData) -> int: return I(p).count_item(item)
func prompt(p: Player) -> String:
	var r: Reticle = p.get_node("GUI/Reticle")
	return (r.prompt_label.text if r.main_prompt.visible else "") + "|" + (r.right_click_label.text if r.right_click_prompt.visible else "")
func look(p: Player, at: Vector3) -> void:
	var c: Node3D = p.get_node("CameraRoot"); var d: Vector3 = at - c.global_position
	p.rotation.y = atan2(d.x, d.z); c.rotation.x = -atan2(d.y, Vector2(d.x, d.z).length())
	await w(0.3)
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func depth_at(at: Vector3) -> float: return W().get_water_depth(at)
func surface(at: Vector3, up := 0.0) -> Vector3: return Vector3(at.x, W().get_surface() + up, at.z)
func ground(at: Vector3) -> Vector3: return Vector3(at.x, W().get_surface() - W().get_water_depth(at), at.z)
func dir(deg: float) -> Vector3: return Vector3(cos(deg_to_rad(deg)), 0, sin(deg_to_rad(deg)))
func yaw_of(v: Vector3) -> float: return atan2(v.x, v.z)
# A place to stand on the shore with room for a raft ahead: {at, out, spot}.
func find_shore(p: Player) -> Dictionary:
	var b := BuildComponent.find_in(p); var c := W().get_center()
	await get_tree().physics_frame
	for a in range(0, 360, 6):
		var out := dir(a)
		var r := 100.0
		while r < 650.0 and depth_at(c + out * r) < 0.3: r += 1.0
		for back in [0.0, 1.0, 2.0]:
			var at := ground(c + out * (r - back))
			var spot := surface(at + out * 7.0, RAFT.float_height)
			if depth_at(at) < 1.2 and b._get_problem(RAFT, spot, yaw_of(out)).is_empty():
				return {at = at, out = out, spot = spot}
	return {}
# Deep open water: {at (surface, raft height), out}.
func open_sea() -> Dictionary:
	var c := W().get_center()
	for r in range(400, 640, 10):
		for a in range(0, 360, 3):
			var out := dir(a); var fine := true
			for k in [-60.0, -30.0, 0.0, 30.0, 60.0]:
				for side in [-40.0, 0.0, 40.0]:
					if depth_at(c + out * (r + k) + out.cross(Vector3.UP) * side) < 3.0: fine = false
			if fine: return {at = surface(c + out * r, RAFT.float_height), out = out}
	return {}
func make_raft(at: Vector3, yaw: float) -> Structure:
	var r := spawner().spawn_structure(RAFT, at, yaw)
	await w(0.3)
	return r
func put(p: Player, at: Vector3) -> void:
	p.global_position = at; p.velocity = Vector3.ZERO; p.reset_physics_interpolation()
# Puts the player beside the raft and boards it.
func board(p: Player, r: Structure) -> void:
	put(p, r.global_position + r.global_basis.x * 3.2); await w(0.1)
	R(p).request_board(); R(p)._board(r); await w(0.4)
# Speed after picking it up, over 2 s.
func cruise(r: Structure) -> float:
	await w(5.0); var a := r.global_position; await w(2.0)
	return flat(a, r.global_position) / 2.0
func local(r: Structure, p: Vector3) -> Vector3: return r.global_transform.affine_inverse() * p
func seat_of(p) -> int: return R(p)._index
func PP(p) -> PaddlePoseComponent: return PaddlePoseComponent.find_in(p)
func HI(p) -> HeldItemComponent: return HeldItemComponent.find_in(p)
func blend(p) -> float: return p.get_node("AnimationTree")["parameters/Paddle/blend_amount"]
func speed(p) -> float: return p.get_node("AnimationTree")["parameters/PaddleSpeed/scale"]
# The held model is where the grip puts it, not where the paddling pose left it.
func in_grip(p: Player) -> bool:
	var h := HI(p); var v := h.get_visual(); var item := h.get_held_item()
	if v == null or item == null: return false
	var f: Vector3 = HeldItemComponent.FIST
	return v.position.distance_to(f + (item.held_position - f) * (item.view_scale if p.is_local else 1.0)) < 0.01
func sp() -> void:
	await w(4.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p := P(); var b := BuildComponent.find_in(p); var h := H(p); var stamina := StaminaComponent.find_in(p)
	# Choosing with B
	give(p, []); await press("build")
	ok("without materials B says what the campfire needs (%s)" % prompt(p), prompt(p) == "Campfire needs 4 Stone, 2 Log|")
	await press("build")
	ok("B again: what the raft needs (%s)" % prompt(p), prompt(p) == "Raft needs 8 Log, 8 Bamboo|")
	await w(3.0)
	var shore := await find_shore(p)
	ok("found a shore with room for a raft", !shore.is_empty())
	if shore.is_empty(): get_tree().quit(); return
	var at: Vector3 = shore.at; var out: Vector3 = shore.out; var spot: Vector3 = shore.spot
	put(p, at + Vector3.UP * 0.2); await w(1.0); await look(p, surface(spot))
	give(p, [[STONE, 5], [LOG, 12], [BAMBOO, 10]])
	await press("build"); await w(0.3)
	ok("first B: the campfire (%s)" % prompt(p), p.is_placing and b.get_build_name() == "Campfire" and prompt(p).contains("(B: Raft)"))
	await press("build"); await w(0.3)
	ok("B again: the raft (%s)" % prompt(p), p.is_placing and b.get_build_name() == "Raft" and prompt(p) == "Place Raft|Cancel")
	await press("build"); await w(0.3)
	ok("B again: nothing (%s)" % prompt(p), !p.is_placing and prompt(p) == "|")
	# Refused on land and in the shallows
	var inland := ground(at - out * 25.0)
	ok("refused on land (%s)" % b._get_problem(RAFT, surface(inland, RAFT.float_height), 0.0), !b._get_problem(RAFT, surface(inland, RAFT.float_height), 0.0).is_empty())
	var r0 := 0.0
	while depth_at(at + out * r0) < 0.2: r0 += 0.25
	var shallow := surface(at + out * r0, RAFT.float_height)
	ok("refused in shallow water (%.2f m, %s)" % [depth_at(shallow), b._get_problem(RAFT, shallow, yaw_of(out))], depth_at(shallow) < 0.6 and b._get_problem(RAFT, shallow, yaw_of(out)) == "Needs deeper water")
	put(p, inland + Vector3.UP * 0.3); await w(1.0); await look(p, inland - out * 7.0)
	await press("build"); await press("build"); await w(0.3); await press("attack"); await w(0.3)
	ok("attack places nothing on land (%s)" % prompt(p), rafts().is_empty() and have(p, LOG) == 12)
	await press("block"); await w(0.3)
	# Placed and paid
	put(p, at + Vector3.UP * 0.2); await w(1.0); await look(p, surface(spot))
	await press("build"); await press("build"); await w(0.3); await press("attack", 0.3); await w(0.5)
	var r := raft()
	ok("placed in deep water and paid for", r != null and have(p, LOG) == 4 and have(p, BAMBOO) == 2 and have(p, STONE) == 5 and !p.is_placing)
	if r == null: get_tree().quit(); return
	ok("it floats at its height, deep enough (%.2f)" % (r.global_position.y - W().get_surface()), absf(r.global_position.y - W().get_surface() - 0.42) < 0.05 and depth_at(r.global_position) >= 0.6)
	r.free(); await w(0.3)
	# Boarding, in open sea
	var sea := open_sea()
	ok("found open sea", !sea.is_empty())
	var o: Vector3 = sea.at; var away: Vector3 = sea.out; var yaw := yaw_of(away)
	r = await make_raft(o, yaw)
	give(p, [[PADDLE, 1]]); await pick(p, 0)
	put(p, o + r.global_basis.x * 3.0 + Vector3.DOWN * 2.3); stamina.restore(); stamina.drain(40.0); await w(1.0)
	await look(p, o + Vector3.UP * 0.1)
	ok("prompt to board (%s)" % prompt(p), prompt(p) == "Board the raft (0/4)|")
	await press("interact"); await w(0.5)
	ok("E boards: riding, not swimming", p.is_riding and !p.is_swimming and S(r).get_rider_count() == 1)
	ok("prompt to leave after boarding (%s)" % prompt(p), prompt(p) == "Leave the raft|")
	var on := local(r, p.global_position)
	ok("stands on a spot (%.2f, %.2f, %.2f)" % [on.x, on.y, on.z], p.global_position.distance_to(S(r).get_seat_position(seat_of(p))) < 0.05)
	await w(1.0)
	var tree: AnimationTree = p.get_node("AnimationTree")
	ok("idle, not the jump pose", tree["parameters/Jump/blend_amount"] < 0.05 and tree["parameters/Walk/blend_amount"] < 0.05)
	await w(3.0)
	ok("stamina refills (%.0f)" % stamina.stamina, stamina.stamina > 90.0)
	ok("hands: can swing, can't pick up", p.can_use_tools() and !p.has_free_hands())
	await press("interact"); await w(0.5)
	on = local(r, p.global_position)
	ok("E leaves, next to the hull (%.2f, %.2f)" % [on.x, on.z], !p.is_riding and S(r).get_rider_count() == 0 and (absf(on.x) > 2.4 or absf(on.z) > 4.7) and Vector2(on.x, on.z).length() < 8.0)
	await w(1.0)
	ok("and swims again", p.is_swimming)
	# Paddling
	var cam_rest: Vector3 = p.get_node("CameraRoot").position
	var sk: Skeleton3D = p.get_node("Root/Skeleton3D"); var head := sk.find_bone("Head")
	await board(p, r)
	ok("boarded again", p.is_riding)
	give(p, [[PADDLE, 1], [STONE, 1]]); await pick(p, 2); await w(0.5)
	ok("sits with the paddle in the hand (%.2f)" % blend(p), blend(p) > 0.99 and !HI(p).hand_ik.active and (cam_rest - p.get_node("CameraRoot").position).distance_to(Vector3(0, 0.2, 0.75)) < 0.01)
	ok("own head hidden, aim from the same place", sk.get_bone_pose_scale(head).x < 0.01 and absf(R(p).raycast.position.z + 0.75) < 0.01)
	var shown := HI(p).get_visual()
	ok("the paddle keeps its size (%.3f)" % shown.global_basis.get_scale().z, absf(shown.global_basis.get_scale().z - 0.16 * PADDLE.view_scale) < 0.01)
	ok("the stroke rests without keys", !PP(p).is_paddling and speed(p) == 0.0)
	hold("move_forward", true); await w(0.5)
	ok("and runs while paddling", PP(p).is_paddling and speed(p) == 1.0)
	hold("move_forward", false); await w(0.3)
	ok("and stops on release", !PP(p).is_paddling and speed(p) == 0.0)
	await pick(p, 3); await w(0.5)
	ok("another item: stands, back in the grip, arm works (%.2f)" % blend(p), blend(p) < 0.01 and in_grip(p) and HI(p).hand_ik.active and p.get_node("CameraRoot").position.distance_to(cam_rest) < 0.01 and absf(sk.get_bone_pose_scale(head).x - 1.0) < 0.01 and R(p).raycast.position.is_zero_approx())
	await pick(p, 2); await w(0.5)
	R(p).request_leave(); await w(0.6)
	ok("off the raft: stands (%.2f)" % blend(p), blend(p) < 0.01 and in_grip(p))
	await board(p, r)
	give(p, []); await pick(p, 2)
	hold("move_forward", true); var bare: float = await cruise(r)
	ok("bare hands about 1.7 m/s (%.2f)" % bare, absf(bare - 1.7) < 0.2)
	give(p, [[PADDLE, 1]]); var paddled: float = await cruise(r)
	ok("one paddle about 3.1 m/s (%.2f)" % paddled, absf(paddled - 3.1) < 0.25)
	hold("move_forward", false); await w(6.0)
	ok("stops by itself (%.2f m/s)" % M(r).get_speed(), M(r).get_speed() < 0.05)
	for key in ["move_left", "move_right"]:
		var from := r.global_rotation.y; var view := p.rotation.y
		hold(key, true); await w(3.0); hold(key, false); await w(2.0)
		var turned := wrapf(r.global_rotation.y - from, -PI, PI); var viewed := wrapf(p.rotation.y - view, -PI, PI)
		var sign := 1.0 if key == "move_left" else -1.0
		ok("%s turns it %.0f deg, the view %.0f" % [key, rad_to_deg(turned), rad_to_deg(viewed)], turned * sign > 0.7 and absf(turned - viewed) < 0.05)
	# Shore
	R(p).request_leave(); r.free(); await w(0.3)
	var start := surface(spot + out * 6.0, RAFT.float_height)
	r = await make_raft(start, yaw_of(-out)); await board(p, r)
	hold("move_forward", true); await w(12.0)
	var stuck := r.global_position
	var wet := true
	for point: Vector3 in RAFT.get_hull_points(r.global_position, r.global_rotation.y):
		if depth_at(point) < 0.0: wet = false
	await w(1.0)
	ok("stops at the shore, in the water (%.2f m in 1 s)" % flat(stuck, r.global_position), flat(stuck, r.global_position) < 0.3 and wet and flat(start, r.global_position) > 1.0)
	hold("move_forward", false); hold("move_backward", true); await w(5.0); hold("move_backward", false)
	ok("and gets away again (%.1f m)" % flat(stuck, r.global_position), flat(stuck, r.global_position) > 3.0)
	# Current
	R(p).request_leave(); r.free(); await w(0.3)
	var c := W().get_center()
	r = await make_raft(surface(c + away * 735.0, RAFT.float_height), yaw); await board(p, r)
	hold("move_forward", true); await w(10.0); hold("move_forward", false)
	var held := flat(r.global_position, c)
	ok("one paddle can't get further out past 710 m (%.0f m out)" % held, held < 735.0)
	await w(5.0)
	ok("and without paddling it is pushed back (%.0f m out)" % flat(r.global_position, c), flat(r.global_position, c) < held - 5.0)
	# What a rider can do
	R(p).request_leave(); r.free(); await w(0.3)
	r = await make_raft(o, yaw); await board(p, r)
	give(p, []); await pick(p, 0)
	var swings := [0]; ToolComponent.find_in(p).swing_started.connect(func(_t): swings[0] += 1)
	await look(p, r.global_position + Vector3.UP * 0.05)
	await press("attack", 0.4); await w(1.0)
	ok("swings on board (%d), its own raft unhurt (%d)" % [swings[0], H(r).health], swings[0] >= 1 and H(r).health == 120)
	hold("block", true); await w(0.6); ok("blocks on board", p.is_blocking); hold("block", false); await w(0.5)
	give(p, [[STONE, 9], [LOG, 20], [BAMBOO, 20]]); await press("build"); await w(0.3)
	ok("no building on board", !p.is_placing and b.message.is_empty() and BuildComponent.find_in(p)._ghost == null)
	var stone := spawner().spawn_dropped_item("res://src/gameplay/interactables/stone.tscn", p.global_position + p.global_basis.z * 1.2 + Vector3.UP, Vector3.ZERO, 1)
	await w(1.0); await look(p, stone.global_position)
	var before := have(p, STONE); await press("interact"); await w(0.5)
	ok("E leaves instead of picking up", !p.is_riding and have(p, STONE) == before)
	# Breaking
	await board(p, r)
	var where := r.global_position; var health := h.health
	H(r).apply_damage(1000); await w(2.5)
	ok("broken: gone, the rider in the water, unhurt (%d)" % h.health, raft() == null and !p.is_riding and p.is_swimming and h.health == health)
	var logs := 0; var bamboo := 0
	for i in spawner().get_world_items():
		var ic := InteractionComponent.find_in(i)
		if ic and flat(i.global_position, where) < 10.0:
			if ic.item_data == LOG: logs += ic.quantity
			if ic.item_data == BAMBOO: bamboo += ic.quantity
	ok("drops 4 logs and 4 bamboo (%d, %d)" % [logs, bamboo], logs == 4 and bamboo == 4)
	# A swing from off the raft hurts it, from as far as the deck reaches.
	r = await make_raft(at + out * 9.0 + Vector3.UP * (surface(at, RAFT.float_height).y - at.y), yaw_of(out))
	give(p, []); await pick(p, 0); put(p, at + out * 2.5 + Vector3.UP * 0.2); await w(1.0)
	await look(p, r.global_position - r.global_basis.z * 4.0 + Vector3.UP * 0.3)
	await press("attack", 0.3); await w(1.0)
	ok("an axe hit from outside hurts it (%d, %.1f m from its middle)" % [H(r).health, flat(p.global_position, r.global_position)], H(r).health < 120)
	r.free(); await w(0.3)
	# A swimming zombie
	r = await make_raft(o, yaw); await board(p, r); h.restore()
	clock().set_time(clock().day_length + 20.0)
	var seat := S(r).get_seat_position(seat_of(p)); var side := signf(local(r, seat).x)
	var z := spawner().spawn_zombie(seat + r.global_basis.x * side * 3.0 + Vector3.DOWN * 2.6, 5)
	await w(6.0); SensesComponent.make_noise(p, p.global_position, 30.0)
	for i in 100:
		if h.health < 100: break
		await w(0.2)
	ok("a swimming zombie hits a rider (%d health, %.1f m away)" % [h.health, flat(z.global_position, p.global_position)], h.health < 100)
	z.queue_free()
	get_tree().quit()

# --- Host and client ---

func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799)
	sim = load("res://_test/relay_sim.gd").new(); sim.setup(e); multiplayer.multiplayer_peer = sim
	await w(2.0); main().get_node("Systems/ZombieSpawner").set_process(false); Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var id: int = multiplayer.get_peers()[0]; await w(7.0)
	var mine := P(1); var them := P(id)
	for p in [mine, them]: HungerComponent.find_in(p).set_process(false)
	var sea := open_sea(); var o: Vector3 = sea.at; var yaw := yaw_of(sea.out)
	# The client stays near, in the water, so it has the raft around.
	cput.rpc_id(id, o + Vector3(8, -2.3, 0)); put(mine, o + Vector3(-8, -2.3, 0)); await w(2.0)
	# Traffic of an empty raft
	sim.reset(); await w(5.0); var none: float = sim.stat(id).total / 1024.0 / 5.0
	var r := await make_raft(o, yaw); await w(2.0)
	sim.reset(); await w(5.0); var still: float = sim.stat(id).total / 1024.0 / 5.0
	ok("an empty raft at rest costs nothing (%.2f KiB/s without, %.2f with)" % [none, still], still - none < 0.05)
	M(r)._velocity = sea.out * 3.0; sim.reset()
	for i in 10:
		M(r)._velocity = sea.out * 3.0; await w(0.5)
	var moving: float = sim.stat(id).total / 1024.0 / 5.0
	ok("under 1 KiB/s while it moves (%.2f more, %d dropped)" % [moving - still, sim.stat(id).dropped], moving - still > 0.1 and moving - still < 1.0 and sim.stat(id).dropped == 0)
	await w(6.0)
	ok("same place at rest", (await ask(id, "raft_at")).distance_to(r.global_position) < 0.05)
	# Boarding
	put(mine, r.global_position + r.global_basis.x * 3.2)
	R(mine)._board(r); cboard.rpc_id(id); await w(1.5)
	ok("both aboard", mine.is_riding and them.is_riding and S(r).get_rider_count() == 2)
	ok("the same spots on both", seat_of(mine) != seat_of(them) and (await ask(id, "seats")) == S(r)._names and (await ask(id, "my_seat")) == seat_of(them))
	# One paddle against two
	give(mine, []); give(them, [[PADDLE, 1]]); cselect.rpc_id(id, 2); await w(0.8)
	chold.rpc_id(id, "move_forward", true)
	var one: float = await cruise(r)
	var theirs: Skeleton3D = them.get_node("Root/Skeleton3D")
	ok("the client keeps its head for the host", theirs.get_bone_pose_scale(theirs.find_bone("Head")).x > 0.99)
	ok("host sees the client sit and paddle (%.2f)" % blend(them), PP(them).is_paddling and blend(them) > 0.99 and speed(them) == 1.0)
	var off: float = (await ask(id, "raft_at")).distance_to(r.global_position)
	ok("within 0.5 m on both while moving (%.2f)" % off, off < 0.5)
	# After this frame's _process, which puts riders on their spots.
	await w(0.05)
	ok("the rider is on its spot for the host", them.global_position.distance_to(S(r).get_seat_position(seat_of(them))) < 0.05)
	give(mine, [[PADDLE, 1]]); hold("move_forward", true)
	var two: float = await cruise(r)
	ok("two paddles are faster than one (%.2f, %.2f)" % [two, one], two > one + 0.6 and absf(two - 4.38) < 0.4)
	ok("client sees the host paddle", (await ask(id, "host_pose")) == [true, true])
	chold.rpc_id(id, "move_forward", false); hold("move_forward", false); await w(0.8)
	ok("release reaches the other peer on both", !PP(them).is_paddling and speed(them) == 0.0 and (await ask(id, "host_pose")) == [false, true])
	chold.rpc_id(id, "move_backward", true); hold("move_forward", true)
	var cancel: float = await cruise(r)
	ok("opposite keys cancel out (%.2f m/s)" % cancel, cancel < 0.1)
	chold.rpc_id(id, "move_backward", false); hold("move_forward", false); await w(5.0)
	ok("same place at rest after paddling", (await ask(id, "raft_at")).distance_to(r.global_position) < 0.05)
	# Lost release
	chold.rpc_id(id, "move_forward", true); await w(2.0)
	ok("the client paddles", M(r).get_speed() > 1.0)
	cmute.rpc_id(id, true); await w(1.5)
	ok("the key is still held shortly after the last news", !R(them).get_push().is_zero_approx())
	await w(2.5)
	ok("and let go after 3 s", R(them).get_push().is_zero_approx())
	chold.rpc_id(id, "move_forward", false); cmute.rpc_id(id, false); await w(6.0)
	ok("the raft stops (%.2f m/s)" % M(r).get_speed(), M(r).get_speed() < 0.05)
	# Knocked, teleported
	H(them).apply_damage(1000); await w(1.5)
	ok("a knocked rider frees its spot", them.is_knocked and !them.is_riding and S(r).get_rider_count() == 1 and (await ask(id, "seats")) == S(r)._names)
	await look(mine, them.global_position + Vector3.UP * 0.4)
	ok("a rider can't revive or carry", mine.is_riding and CarryComponent.find_in(mine).get_target() == null and ReviveComponent.find_in(mine)._find_target() == null)
	KnockComponent.find_in(them).revive(); await w(6.0); H(them).restore()
	cboard.rpc_id(id); await w(1.5)
	ok("boards again", them.is_riding)
	ForcedMoveComponent.find_in(them).teleport(o + Vector3(20, 1, 0)); await w(1.5)
	ok("a teleported rider frees its spot", !them.is_riding and S(r).get_rider_count() == 1 and them.global_position.distance_to(o + Vector3(20, 1, 0)) < 5.0)
	# The last spot
	R(mine).request_leave(); await w(0.5)
	one_spot(r); cone_spot.rpc_id(id); await w(0.5)
	put(mine, r.global_position + r.global_basis.x * 3.2)
	cput.rpc_id(id, r.global_position - r.global_basis.x * 3.2 + Vector3.DOWN * 2.3); await w(1.5)
	cboard.rpc_id(id); R(mine)._board(r); await w(1.5)
	ok("two ask for the last spot, one gets it", int(mine.is_riding) + int(them.is_riding) == 1 and S(r).get_rider_count() == 1 and (await ask(id, "seats")) == S(r)._names)
	R(mine).force_off(); R(them).force_off(); await w(0.5)
	# Late joiner
	r.free(); await w(0.5)
	r = await make_raft(o, yaw)
	M(r)._velocity = sea.out * 3.0; await w(6.0)
	R(mine)._board(r); put(mine, r.global_position); await w(0.3); R(mine)._board(r)
	cput.rpc_id(id, r.global_position + r.global_basis.x * 3.2 + Vector3.DOWN * 2.3); await w(1.5)
	cboard.rpc_id(id); await w(6.0)
	ok("moved from where it was built (%.1f m), two aboard" % flat(o, r.global_position), flat(o, r.global_position) > 3.0 and S(r).get_rider_count() == 2)
	say("late joiner window"); while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	var late := 0
	for other in multiplayer.get_peers():
		if other != id: late = other
	var there: Vector3 = await ask(late, "raft_at")
	ok("late joiner: the raft where it is now (%.2f m off)" % there.distance_to(r.global_position), there.distance_to(r.global_position) < 0.1)
	ok("late joiner: with its riders", (await ask(late, "seats")) == S(r)._names and (await ask(late, "riding")) == 2)
	put(P(late), r.global_position - r.global_basis.x * 3.2)
	R(P(late))._board(r); await w(1.0)
	ok("third rider", S(r).get_rider_count() == 3)
	cquit.rpc_id(late); await w(3.0)
	ok("a rider that disconnects frees its spot", S(r).get_rider_count() == 2 and (await ask(id, "seats")) == S(r)._names)
	H(r).apply_damage(1000); await w(2.0)
	ok("broken on both, nobody riding", raft() == null and (await ask(id, "rafts")) == 0 and !mine.is_riding and !them.is_riding and (await ask(id, "riding")) == 0)
	get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	# Without this the window stays open and blank after the host is done.
	multiplayer.server_disconnected.connect(func(): get_tree().quit())
func ask(id: int, what: String):
	answer = null; casked.rpc_id(id, what)
	for i in 300:
		if answer != null: return answer
		await get_tree().process_frame
	say("no answer for " + what)
	return Vector3.INF
func one_spot(r: Structure) -> void:
	var s := S(r)
	s.seats.resize(1); s._names.resize(1); s._riders.resize(1)
@rpc("any_peer") func casked(what: String):
	var r := raft(); var v = -2
	match what:
		"raft_at": v = r.global_position
		"seats": v = S(r)._names
		"my_seat": v = seat_of(me())
		"host_pose": v = [PP(P(1)).is_paddling, blend(P(1)) > 0.99]
		"riding": v = root().get_children().filter(func(n): return n is Player and n.is_riding).size()
		"rafts": v = rafts().size()
	reply.rpc_id(1, v)
@rpc("any_peer") func reply(value): answer = value
@rpc("any_peer") func cput(at: Vector3): put(me(), at)
@rpc("any_peer") func cboard():
	put(me(), raft().global_position + raft().global_basis.x * 3.2 + Vector3.DOWN * 2.3); await w(0.3)
	await look(me(), raft().global_position + Vector3.UP * 0.1)
	if RaftSeatsComponent.find_in(raft()).seats.size() == 1:
		R(me())._request_board.rpc_id(1, raft().get_path())
	elif R(me()).get_target():
		await press("interact")
	else:
		R(me())._request_board.rpc_id(1, raft().get_path())
@rpc("any_peer") func cselect(slot: int): I(me()).select_hotbar_slot(slot)
@rpc("any_peer") func chold(a: String, on: bool): hold(a, on)
@rpc("any_peer") func cmute(on: bool): R(me())._repeat_left = 1.0e9 if on else 0.0
@rpc("any_peer") func cone_spot(): one_spot(raft())
@rpc("any_peer") func cquit(): get_tree().quit()

# --- Screenshots (raft-shots): the host looks at the client, the client in first person ---

func snap(n: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("T_OUT") + "/" + n + ".png"); say("shot " + n)
func shost() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(3.0); main().get_node("Systems/ZombieSpawner").set_process(false); Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var id: int = multiplayer.get_peers()[0]; await w(20.0)
	var them := P(id); var sea := open_sea(); var o: Vector3 = sea.at
	clock().set_time(150.0)
	put(P(1), o + Vector3(12, -2.3, 0))
	var r := await make_raft(o, yaw_of(sea.out)); await w(2.0)
	give(them, [[PADDLE, 1]]); cselect.rpc_id(id, 2)
	cboard.rpc_id(id); await w(8.0)
	main().get_node("HudLayer").visible = false
	var cam := Camera3D.new(); add_child(cam)
	chold.rpc_id(id, "move_forward", true); await w(3.0)
	for view in [["side", Vector3(1, 0.25, 0)], ["other_side", Vector3(-1, 0.25, 0)], ["front", Vector3(0, 0.25, 1)], ["above", Vector3(0.5, 1.4, -0.5)]]:
		for k in 2:
			var at := them.global_position + Vector3.UP * 1.0
			cam.global_position = at + them.global_basis * (view[1] * 4.5); cam.look_at(at); cam.current = true
			await snap("%s_%d" % [view[0], k]); await w(0.37)
	chold.rpc_id(id, "move_forward", false); await w(1.0)
	var at2 := them.global_position + Vector3.UP * 1.0
	cam.global_position = at2 + them.global_basis * Vector3(3.5, 1.2, 3.0); cam.look_at(at2); await snap("resting")
	chold.rpc_id(id, "move_forward", true); cfirst.rpc_id(id); await w(14.0)
	get_tree().quit()
@rpc("any_peer") func cfirst():
	main().get_node("HudLayer").visible = false
	var p := me(); var c: Node3D = p.get_node("CameraRoot")
	p.rotation.y = raft().global_rotation.y
	for view in [["fp_ahead", 0.1], ["fp_ahead_2", 0.1], ["fp_down", 0.6], ["fp_steep", 1.1]]:
		c.rotation.x = view[1]; await w(0.45); await snap(view[0])
