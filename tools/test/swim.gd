extends Node
# Floating, swimming, the tired swimmer, drowning, the current, floating items, knocked and carried players in the water.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, shot (screenshots). Not part of the game.
const STONE := "res://src/gameplay/interactables/stone.tscn"
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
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
func root() -> Node: return get_tree().current_scene.get_node("World/EntityRoot")
func hud(n) -> Control: return get_tree().current_scene.get_node("HudLayer/HudRoot/" + n)
func P(id) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func S(p) -> StaminaComponent: return StaminaComponent.find_in(p)
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func K(p) -> KnockComponent: return KnockComponent.find_in(p)
func W() -> WaterComponent: return WaterComponent.find_for(self)
func depth(p) -> float: return W().get_depth(p.global_position)
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func near(a: float, b: float, by: float) -> bool: return absf(a - b) <= by
func until(check: Callable, limit: float) -> float:
	var t := 0.0
	while !check.call() and t < limit:
		await get_tree().physics_frame; t += 1.0 / Engine.physics_ticks_per_second
	return t
func steps(t: float) -> void: await until(func(): return false, t)
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
# The surface over deep water, outside of the current, with a shore further in. Sea level is -1.
func sea() -> Vector3:
	var t: Terrain = W().terrain
	for r in range(400, 540, 10): for a in 360:
		var d := Vector2.from_angle(deg_to_rad(a))
		if t.get_height(d.x * r, d.y * r) < -9.0 and t.get_height(d.x * (r - 25), d.y * (r - 25)) < -6.0 and t.get_height(d.x * (r + 12), d.y * (r + 12)) < -8.0: return Vector3(d.x * r, t.sea_level, d.y * r)
	return Vector3.INF
