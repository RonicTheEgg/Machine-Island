extends Node
# Blocking and parrying: window, rest, stamina, leak, arc, guard break, counter hit, wear, fast walk,
# host against a real client, and the right click shared with carrying.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, shot (first-person and third-person screenshots). Not part of the game.
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
var dummy: Node3D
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
func P(id) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func B(p) -> BlockComponent: return BlockComponent.find_in(p)
func S(p) -> StaminaComponent: return StaminaComponent.find_in(p)
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func I(p) -> InventoryComponent: return InventoryComponent.find_in(p)
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func mouse_right(on: bool) -> void:
	# Both actions are on the right button. The open main menu would swallow a real mouse event.
	hold("carry", on); hold("block", on)
func hint(p) -> String:
	var r: Reticle = p.get_node("GUI/Reticle")
	return r.right_click_label.text if r.prompt.is_visible_in_tree() and r.right_click_prompt.visible else ""
func near(a: float, b: float, by: float) -> bool: return absf(a - b) <= by
func sp() -> void:
	await w(4.0)
	var p := P(1); var b := B(p); var s := S(p); var m := MovementComponent.find_in(p)
	dummy = Node3D.new(); root().add_child(dummy)
	dummy.global_position = p.global_position + p.global_basis.z * 2.0
	ok("no guard, the hit goes through", b.receive_hit(20, dummy) == 20)
	# Parry by holding.
	hold("block", true); await w(0.1)
	ok("guard up on the key", b.state == BlockComponent.State.RAISED and p.is_blocking and !p.can_swing())
	s.drain(50.0)
	ok("hit in the window is parried", b.receive_hit(20, dummy) == 0 and near(s.stamina, 65.0, 0.5))
	ok("counter 1.5, once", b.take_counter() == 1.5 and b.take_counter() == 1.0)
	await w(0.5); s.restore()
	var slot: InventorySlot = I(p).slots[0]; var dur := slot.durability
	ok("then it blocks: no damage, 20 stamina, 1 wear", b.receive_hit(20, dummy) == 0 and near(s.stamina, 80.0, 0.5) and slot.durability == dur - 1)
	ok("a block gives no counter", b.take_counter() == 1.0)
	dummy.global_position = p.global_position - p.global_basis.z * 2.0
	ok("not from behind", b.receive_hit(20, dummy) == 20)
	dummy.global_position = p.global_position + p.global_basis.x * 2.0
	ok("not from the side", b.receive_hit(20, dummy) == 20)
	dummy.global_position = p.global_position + p.global_basis.z.rotated(Vector3.UP, deg_to_rad(60.0)) * 2.0
	ok("60 degrees off still counts", b.receive_hit(20, dummy) == 0)
	dummy.global_position = p.global_position + p.global_basis.z * 2.0
	hold("block", false); await w(0.1)
	ok("letting go after the window is free", b.state == BlockComponent.State.DOWN and s.stamina >= 59.0)
	# Bare hands.
	await w(1.0); s.restore(); I(p).select_hotbar_slot(5); await w(0.4)
	hold("block", true); await w(0.6)
	ok("bare hands: 30% leaks, 1.5 times the stamina", b.receive_hit(20, dummy) == 6 and near(s.stamina, 70.0, 0.5))
	hold("block", false); await w(1.0); s.restore()
	# Failed parry.
	hold("block", true); await w(0.1); hold("block", false); await w(0.1)
	ok("a tap keeps the window open", b.state == BlockComponent.State.TAPPED and s.stamina == 100.0)
	await w(0.35)
	ok("a tap that catches nothing costs 10 (%.1f)" % s.stamina, b.state == BlockComponent.State.DOWN and near(s.stamina, 90.0, 0.1))
	hold("block", true); await w(0.1)
	ok("no new window right away, only a block", b.receive_hit(20, dummy) == 6)
	hold("block", false); await w(1.2); s.restore(); s.drain(30.0)
	hold("block", true); await w(0.1); hold("block", false); await w(0.1)
	ok("bare hands parry without damage", b.receive_hit(20, dummy) == 0 and near(s.stamina, 85.0, 0.5) and b.state == BlockComponent.State.DOWN)
	await w(0.5); ok("no price after a good tap", s.stamina >= 85.0 and p.can_swing())
	# The first-person hand crosses to the left, then sweeps to the right, without jumps.
	var hand: Node3D = p.get_node("CameraRoot/Camera3D/ItemSway/GuardRight")
	for slot_index in [5, 0]:
		I(p).select_hotbar_slot(slot_index); await w(1.2); s.restore()
		hold("block", true); await w(0.1); hold("block", false)
		var low := 9.0; var high := -9.0; var low_at := 0; var high_at := 0; var jump := 0.0; var last := Vector3.INF
		for i in 60:
			await get_tree().process_frame
			if !BlockViewComponent.find_in(p).right_ik.active: continue
			var at := hand.position
			if at.x < low: low = at.x; low_at = i
			if at.x > high and i > low_at: high = at.x; high_at = i
			if last.is_finite(): jump = maxf(jump, at.distance_to(last) / maxf(get_process_delta_time(), 0.001))
			last = at
		ok("slot %d: sweeps from left (%.2f) to right (%.2f), fastest %.1f m/s" % [slot_index, low, high, jump], low < -0.3 and high > 0.5 and high_at > low_at and jump < 25.0)
	# Guard break.
	I(p).select_hotbar_slot(0); await w(1.0); s.restore(); s.drain(90.0)
	hold("block", true); await w(0.5)
	ok("the last block still holds, then the guard breaks", b.receive_hit(20, dummy) == 0 and b.state == BlockComponent.State.STAGGERED and p.is_staggered and !p.can_swing())
	await w(0.5); ok("still staggered", p.is_staggered and b.receive_hit(20, dummy) == 20)
	await w(0.7); ok("over after 1 s, the held key does nothing", b.state == BlockComponent.State.DOWN and p.can_swing())
	hold("block", false); await w(0.2); s.restore()
	# Moving.
	hold("block", true); hold("move_forward", true); await w(0.6)
	ok("walks at walking speed", m.speed == m.walk_speed and s.stamina == 100.0)
	hold("sprint", true); await w(1.0)
	ok("sprint key: fast walk, less stamina (%.1f)" % s.stamina, !m.sprinting and m.speed == m.guard_fast_speed and s.stamina < 98.0 and s.stamina > 94.0)
	var tree: AnimationTree = p.get_node("AnimationTree")
	ok("legs walk under the guard", tree["parameters/Walk/blend_amount"] > 0.9 and tree["parameters/Block/blend_amount"] == 1.0)
	hold("sprint", false); hold("move_forward", false)
	Events.inventory_toggled.emit(true); await w(0.1); ok("the inventory lowers it", b.state == BlockComponent.State.DOWN)
	Events.inventory_toggled.emit(false); hold("block", false); await w(0.7)
	# A press during a swing waits for its end.
	ToolComponent.find_in(p)._use_tool(); hold("block", true); await w(0.2)
	ok("waits for the swing", b.state == BlockComponent.State.DOWN)
	await w(0.5); ok("then goes up", b.state == BlockComponent.State.RAISED)
	H(p).apply_damage(500); await w(0.2); ok("down when dead", p.is_dead and !p.is_blocking)
	hold("block", false); get_tree().quit()
