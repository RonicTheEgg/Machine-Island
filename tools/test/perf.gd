extends Node
# CPU cost of a heavy scene: night, a campfire, 150 items on the ground and 40 zombies chasing the player.
# Headless, so rendering is not measured. Each comparison switches one thing off and on six times and
# compares medians, because a single measurement is too noisy. Test autoload; not part of the game. Role: sp.
var role := OS.get_environment("T_ROLE")
func _ready() -> void:
	if role == "sp": run()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func main() -> Node: return get_tree().current_scene
func root() -> Node: return main().get_node("World/EntityRoot")
func spawner() -> EntitySpawner: return main().get_node("Systems/MultiplayerSpawner")
func ground(at: Vector3) -> Vector3:
	var t := WaterComponent.find_for(self).terrain; var l := t.to_local(at)
	return t.to_global(Vector3(l.x, t.get_surface_height(l.x, l.z), l.z))
# Process plus physics time per frame over a while, in milliseconds.
func measure(seconds: float) -> float:
	var total := 0.0; var n := 0; var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		total += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS); n += 1
	return total / n * 1000.0
func median(a: Array) -> float:
	a.sort(); return a[a.size() / 2]
# What switching something off saves, in ms per frame.
func saving(what: String, off: Callable, on: Callable) -> float:
	var with := []; var without := []
	for i in 6:
		with.append(await measure(0.8)); off.call(); await w(0.2)
		without.append(await measure(0.8)); on.call(); await w(0.2)
	var s := median(with) - median(without)
	say("  %-40s %6.2f ms  (%.2f with, %.2f without)" % [what, s, median(with), median(without)])
	return s
func run() -> void:
	await w(12.0)
	main().get_node("Systems/ZombieSpawner").set_process(false)
	var p: Player = root().get_children().filter(func(n): return n is Player)[0]
	HealthComponent.find_in(p).max_health = 1000000; HealthComponent.find_in(p).restore()
	var clock := DayNightComponent.find_for(self); clock.set_time(clock.day_length + 30.0)
	say("empty: %.2f ms per frame" % median([await measure(1.0), await measure(1.0), await measure(1.0)]))
	var at := p.global_position
	var fire := spawner().spawn_structure(load("res://src/resources/build_definitions/campfire.tres"), ground(at + Vector3(4, 0, 0)), 0.0)
	var kinds := ["stone", "log", "zombie_meat", "planks", "scrap_metal"]
	for i in 150:
		var item: ItemData = load("res://src/resources/item_definitions/%s.tres" % kinds[i % kinds.size()])
		spawner().spawn_dropped_item(item.world_scene_path, ground(at + Vector3.FORWARD.rotated(Vector3.UP, i * 0.7) * (3.0 + i * 0.1)) + Vector3.UP, Vector3.ZERO, 1)
	for i in 40:
		spawner().spawn_zombie(ground(at + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 40.0) * (12.0 + i % 5 * 3.0)) + Vector3.UP * 0.2, 100 + i)
	await w(10.0)
	var zs := root().get_children().filter(func(n): return n is Zombie)
	var its := spawner().get_world_items()
	ok("built the heavy scene (%d zombies, %d items, %d frozen)" % [zs.size(), its.size(), its.filter(func(i): return i.freeze).size()], fire != null and zs.size() >= 30)
	say("heavy: %.2f ms per frame, %d nodes" % [median([await measure(1.0), await measure(1.0), await measure(1.0)]), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var merger := main().get_node("Systems/ItemMerger")
	await saving("item merger", func(): merger.set_physics_process(false), func(): merger.set_physics_process(true))
	await saving("items (out of the world)", func(): for i in its: i.process_mode = PROCESS_MODE_DISABLED, func(): for i in its: i.process_mode = PROCESS_MODE_INHERIT)
	await saving("zombies bumping into each other", func(): for z in zs: z.collision_mask &= ~4, func(): for z in zs: z.collision_mask |= 4)
	await saving("zombies (out of the world)", func(): for z in zs: z.process_mode = PROCESS_MODE_DISABLED, func(): for z in zs: z.process_mode = PROCESS_MODE_INHERIT)
	await saving("campfire", func(): fire.process_mode = PROCESS_MODE_DISABLED, func(): fire.process_mode = PROCESS_MODE_INHERIT)
	get_tree().quit()
