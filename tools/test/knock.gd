# Knocked state, revive, carry, bleed-out, give up, respawn and late join.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shost (screenshots). Not part of the game.
extends Node
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
var late_done := false
func _ready() -> void:
	if role == "": return
	await get_tree().create_timer(1.0).timeout
	match role:
		"sp": sp()
		"host": host()
		"shost": shost()
		_: client()
func say(s) -> void: print("[%s] %5.1f %s" % [role, Time.get_ticks_msec() / 1000.0, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func root() -> Node: return get_tree().current_scene.get_node("World/EntityRoot")
func P(id) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func K(p) -> KnockComponent: return KnockComponent.find_in(p)
func hud() -> Node: return get_tree().current_scene.get_node("HudLayer/HudRoot")
func anim(p) -> String: return str((p.get_node("AnimationPlayer") as AnimationPlayer).current_animation)
func cap(p) -> float: return ((p.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).height
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func press(a: String) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e)
	await get_tree().process_frame
	var r := InputEventAction.new(); r.action = a; r.pressed = false; Input.parse_input_event(r)
func sp() -> void:
	await w(4.0)
	var p := P(1)
	H(p).apply_damage(1000); await w(0.5)
	ok("singleplayer dies at once, no knock", p.is_dead and !p.is_knocked)
	get_tree().quit()
func aim(me: Player, target: Player) -> void:
	var d := target.global_position - me.global_position; d.y = 0
	me.rotation.y = atan2(d.x, d.z)
	var cam: Node3D = me.get_node("CameraRoot")
	var eye := cam.global_position.y
	cam.rotation.x = atan2(eye - (target.global_position.y + 0.5), d.length())
func aim_at(me: Player, point: Vector3) -> void:
	var d := point - me.global_position; d.y = 0
	me.rotation.y = atan2(d.x, d.z)
	var cam: Node3D = me.get_node("CameraRoot")
	cam.rotation.x = atan2(cam.global_position.y - point.y, d.length())
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(5.0)
	var me := P(1); var them := P(c); var k := K(them)
	var s := me.global_position
	me.rotation.y = 0.0
	place.rpc_id(c, s + Vector3(0, 0.3, 2.4), PI)
	await w(1.5)
	# --- knock
	var deaths := [0]; H(them).died.connect(func(): deaths[0] += 1)
	var bled := [0]; k.bled_out.connect(func(): bled[0] += 1)
	H(them).apply_damage(1000); await w(0.5)
	ok("knocked, not dead", k.state == KnockComponent.State.DOWN and them.is_knocked and !them.is_dead and deaths[0] == 1 and bled[0] == 0)
	ok("host sees fall pose, small capsule (%s, %.1f)" % [anim(them), cap(them)], anim(them) == "fall/fall" and cap(them) < 1.5)
	report.rpc_id(c, "knocked"); await w(3.0)
	say("bleed after 3.5 s: %.1f" % k.bleed); ok("bleed drains about 1.67/s", k.bleed > 92.0 and k.bleed < 96.0)
	ok("host sees lying", anim(them) == "fall/lying")
	ok("no regen while knocked", H(them).health == 0)
	var b := k.bleed; H(them).apply_damage(10); await w(0.1)
	ok("a hit comes off the bleed (%.1f -> %.1f)" % [b, k.bleed], absf((b - k.bleed) - 10.2) < 0.6)
	# --- crawl
	var before := them.global_position
	crawl.rpc_id(c, 2.0); await w(1.0)
	ok("host sees crawl animation (%s)" % anim(them), anim(them) == "crawling/crawl")
	await w(1.6)
	var moved := Vector2(them.global_position.x - before.x, them.global_position.z - before.z).length()
	ok("crawled about 2 m in 2 s (%.2f)" % moved, moved > 1.4 and moved < 2.4)
	await w(1.0)
	ok("lying again after stopping (%s)" % anim(them), anim(them) == "fall/lying")
	# --- hitbox along the whole body
	var side_dir := them.global_basis.x
	me.global_position = them.global_position + side_dir * 2.6 + Vector3(0, 0.5, 0); await w(0.5)
	var hits := 0
	for z in [-1.2, -0.6, 0.0, 0.6, 1.1]:
		aim_at(me, them.global_transform * Vector3(0, 0.25, z)); await w(0.15)
		if ReviveComponent.find_in(me).target == k: hits += 1
		else: say("no target at %.1f: %s" % [z, ray_hit(me)])
	ok("prompt along the whole body (%d of 5)" % hits, hits == 5)
	# --- revive, cancelled by letting go
	me.global_position = them.global_position + Vector3(0, 0.5, -2.2); await w(0.5)
	aim(me, them); await w(0.3)
	var ray: RayCast3D = me.get_node("CameraRoot/Camera3D/InteractionRaycast")
	say("host ray hits %s, target %s" % [ray.get_collider(), ReviveComponent.find_in(me).target])
	hold("interact", true); await w(1.2)
	ok("reviving: paused, kneeling", k.is_paused and me.is_reviving and anim(me) == "revive/kneel")
	b = k.bleed; await w(2.0)
	ok("bleed paused during revive", absf(k.bleed - b) < 0.01)
	ok("prompt shows progress (%.2f)" % ReviveComponent.find_in(me).progress, ReviveComponent.find_in(me).progress > 0.25)
	hold("interact", false); await w(0.5)
	ok("letting go stops it", !k.is_paused and !me.is_reviving and anim(me) == "revive/get_up")
	await w(2.6)
	ok("reviver stands again", me.get_node("AnimationTree").active and !me.is_reviving)
	# --- revive cancelled by moving
	aim(me, them); hold("interact", true); await w(1.0)
	hold("move_forward", true); await w(0.4); hold("move_forward", false)
	ok("moving stops it", !k.is_paused); hold("interact", false); await w(2.5)
	# --- full revive
	me.global_position = them.global_position + Vector3(0, 0.5, -2.2); await w(0.3)
	aim(me, them); hold("interact", true)
	var lost := [0]
	for i in 52:
		await w(0.2)
		if ReviveComponent.find_in(me)._find_target() != k: lost[0] += 1
	ok("target kept the whole revive while kneeling (%d misses)" % lost[0], lost[0] == 0)
	hold("interact", false)
	ok("revived with 20 health (%d), getting up" % H(them).health, H(them).health in [20, 21] and k.state == KnockComponent.State.GETTING_UP)
	ok("host sees stand-up (%s)" % anim(them), anim(them) == "stand_up/stand_up")
	await w(4.5)
	ok("up again, capsule back (%.1f)" % cap(them), k.state == KnockComponent.State.UP and !them.is_knocked and cap(them) > 3.0)
	ok("hitbox off when standing", (them.get_node("KnockHitbox/Shape") as CollisionShape3D).disabled)
	report.rpc_id(c, "revived"); await w(0.5)
	# --- carry
	H(them).apply_damage(1000); await w(2.5)
	me.global_position = them.global_position + Vector3(0, 0.5, -2.2); await w(0.3); aim(me, them); await w(0.2)
	await press("carry"); await w(0.5)
	ok("picked up", k.carrier == me and me.is_carrying and them.collision_layer == 0)
	ok("hands full: no swing, item hidden", !ToolComponent.find_in(me)._can_use() and !HeldItemComponent.find_in(me)._is_shown)
	ok("carried pose (%s), carry blend %.2f" % [anim(them), me.get_node("AnimationTree")["parameters/Carry/blend_amount"]], anim(them) == "being_carried/carried" and me.get_node("AnimationTree")["parameters/Carry/blend_amount"] > 0.9)
	me.global_position += Vector3(5, 0, 3); await w(0.3)
	var want: Vector3 = me.global_transform * CarriedFollowComponent.find_in(them).offset
	ok("carried body follows the carrier (%.2f m off)" % them.global_position.distance_to(want), them.global_position.distance_to(want) < 0.05)
	report.rpc_id(c, "carried"); await w(0.5)
	# Keeps carrying until the late joiner has looked: building its level can take a while.
	say("late joiner window")
	for i in 60:
		if late_done: break
		await w(0.5)
	ok("the late joiner has looked", late_done)
	await press("carry"); await w(0.5)
	var front := me.global_position + me.global_basis.z * 1.6
	ok("put down in front (%.2f m off), collision back" % Vector2(them.global_position.x - front.x, them.global_position.z - front.z).length(), k.carrier == null and !me.is_carrying and them.collision_layer != 0 and Vector2(them.global_position.x - front.x, them.global_position.z - front.z).length() < 0.5)
	# --- struggle
	aim(me, them); await w(0.2); await press("carry"); await w(0.5)
	ok("picked up again", k.carrier == me)
	struggle.rpc_id(c); await w(0.6)
	ok("struggled free", k.carrier == null and !me.is_carrying)
	# --- carried player bleeds out
	aim(me, them); await w(0.2); await press("carry"); await w(0.5)
	k.bleed = 0.5; await w(1.0)
	ok("bled out once while carried: dead, carrier free", them.is_dead and deaths[0] == 2 and bled[0] == 1 and !me.is_carrying)
	ok("dead knocked body goes limp (%s)" % them.get_node("AnimationPlayer").assigned_animation, them.get_node("AnimationPlayer").assigned_animation == "limp/limp")
	respawn.rpc_id(c); await w(1.5)
	ok("respawned up and normal", !them.is_dead and !them.is_knocked and k.state == KnockComponent.State.UP and H(them).health == 100 and them.get_node("AnimationTree").active)
	ok("can be hit and blocks the way again (layer %d)" % them.collision_layer, them.collision_layer == me.collision_layer and them.collision_mask == me.collision_mask)
	ccoll.rpc_id(c, me.collision_layer); await w(0.3)
	# --- give up
	H(them).apply_damage(1000); await w(1.0)
	give_up.rpc_id(c); await w(3.8)
	ok("gave up: dead (deaths %d)" % deaths[0], them.is_dead and deaths[0] == 3)
	report.rpc_id(c, "gave up"); await w(0.5)
	respawn.rpc_id(c); await w(1.5)
	# --- reviver knocked mid-revive
	H(them).apply_damage(1000); await w(1.0)
	me.global_position = them.global_position + Vector3(0, 0.5, -2.2); await w(0.3); aim(me, them)
	hold("interact", true); await w(1.0)
	H(me).apply_damage(1000); await w(0.5)
	ok("knocked reviver stops reviving", !me.is_reviving and !k.is_paused and me.is_knocked)
	hold("interact", false); await w(1.0)
	report.rpc_id(c, "end"); await w(1.0)
	get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	if role == "late":
		var host: Player = null; var other: Player = null; var sees := false
		for i in 40:
			await w(0.5)
			host = P(1)
			for p in root().get_children(): if p is Player and p != host and p.name != str(multiplayer.get_unique_id()): other = p
			sees = host != null and other != null and K(other).state == KnockComponent.State.DOWN and K(other).carrier == host and host.is_carrying
			if sees and P(multiplayer.get_unique_id()) != null and anim(other) == "being_carried/carried": break
		ok("late joiner sees the carry", sees)
		ok("late joiner sees carried pose (%s)" % (anim(other) if other else "nobody"), other != null and anim(other) == "being_carried/carried")
		late_looked.rpc_id(1); await w(0.5)
		get_tree().quit()
@rpc("any_peer", "call_remote", "reliable") func late_looked(): late_done = true
@rpc("any_peer") func place(pos, yaw): var p := P(multiplayer.get_unique_id()); p.velocity = Vector3.ZERO; p.global_position = pos; p.rotation.y = yaw
@rpc("any_peer") func crawl(t):
	Input.action_press("move_backward"); await w(t); Input.action_release("move_backward")
@rpc("any_peer") func struggle(): hold("jump", true); await w(0.2); hold("jump", false)
@rpc("any_peer") func ccoll(layer: int): var p := P(multiplayer.get_unique_id()); ok("same on its own peer (layer %d, mask %d)" % [p.collision_layer, p.collision_mask], p.collision_layer == layer and p.collision_mask == P(1).collision_mask)
@rpc("any_peer") func give_up():
	hold("interact", true); await w(3.3); hold("interact", false)
@rpc("any_peer") func respawn(): RespawnComponent.find_in(P(multiplayer.get_unique_id())).request_respawn()
@rpc("any_peer") func report(what):
	var me := P(multiplayer.get_unique_id()); var k := K(me)
	var cam := get_viewport().get_camera_3d()
	say("%s: state %d bleed %.1f knocked %s | camera %s | knocked hud %s health bar %s reticle %s | tree %s anim %s" % [what, k.state, k.bleed, me.is_knocked, cam.name if cam else "none", hud().get_node("KnockedHud").visible, hud().get_node("HealthBar").visible, me.get_node("GUI/Reticle").visible, me.get_node("AnimationTree").active, anim(me)])
	match what:
		"knocked": ok("client: third person, bleed hud, no health bar", cam and cam.name == "Orbit" and hud().get_node("KnockedHud").visible and !hud().get_node("HealthBar").visible and !me.get_node("GUI/Reticle").visible)
		"revived": ok("client: first person, health bar back", cam and cam.name == "Camera3D" and !hud().get_node("KnockedHud").visible and hud().get_node("HealthBar").visible and H(me).health >= 20)
		"carried": ok("client: carried by host", k.carrier == P(1))
		"gave up": ok("client: dead, drone camera", me.is_dead and cam and cam.name == "Drone")

func snap(n) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/s_%s_%s.png" % [out_dir, role, n])
var side: Camera3D
func side_snap(n: String, focus: Vector3, from: Vector3) -> void:
	var cur := get_viewport().get_camera_3d()
	if !side:
		side = Camera3D.new(); get_tree().current_scene.add_child(side)
	side.look_at_from_position(focus + from, focus)
	side.make_current()
	await get_tree().process_frame; await get_tree().process_frame
	await snap(n)
	cur.make_current()
func declutter() -> void:
	hud().get_node("MainMenu").hide()
	for n in get_tree().current_scene.find_children("*", "MultiMeshInstance3D", true, false): n.hide()
	for n in get_tree().current_scene.find_children("*", "GPUParticles3D", true, false): n.hide()
func shost() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(6.0)
	var me := P(1); var them := P(c)
	declutter(); cdeclutter.rpc_id(c)
	var s := me.global_position
	me.rotation.y = 0.0
	place.rpc_id(c, s + Vector3(0, 0.3, 3.0), PI)
	await w(2.0)
	H(them).apply_damage(1000); await w(0.6)
	await side_snap("1_falling", them.global_position + Vector3.UP, Vector3(5, 2.5, 1))
	await w(2.5)
	aim(me, them); await w(0.5)
	await snap("2_fp_prompt")
	await side_snap("3_lying", them.global_position + Vector3.UP, Vector3(5, 2.5, 1))
	csnap.rpc_id(c, "orbit_lying"); await w(1.0)
	crawl.rpc_id(c, 1.6); await w(1.0)
	await side_snap("4_crawling", them.global_position + Vector3.UP, Vector3(5, 2.5, 1))
	await w(1.5)
	me.global_position = them.global_position + Vector3(0, 0.5, -2.4); await w(0.3); aim(me, them)
	hold("interact", true); await w(3.0)
	await snap("5_fp_reviving")
	await side_snap("6_reviving", (me.global_position + them.global_position) * 0.5 + Vector3.UP, Vector3(6, 2.5, 0))
	csnap.rpc_id(c, "orbit_revived"); await w(1.0)
	hold("interact", false); await w(3.0)
	aim(me, them); await w(0.3); await press("carry"); await w(1.0)
	await snap("7_fp_carrying")
	await side_snap("8_carry_idle", me.global_position + Vector3.UP * 1.5, Vector3(5, 1.5, 3))
	await side_snap("8b_carry_front", me.global_position + Vector3.UP * 1.5, me.global_basis.z * 5.5 + Vector3(0, 1, 0))
	csnap.rpc_id(c, "orbit_carried"); await w(1.0)
	hold("move_forward", true); await w(1.2)
	await side_snap("9_carry_walk", me.global_position + Vector3.UP * 1.5, Vector3(5, 1.5, 3))
	hold("sprint", true); await w(1.0)
	await side_snap("9b_carry_run", me.global_position + Vector3.UP * 1.5, Vector3(5, 1.5, 3))
	hold("sprint", false); hold("move_forward", false); await w(0.5)
	await press("carry"); await w(1.5)
	await side_snap("10_put_down", them.global_position + Vector3.UP, Vector3(5, 2.5, 1))
	csnap.rpc_id(c, "orbit_put_down"); await w(1.5)
	get_tree().quit()
@rpc("any_peer") func csnap(n): await snap(n)
@rpc("any_peer") func cdeclutter(): declutter()

func ray_hit(me: Player) -> String:
	var r: RayCast3D = me.get_node("CameraRoot/Camera3D/InteractionRaycast"); r.force_raycast_update()
	return str(r.get_collider())