func face(p: Player, dir: Vector3) -> void: p.rotation.y = atan2(dir.x, dir.z)
func tree(p) -> AnimationTree: return p.get_node("AnimationTree")
func sp() -> void:
	await w(4.0)
	var p := P(1); var s := S(p); var h := H(p); var m := MovementComponent.find_in(p); var o := sea()
	ok("found deep water %s" % o, o.is_finite())
	ok("dry on land, no blue filter", !p.is_swimming and depth(p) < 0.0 and !hud("UnderwaterFilter").visible)
	# a deep fall
	p.global_position = o + Vector3.UP * 30.0; p.velocity = Vector3.ZERO
	await until(func(): return p.is_swimming, 5.0); var v := p.velocity.y
	var deepest := 0.0; var blue := false
	for i in 240: await get_tree().physics_frame; deepest = maxf(deepest, depth(p)); blue = blue or hud("UnderwaterFilter").visible
	ok("blue filter while the eyes are under, gone at the surface", blue and !hud("UnderwaterFilter").visible)
	ok("a 30 m fall into the sea is free (%.1f m/s, %.1f m deep)" % [v, deepest], h.health == 100 and v < -18.0)
	ok("floats with the eyes above the water (feet %.2f, eyes %.2f)" % [depth(p), depth(p.get_node("CameraRoot"))], near(depth(p), 2.1, 0.05) and depth(p.get_node("CameraRoot")) < -0.2)
	s.restore(); await steps(3.0)
	ok("floating drains 1/30 per second (%.1f)" % s.stamina, near(s.stamina, 90.0, 0.5))
	ok("treading pose", tree(p)["parameters/Swim/blend_amount"] == 1.0 and tree(p)["parameters/SwimMove/blend_amount"] < 0.05)
	hold("jump", true); await steps(0.3); hold("jump", false); ok("can't jump in the water", near(depth(p), 2.1, 0.1))
	# speed
	face(p, -o); hold("move_forward", true); await steps(1.5); s.restore()
	var a := p.global_position; await steps(2.0)
	ok("swims 3 m/s (%.2f)" % (flat(a, p.global_position) / 2.0), near(flat(a, p.global_position) / 2.0, 3.0, 0.1) and near(s.stamina, 93.3, 0.5))
	ok("swimming pose", tree(p)["parameters/SwimMove/blend_amount"] > 0.95)
	hold("sprint", true); await steps(1.5); s.restore(); a = p.global_position; await steps(2.0)
	ok("sprints 5 m/s at 1.3 times the cost (%.2f, %.1f)" % [flat(a, p.global_position) / 2.0, s.stamina], near(flat(a, p.global_position) / 2.0, 5.0, 0.1) and near(s.stamina, 91.3, 0.5))
	hold("sprint", false); hold("move_forward", false)
	ok("no tools in the water", !p.can_use_tools() and p.has_free_hands() and !HeldItemComponent.find_in(p)._is_shown)
	# ashore
	p.global_position = o + Vector3.DOWN * 2.0; face(p, -o); hold("move_forward", true)
	var t: float = await until(func(): s.restore(); return !p.is_swimming, 60.0)
	await steps(4.0); hold("move_forward", false); await steps(0.5)
	ok("wades ashore after %.0f s (feet %.2f above the sea), tools back, unhurt" % [t, -depth(p)], t < 60.0 and depth(p) < 1.8 and p.can_use_tools() and h.health == 100 and HeldItemComponent.find_in(p)._is_shown)
	# items
	var sp: EntitySpawner = p.entity_spawner; var items := []
	for f in ["stone", "log", "planks", "scrap_metal", "starter_axe", "starter_pickaxe", "raw_fish", "raw_fish_large", "zombie_meat"]:
		items.append(sp.spawn_dropped_item("res://src/gameplay/interactables/%s.tscn" % f, o + Vector3(items.size() * 2.0 - 8.0, 3.0, 0), Vector3(0, 0, 2), 1))
	items.append(sp.spawn_dropped_item(STONE, o + Vector3(0, -5, 4), Vector3.ZERO, 1))
	await steps(8.0)
	var worst := 0.0
	for i in items: worst = maxf(worst, absf(W().get_depth(i.global_position) - 0.05))
	ok("every item floats, also from below (off by %.3f m)" % worst, worst < 0.05)
	ok("floating items come to rest", items.all(func(i): return i.freeze))
	# the current
	p.global_position = o.normalized() * 0.0 + Vector3(o.x, 0, o.z).normalized() * (W().current_start + 25.0) + Vector3.DOWN * 3.1; face(p, o); hold("move_forward", true); hold("sprint", true)
	var far := 0.0
	for i in 600: await get_tree().physics_frame; s.restore(); far = maxf(far, flat(p.global_position, Vector3.ZERO))
	ok("the current stops a sprinting swimmer (%.0f m out)" % far, far < W().current_end - 5.0 and p.is_swimming)
	hold("sprint", false); hold("move_forward", false); a = p.global_position; await steps(3.0)
	ok("and carries it back (%.1f m)" % flat(a, p.global_position), flat(p.global_position, Vector3.ZERO) < flat(a, Vector3.ZERO) - 3.0)
	# drowning
	p.global_position = o + Vector3.DOWN * 2.1; h.restore(); s.restore(); s.drain(100.0); await steps(0.8)
	ok("no damage in the first second", h.health == 100); await steps(5.0)
	ok("then 5 per second (%d)" % h.health, h.health == 75)
	ok("no sprinting while exhausted", !s.can_spend() and s.stamina == 0.0)
	InventoryComponent.find_in(p).add_item(load("res://src/resources/item_definitions/stone.tres"), 640); await w(0.2)
	h._change(8, 0); await steps(2.5); ok("drowned", p.is_dead and h.health == 0)
	await steps(8.0); a = p.global_position; var lo := 99.0; var hi := -99.0
	for i in 240: await get_tree().physics_frame; lo = minf(lo, depth(p)); hi = maxf(hi, depth(p))
	# It may rest on its own floating items, a little higher than in open water.
	ok("the body floats and lies still (%.2f to %.2f deep, %.2f m moved, on floor %s)" % [lo, hi, flat(a, p.global_position), p.is_on_floor()], lo > -0.3 and hi < 0.4 and hi - lo < 0.05 and flat(a, p.global_position) < 0.1)
	var n := 0; var still := 0
	for c in root().get_children():
		if c is RigidBody3D and flat(c.global_position, p.global_position) < 12.0: n += 1; still += int(c.freeze)
	ok("its items float around it and rest (%d of %d)" % [still, n], n >= 12 and still >= n - 1)
	hud("DeathScreen")._on_respawn_pressed(); await steps(1.0)
	ok("respawns dry and rested", !p.is_dead and !p.is_swimming and s.stamina == 100.0 and h.health == 100)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(5.0)
	var me := P(1); var them := P(c); var o := sea(); var k := K(them)
	cplace.rpc_id(c, o + Vector3.DOWN * 2.1, atan2(-o.x, -o.z)); await w(1.5)
	ok("host sees the client float", them.is_swimming and near(depth(them), 2.1, 0.1))
	ok("host sees the treading pose", tree(them)["parameters/Swim/blend_amount"] == 1.0 and tree(them)["parameters/SwimMove/blend_amount"] < 0.05)
	chold.rpc_id(c, "move_forward", true); await w(1.0)
	ok("host sees the stroke", tree(them)["parameters/SwimMove/blend_amount"] > 0.9); chold.rpc_id(c, "move_forward", false)
	# cheating: asking for tools or too many hits
	cspam.rpc_id(c); await w(0.5); ok("server limits the drowning rate (%d)" % H(them).health, H(them).health >= 90)
	cdrain.rpc_id(c); await w(4.5); ok("client drowns on the server (%d)" % H(them).health, H(them).health < 90 and H(them).health >= 65)
	# knocked in the water
	H(them).apply_damage(1000); await w(4.0)
	ok("a hit in the water knocks, the body floats (%.2f)" % depth(them), them.is_knocked and !them.is_dead and near(depth(them), 0.3, 0.1))
	var b := k.bleed; await w(2.0); ok("it bleeds, but doesn't drown on top (%.1f)" % (b - k.bleed), near(b - k.bleed, 3.3, 0.6))
	# tow
	me.global_position = them.global_position + Vector3(1.5, -1.8, 0); await w(1.0)
	ok("host swims next to it", me.is_swimming)
	ReviveComponent.find_in(me)._start(them); ok("no revive while swimming", !me.is_reviving)
	var carry := CarryComponent.find_in(me); carry._handle(them.get_path()); await w(1.5)
	ok("towed at the surface (%.2f)" % depth(them), me.is_carrying and them.is_knocked and near(depth(them), 0.3, 0.15))
	ctow.rpc_id(c); await w(0.5)
	face(me, -o); hold("move_forward", true); var a := me.global_position; await w(3.0)
	ok("tows at swim speed (%.1f m/s)" % (flat(a, me.global_position) / 3.0), flat(a, me.global_position) > 7.5 and flat(me.global_position, them.global_position) < 2.0)
	hold("move_forward", false); carry._handle(NodePath()); await w(2.0)
	ok("let go, floats again (%.2f)" % depth(them), !me.is_carrying and near(depth(them), 0.3, 0.1))
	# revived while floating, then drowned for good
	k.revive(); await w(6.0); ok("revived in the water, swims (%.2f)" % depth(them), !them.is_knocked and them.is_swimming and near(depth(them), 2.1, 0.1))
	H(them)._change(5, 0); cdrain.rpc_id(c); await w(3.0)
	ok("drowning kills without a knock", them.is_dead and k.state == KnockComponent.State.UP)
	# floating items reach the client
	for i in 10: me.entity_spawner.spawn_dropped_item(STONE, o + Vector3(i * 2.5 - 10.0, 1, 6), Vector3.ZERO, 1)
	await w(6.0)
	var con: ENetConnection = multiplayer.multiplayer_peer.host; con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); await w(2.0)
	say("host sends %.2f KiB/s with floating items at rest" % (con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / 2048.0))
	citems.rpc_id(c); await w(1.0); cend.rpc_id(c); await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func me_() -> Player: return P(multiplayer.get_unique_id())
