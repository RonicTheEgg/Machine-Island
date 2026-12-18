extends Node
# Sprint drain, refill, exhaustion, the bar, respawn, knock, and that only the owning peer spends.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, shot (screenshots). Not part of the game.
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
func M(p) -> MovementComponent: return MovementComponent.find_in(p)
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func near(a: float, b: float, by: float) -> bool: return absf(a - b) <= by
# Physics time, so a slow machine doesn't change the results. Gives up after limit seconds.
func until(check: Callable, limit: float) -> float:
	var t := 0.0
	while !check.call() and t < limit:
		await get_tree().physics_frame; t += 1.0 / Engine.physics_ticks_per_second
	return t
func steps(t: float) -> void: await until(func(): return false, t)
func sp() -> void:
	await w(4.0)
	var p := P(1); var s := S(p); var m := M(p); var bar := hud("StaminaBar")
	ok("starts full, bar faded out", s.stamina == 100.0 and bar.visible and bar.modulate.a == 0.0 and bar.bar.value == 100.0)
	hold("sprint", true); await steps(1.0)
	ok("sprint while standing is free", s.stamina == 100.0 and !m.sprinting)
	hold("sprint", false); hold("move_forward", true); await steps(1.0)
	ok("walking is free", s.stamina == 100.0 and m.speed == m.walk_speed)
	hold("sprint", true); await steps(3.0)
	ok("3 s of sprinting costs 30 (%.1f)" % s.stamina, near(s.stamina, 70.0, 1.0) and m.sprinting and m.speed == m.sprint_speed)
	ok("bar shows up and follows", near(bar.bar.value, s.stamina, 0.1) and bar.modulate.a == 1.0)
	hold("sprint", false); await steps(0.1); var v := s.stamina; await steps(0.7)
	ok("no refill in the first second", s.stamina == v)
	await steps(1.2)
	ok("then 20 per second while walking (%.1f)" % (s.stamina - v), near(s.stamina - v, 20.0, 2.0))
	await until(func(): return s.stamina >= 100.0, 5.0)
	hold("jump", true); await steps(0.3); hold("jump", false)
	ok("full again, jumping is free", s.stamina == 100.0)
	hold("sprint", true); var t: float = await until(func(): return s.is_exhausted, 15.0)
	ok("empty after 10 s (%.2f)" % t, near(t, 10.0, 0.2) and s.stamina == 0.0)
	await steps(0.1)
	ok("walks while exhausted, bar dimmed", !m.sprinting and m.speed == m.walk_speed and bar.bar.modulate == bar.exhausted_tint)
	var flips := [0]; s.exhausted_changed.connect(func(_x): flips[0] += 1)
	t = await until(func(): return m.sprinting, 5.0)
	ok("sprints again about 2 s later, at 20 (%.2f s, %.1f)" % [t, s.stamina], near(t, 1.9, 0.2) and near(s.stamina, 20.0, 1.0) and flips[0] == 1 and bar.bar.modulate == Color.WHITE)
	await until(func(): return s.is_exhausted, 5.0)
	HealthComponent.find_in(p).apply_damage(500); await steps(0.2)
	ok("bar hidden while dead", p.is_dead and !bar.visible)
	var left := s.stamina
	hud("DeathScreen")._on_respawn_pressed(); await steps(0.2)
	say("respawned with sprint held: %.2f, was %.2f, dead %s, bar %s" % [s.stamina, left, p.is_dead, bar.visible])
	ok("respawn fills it up, sprint still held", left < 5.0 and s.stamina > 97.0 and !s.is_exhausted)
	hold("sprint", false); hold("move_forward", false); await steps(1.5)
	ok("full and faded out after the respawn", !p.is_dead and s.stamina == 100.0 and !s.is_exhausted and bar.visible and bar.modulate.a == 0.0 and bar.bar.modulate == Color.WHITE)
	s.drain(1000.0); s.drain(5.0); ok("can't go below 0, drains while exhausted too", s.stamina == 0.0)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(5.0)
	var them := P(c); var tree: AnimationTree = them.get_node("AnimationTree")
	crun.rpc_id(c); await w(3.0)
	ok("sees the client run", tree["parameters/Run/blend_amount"] > 0.9)
	ok("nothing spent on the host, for either player", S(them).stamina == 100.0 and S(P(1)).stamina == 100.0)
	await w(8.0)
	ok("sees the exhausted client walk", tree["parameters/Run/blend_amount"] < 0.1 and tree["parameters/Walk/blend_amount"] > 0.9)
	HealthComponent.find_in(them).apply_damage(1000); await w(1.0)
	ok("client knocked", them.is_knocked)
	cknocked.rpc_id(c); await w(7.0)
	KnockComponent.find_in(them).revive(); await w(5.0)
	crevived.rpc_id(c); await w(1.0); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func me() -> Player: return P(multiplayer.get_unique_id())
@rpc("any_peer") func crun():
	hold("move_forward", true); hold("sprint", true); await steps(2.0)
	ok("client spends its own (%.1f)" % S(me()).stamina, near(S(me()).stamina, 80.0, 2.0) and S(P(1)).stamina == 100.0)
@rpc("any_peer") func cknocked():
	ok("bar hidden while knocked", me().is_knocked and !hud("StaminaBar").visible)
	await steps(6.5); ok("refills while knocked, with sprint held", S(me()).stamina == 100.0)
@rpc("any_peer") func crevived():
	ok("bar back after the revive", !me().is_knocked and hud("StaminaBar").visible)
func shot() -> void:
	for i in 25: await get_tree().process_frame
	var s := S(P(1)); s.set_physics_process(false)
	for a in [["full", 0.0], ["half", 45.0], ["exhausted", 1000.0]]:
		if a[0] == "exhausted": s.drain(1000.0); s._change(12.0)
		else: s.drain(a[1])
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/stamina_%s.png" % [out_dir, a[0]])
	get_tree().quit()
