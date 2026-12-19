extends Node
# The clock, sunrise and sunset, the light, the sky values, the night glow, the day label, and the same time
# on every peer, also for a late joiner.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late. Not part of the game.
var role := OS.get_environment("T_ROLE")
var answer = null
var heard := []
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
func frames(n := 3) -> void: for i in n: await get_tree().process_frame
func root() -> Node: return get_tree().current_scene.get_node("World/EntityRoot")
func map() -> Node: return get_tree().current_scene.get_node("World/LevelRoot").get_child(0)
func clock() -> DayNightComponent: return DayNightComponent.find_for(self)
func light() -> DirectionalLight3D: return map().get_node("DirectionalLight3D")
func env() -> Environment: return map().get_node("WorldEnvironment").environment
func label() -> DayLabel: return get_tree().current_scene.get_node("HudLayer/HudRoot/DayLabel")
func near(a: float, b: float, by: float) -> bool: return absf(a - b) <= by
func listen() -> void: clock().phase_changed.connect(func(day, night): heard.append([day, night]))
func sp() -> void:
	await w(4.0)
	get_tree().current_scene.get_node("Systems/ZombieSpawner").set_process(false)
	var c := clock(); var p := root().get_child(0) as Player; var glow := NightGlowComponent.find_in(p)
	listen()
	ok("10 min day, 5 min night", c.day_length == 600.0 and c.night_length == 300.0)
	ok("starts in the morning of day 1 (%.1f s)" % c.get_time(), c.get_day() == 1 and !c.is_night() and c.get_time() > c.start_time and c.get_time() < c.start_time + 20.0)
	ok("label shows day 1", label().visible and label().label.text == "Day 1")
	ok("no glow by day", !glow.visible)
	c.set_time(c.day_length * 0.5); await frames()
	ok("noon: full sun from above, sky gives the ambient light", near(light().light_energy, 1.0, 0.01) and light().global_basis.z.dot(c.get_sun_direction()) > 0.999 and env().ambient_light_sky_contribution == 1.0)
	c.set_time(c.day_length); await frames()
	ok("sunset: the light is off while sun and moon swap (%.4f)" % light().light_energy, light().light_energy < 0.02)
	c.set_time(c.day_length + c.night_length * 0.5); await frames()
	ok("midnight is dark, with moonlight from the painted moon", c.is_night() and c.get_daylight() == 0.0 and near(light().light_energy, 0.35, 0.01) and near(light().global_basis.z.y, 0.233, 0.01) and light().global_basis.z.z > 0.9)
	ok("players glow at night", glow.visible and near(glow.light_energy, glow.glow_energy, 0.001))
	var sky := env().sky.sky_material as ShaderMaterial
	ok("sky shows the night", sky.get_shader_parameter("night") == 1.0 and sky.get_shader_parameter("night_panorama") != null)
	ok("still day 1 at night", label().label.text == "Day 1")
	c.set_time(c.day_length - 1.0); heard.clear(); await w(2.5)
	ok("night announced once %s" % [heard], heard == [[1, true]])
	c.set_time(c.day_length + c.night_length - 1.0); heard.clear(); await w(2.5)
	ok("day 2 announced once at sunrise %s" % [heard], heard == [[2, false]] and label().label.text == "Day 2")
	get_tree().paused = true; var t := c.get_time(); await w(1.0)
	ok("stands still while paused", c.get_time() == t)
	get_tree().paused = false; get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(3.0)
	get_tree().current_scene.get_node("Systems/ZombieSpawner").set_process(false)
	var c := clock(); ok("waits for Play", c.get_time() == c.start_time)
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var id: int = multiplayer.get_peers()[0]
	await w(5.0)
	ok("the client waits with it", near(await ask(id), c.start_time, 0.001))
	Events.host_play_requested.emit(); await w(5.0)
	var theirs: float = await ask(id)
	ok("client has the host's time after Play (%.2f, %.2f)" % [theirs, c.get_time()], c.get_time() > c.start_time + 4.0 and near(theirs, c.get_time(), 0.3))
	clisten.rpc_id(id); await w(0.5)
	c.set_time(c.day_length - 2.0); await w(4.0)
	var got = await ask(id, true)
	ok("client hears the night once after the jump %s" % [got], got == [[1, false], [1, true]])
	cshift.rpc_id(id, 4.0); await w(c.sync_interval + 1.0)
	ok("a clock that drifted is corrected", near(await ask(id), c.get_time(), 0.3))
	ok("and announces nothing twice", (await ask(id, true)).size() == 2)
	c.set_time((c.day_length + c.night_length) * 2 + c.day_length + 100.0)
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	for other in multiplayer.get_peers():
		if other != id: ok("late joiner has the time", near(await ask(other), c.get_time(), 0.3)); clabel.rpc_id(other)
	await w(1.0); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func ask(id: int, list := false):
	answer = null; casked.rpc_id(id, list)
	for i in 100:
		if answer != null: return answer
		await get_tree().process_frame
	await w(2.0)
	return answer if answer != null else ([] if list else -1.0)
@rpc("any_peer") func casked(list: bool): reply.rpc_id(1, heard if list else clock().get_time())
@rpc("any_peer") func reply(value): answer = value
@rpc("any_peer") func clisten(): listen()
@rpc("any_peer") func cshift(by: float): clock()._time += by
@rpc("any_peer") func clabel():
	ok("late joiner sees day 3 and the night", clock().is_night() and label().visible and label().label.text == "Day 3" and NightGlowComponent.find_in(root().get_node(str(multiplayer.get_unique_id()))).visible)