func swing_at(me: Player, them: Player) -> void:
	var t := ToolComponent.find_in(me); t._accept_use(t.get_tool()); MeleeComponent.find_in(me)._hit(them)
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(6.0)
	var me := P(1); var them := P(c); var b := B(them)
	var melee := MeleeComponent.find_in(me); melee.rules.friendly_fire = true
	place.rpc_id(c, me.global_position + me.global_basis.z * 2.5, me.global_rotation.y + PI); await w(1.0)
	ok("block prompt in front of a player (%s)" % hint(me), hint(me) == "Hold to block, tap to parry")
	swing_at(me, them); await w(0.3); ok("plain hit: 20", H(them).health == 80)
	chold.rpc_id(c, true); await w(0.15)
	ok("server sees the guard", b.is_guarding() and them.is_blocking)
	swing_at(me, them); await w(0.1); ok("parried, no damage", H(them).health == 80 and b.take_counter() == 1.5)
	await w(0.5); say("CLIENT blocks"); swing_at(me, them); await w(0.3)
	ok("blocked, no damage", H(them).health == 80)
	cstate.rpc_id(c, "after parry and block", 78.0, 100.0); await w(0.3)
	chold.rpc_id(c, false); await w(0.3); ok("server sees it go down", !b.is_guarding())
	# The client's own counter hit, through its real request.
	swing_at(me, them); await w(0.2); H(them).restore()
	await w(0.5); chold.rpc_id(c, true); await w(0.1); chold.rpc_id(c, false); await w(0.1)
	swing_at(me, them); await w(0.3)
	ok("tapped parry over the network, guard down at once", H(them).health == 100 and b.state == BlockComponent.State.DOWN)
	var before := H(me).health; chit.rpc_id(c); await w(0.5)
	ok("client's counter hit does 30 (%d)" % (before - H(me).health), before - H(me).health == 30)
	# Guard break on the client.
	await w(0.7); cdrain.rpc_id(c, 90.0); chold.rpc_id(c, true); await w(0.6)
	swing_at(me, them); await w(0.2); ok("client's guard breaks on the server too", b.state == BlockComponent.State.STAGGERED and H(them).health == 100)
	swing_at(me, them); await w(0.2); ok("staggered players get hurt", H(them).health == 80)
	await w(1.0); ok("stagger ends by itself", b.state == BlockComponent.State.DOWN); chold.rpc_id(c, false)
	# Friendly fire off: hits don't reach players at all.
	melee.rules.friendly_fire = false; swing_at(me, them); await w(0.1); ok("friendly fire off", H(them).health == 80)
	# Right click on a knocked player carries, and never raises the guard.
	H(them).apply_damage(1000); await w(1.5)
	me.global_position = them.global_position - me.global_basis.z * 2.0 + Vector3.UP * 0.2; await w(0.3)
	var cr: Node3D = me.get_node("CameraRoot"); var cam: Node3D = cr.get_node("Camera3D")
	var d := them.global_position + Vector3.UP * 0.5 - cam.global_position
	me.rotation.y = atan2(d.x, d.z); cr.rotation.x = atan2(-d.y, Vector2(d.x, d.z).length()); await w(0.3)
	var raised := [0]; B(me).state_changed.connect(func(_s): raised[0] += 1)
	ok("carry prompt with the right click icon (%s)" % hint(me), hint(me) == "Carry" and me.get_node("GUI/Reticle").prompt_label.text == "Hold to revive")
	mouse_right(true); await w(0.5); mouse_right(false); await w(0.5)
	ok("put down prompt (%s)" % hint(me), hint(me) == "Put down")
	ok("right click carries, no guard", me.is_carrying and raised[0] == 0)
	cr.rotation.x = -0.5
	mouse_right(true); await w(0.5); ok("right click puts down, no guard", !me.is_carrying and raised[0] == 0)
	mouse_right(false); await w(0.2)
	me.rotation.y += PI; await w(0.2); ok("no prompt facing nobody (%s)" % hint(me), hint(me) == ""); mouse_right(true); await w(0.2); ok("the next one raises it", me.is_blocking); mouse_right(false)
	await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func me_() -> Player: return P(multiplayer.get_unique_id())
