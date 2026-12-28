extends Node
# Death, drops, respawn, keep inventory, packet budget and a lost death packet.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shot (screenshots). Not part of the game.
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
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func me() -> Player: return P(multiplayer.get_unique_id())
func flat(p) -> float: var d: Vector3 = p.global_position - p.level_manager.get_level().get_default_player_spawn(); d.y = 0; return d.length()
func items() -> int:
	var n := 0
	for c in root().get_children(): if c is RigidBody3D: n += 1
	return n
func places() -> Dictionary:
	var at := {}
	for i in root().get_children(): if i is RigidBody3D: at[i] = i.global_position
	return at
func furthest_move(before: Dictionary) -> float:
	var far := 0.0
	for i in before: if is_instance_valid(i): far = maxf(far, i.global_position.distance_to(before[i]))
	return far
func filled(p) -> int: return InventoryComponent.find_in(p).slots.filter(func(s): return !s.is_empty()).size()
func fill(p, n) -> void:
	var inv := InventoryComponent.find_in(p); var st: ItemData = load("res://src/resources/item_definitions/stone.tres")
	for i in n: inv.add_item(st, 64)
func sp() -> void:
	await w(4.0)
	var p := P(1); fill(p, 34); say("stacks %d" % filled(p))
	p.global_position += Vector3(6, 1, 6); await w(1.5)
	var bp := p.global_position
	hud("Inventory")._set_inventory_open(true)
	var inv := InventoryComponent.find_in(p); inv.click_left(0); await w(0.2)
	var d := [0]; DeathComponent.find_in(p).died.connect(func(_x): d[0] += 1)
	H(p).apply_damage(500); H(p).apply_damage(500)
	ok("dead, inventory closed and empty", p.is_dead and !hud("Inventory")._is_open and filled(p) == 0 and d[0] == 1)
	ok("hud hidden", !hud("HealthBar").visible and !hud("Inventory").hotbar_panel.visible)
	Input.action_press("move_forward"); Input.action_press("jump")
	await w(2.5); ok("menu waits", !hud("DeathScreen").visible)
	Input.action_release("move_forward"); Input.action_release("jump")
	ok("body stays", p.global_position.distance_to(bp) < 0.2)
	await w(2.0); ok("menu shown", hud("DeathScreen").visible and hud("DeathScreen").modulate.a > 0.9)
	ok("36 stacks on the ground (%d)" % items(), items() == 36)
	var far := 0.0; ok("body still there after the drops", p.global_position.distance_to(bp) < 0.2)
	for c in root().get_children(): if c is RigidBody3D: far = maxf(far, c.global_position.distance_to(p.global_position))
	say("furthest item %.1f m" % far)
	ok("durability kept", root().get_children().any(func(c): return c is RigidBody3D and InteractionComponent.find_in(c).durability == 50))
	var lay := places(); hud("DeathScreen").respawn_button.pressed.emit(); await w(1.5)
	ok("the items stay where they fell (%.1f m)" % furthest_move(lay), furthest_move(lay) < 5.0)
	ok("respawned", !p.is_dead and H(p).health == 100 and flat(p) < 0.5 and !hud("DeathScreen").visible and hud("HealthBar").visible and hud("Inventory").hotbar_panel.visible and p.collision_layer == 1)
	ok("first person again", get_viewport().get_camera_3d().name == "Camera3D" and p.get_node("AnimationTree").active)
	load("res://src/resources/game_rules.tres").keep_inventory = true
	fill(p, 2); H(p).apply_damage(500); await w(0.5); ok("keep inventory", filled(p) == 2)
	hud("DeathScreen").respawn_button.pressed.emit(); await w(0.2); ok("early respawn", !p.is_dead); await w(4.0); ok("menu stays closed", !hud("DeathScreen").visible)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(5.0)
	var them := P(c)
	var lm: LevelManager = them.level_manager
	ok("a spot each (%d, %d)" % [P(1).spawn_spot, them.spawn_spot], P(1).spawn_spot == 0 and them.spawn_spot == 1 and P(1).global_position.distance_to(them.global_position) > 1.0)
	var closest := INF; var steepest := 0.0
	for i in 16:
		var a := lm.get_spawn_position(i)
		steepest = maxf(steepest, absf(a.y - lm.get_level().get_ground_height(a)))
		for j in i: closest = minf(closest, a.distance_to(lm.get_spawn_position(j)))
	ok("16 spots apart (%.2f m), near the ground (%.2f m)" % [closest, steepest], closest > 1.1 and steepest < 1.0)
	fill(them, 34); await w(0.5)
	cheat.rpc_id(c); await w(0.5); ok("alive client can't respawn", flat(them) < 2.0)
	# Away from the spawn, so neither its body nor its items are in the way there later.
	cgo.rpc_id(c, P(1).global_position + Vector3(6, 1, 6)); await w(1.5)
	H(them).apply_damage(1000); KnockComponent.find_in(them)._bleed_out()
	ok("server dead", them.is_dead and them.collision_layer == 0)
	var pk: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(c); var con: ENetConnection = multiplayer.multiplayer_peer.host
	con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	var log := []; var late_spot := [-1]
	root().child_entered_tree.connect(func(n): if n is Player: late_spot[0] = n.spawn_spot)
	for i in 24:
		await w(0.25); log.append(snappedf(con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / 1024.0, 0.1))
	say("KiB per 250 ms: %s" % [log]); say("packets in 6 s: %d" % con.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS))
	ok("server has 36 items (%d)" % items(), items() == 36)
	crep.rpc_id(c); await w(6.0)
	for i in 50: if late_spot[0] < 0: await w(0.2)
	ok("the late joiner has the next spot (%d)" % late_spot[0], late_spot[0] == 2)
	while root().get_children().filter(func(n): return n is Player).size() > 2: await w(0.2)
	# The host stands on its spot.
	P(1).global_position = lm.get_spawn_position(1); await w(0.5)
	var lay := places(); cresp.rpc_id(c); await w(1.0)
	ok("the client's items stay where they fell (%.1f m)" % furthest_move(lay), furthest_move(lay) < 5.0)
	var off := them.global_position - lm.get_spawn_position(1); off.y = 0.0
	ok("on the next spot, the host stands on its own (%.2f m)" % off.length(), absf(off.length() - 1.15) < 0.15)
	ok("client respawned", !them.is_dead and H(them).health == 100 and flat(them) < 1.7 and them.collision_layer == 1 and them.get_node("AnimationTree").active)
	crep.rpc_id(c); await w(0.5)
	H(P(1)).apply_damage(1000); KnockComponent.find_in(P(1))._bleed_out(); await w(1.0); crep.rpc_id(c); ok("host dead", P(1).is_dead)
	hud("DeathScreen")._on_respawn_pressed(); await w(1.0); crep.rpc_id(c); ok("host back", !P(1).is_dead)
	# a lost death packet
	H(them)._is_dead = true; H(them)._change(0, 100); them.is_dead = true; DeathComponent.find_in(them)._drops_items = false
	await w(3.0); crep.rpc_id(c); await w(1.0); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	if role == "late":
		await w(3.0)
		for p in root().get_children(): if p is Player: say("%s dead %s health %d" % [p.name, p.is_dead, H(p).health])
		get_tree().quit()
@rpc("any_peer") func cheat(): RespawnComponent.find_in(me())._request_respawn.rpc_id(1); RespawnComponent.find_in(P(1))._request_respawn.rpc_id(1)
@rpc("any_peer") func cgo(at: Vector3): me().global_position = at
@rpc("any_peer") func cresp(): hud("DeathScreen").respawn_button.pressed.emit()
@rpc("any_peer") func crep(): say("me dead %s health %d stacks %d items %d menu %s; host dead %s" % [me().is_dead, H(me()).health, filled(me()), items(), hud("DeathScreen").visible, P(1).is_dead])
func snap(n) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
func shot() -> void:
	for i in 25: await get_tree().process_frame
	var p := P(1); fill(p, 5); H(p).apply_damage(500)
	for n in ["d1", "d2", "d3", "d4"]:
		await w(1.3); await snap(n)
	await w(1.5); await snap("d5")
	hud("DeathScreen").respawn_button.pressed.emit(); await w(1.0); await snap("d6"); get_tree().quit()