@rpc("any_peer") func cplace(at: Vector3, yaw: float): me_().global_position = at; me_().velocity = Vector3.ZERO; me_().rotation.y = yaw
@rpc("any_peer") func chold(a: String, on: bool): hold(a, on)
@rpc("any_peer") func cspam():
	for i in 20: DrownComponent.find_in(me_())._request_hit.rpc_id(1)
@rpc("any_peer") func cdrain(): S(me_()).drain(1000.0)
@rpc("any_peer") func ctow(): ok("client sees itself towed at the surface (%.2f)" % depth(me_()), near(depth(me_()), 0.3, 0.15) and P(1).is_swimming and P(1).is_carrying)
@rpc("any_peer") func citems():
	var floating := root().get_children().filter(func(i): return i is RigidBody3D and near(W().get_depth(i.global_position), 0.05, 0.1))
	ok("client sees the items float (%d)" % floating.size(), floating.size() >= 10)
@rpc("any_peer") func cend(): get_tree().quit()
func snap(n) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
func shot() -> void:
	for i in 25: await get_tree().process_frame
	var p := P(1); var o := sea(); var fp := get_viewport().get_camera_3d()
	p.global_position = o + Vector3.DOWN * 2.1; face(p, -o); p.get_node("CameraRoot").rotation.x = 0.15
	var cam := Camera3D.new(); add_child(cam)
	for i in 4: p.entity_spawner.spawn_dropped_item(["res://src/gameplay/interactables/log.tscn", STONE, "res://src/gameplay/interactables/starter_axe.tscn", "res://src/gameplay/interactables/planks.tscn"][i], o + Vector3(i * 1.2 - 2, 0.2, 0) - o.normalized() * 4.5, Vector3.ZERO, 1)
	var pose := SwimPoseComponent.find_in(p); var rest: Vector3 = pose.first_person_offset
	for step in [["float", false], ["swim", true]]:
		hold("move_forward", step[1]); await w(3.0); await snap("fp_" + step[0])
		pose.first_person_offset = Vector3.ZERO
		for i in 3:
			await w(0.7)
			var right := p.global_basis.x
			cam.look_at_from_position(p.global_position + right * 5.0 + Vector3.UP * 3.2, p.global_position + Vector3.UP * 1.9); cam.current = true
			await get_tree().process_frame; await snap("tp_%s%d" % [step[0], i])
		fp.current = true; pose.first_person_offset = rest
	hold("move_forward", false); get_tree().quit()