@rpc("any_peer") func place(at: Vector3, yaw: float): me_().global_position = at; me_().rotation.y = yaw
@rpc("any_peer") func chold(on: bool): hold("block", on)
@rpc("any_peer") func cdrain(x: float): S(me_()).restore(); S(me_()).drain(x)
@rpc("any_peer") func cstate(n: String, low: float, high: float):
	ok("%s: stamina %.1f" % [n, S(me_()).stamina], S(me_()).stamina >= low and S(me_()).stamina <= high and I(me_()).slots[0].durability == 49)
@rpc("any_peer") func chit():
	var t := ToolComponent.find_in(me_()); t._use_tool(); await w(0.27)
	MeleeComponent.find_in(me_())._request_hit.rpc_id(1, P(1).get_path())
func snap(n: String) -> void:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/block_%s.png" % [out_dir, n])
func shot() -> void:
	for i in 25: await get_tree().process_frame
	var p := P(1); var b := B(p); var v := BlockViewComponent.find_in(p)
	for n in get_tree().current_scene.find_children("*", "MultiMeshInstance3D", true, false): n.hide()
	ViewMotionComponent.find_in(p).camera_strength = 0.0
	b.set_process(false); v.set_process(false)
	for slot in [0, 1, 5]:
		I(p).select_hotbar_slot(slot)
		b.state = BlockComponent.State.RAISED; p.is_blocking = true
		for i in 12: await get_tree().process_frame
		v._parry = 1.0; v._away = 0.0; v._tool_amount = 1.0 if slot < 5 else 0.0
		for part in [0.35, 0.65]: v._amount = part; v._process(0.0); await snap("%d_araise_%d" % [slot, part * 100])
		v._amount = 1.0; v._process(0.0)
		await snap("%d_guard" % slot)
		for part in [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]: v._parry = part; v._away = minf(part / 0.2, 1.0); v._process(0.0); await snap("%d_parry_%d" % [slot, part * 100])
	get_tree().quit()
