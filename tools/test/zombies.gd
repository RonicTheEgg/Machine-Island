extends Node
# Zombies: graves, the night count, coming out of the ground, hearing, chasing, attacks through the block,
# picking up a tool, drops, burrowing after sunrise, pushing items, and the same zombie on every peer.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late. Not part of the game.
const AXE := "res://src/gameplay/interactables/starter_axe.tscn"
const STONE := "res://src/gameplay/interactables/stone.tscn"
var role := OS.get_environment("T_ROLE")
var answer = null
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
func main() -> Node: return get_tree().current_scene
func root() -> Node: return main().get_node("World/EntityRoot")
func spawner() -> EntitySpawner: return main().get_node("Systems/MultiplayerSpawner")
func zspawner() -> ZombieSpawnerComponent: return main().get_node("Systems/ZombieSpawner")
func clock() -> DayNightComponent: return DayNightComponent.find_for(self)
func graves() -> GraveFieldComponent: return GraveFieldComponent.find_for(self)
func P(id = 1) -> Player: return root().get_node_or_null(str(id)) if NetworkHandler.using_multiplayer else root().get_child(0)
func B(z) -> ZombieBrainComponent: return ZombieBrainComponent.find_in(z)
func H(n) -> HealthComponent: return HealthComponent.find_in(n)
func hold(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)
func ground(at: Vector3) -> Vector3:
	var t := graves().terrain; var l := t.to_local(at)
	return t.to_global(Vector3(l.x, t.get_height(l.x, l.z), l.z))
func flat(v: Vector3) -> float: return Vector2(v.x, v.z).length()
func items_near(at: Vector3, what: String, r := 4.0) -> int:
	var n := 0
	for i in spawner().get_world_items():
		var c := InteractionComponent.find_in(i)
		if c and c.item_data.item_name == what and flat(i.global_position - at) < r: n += c.quantity
	return n
func face(p: Player, at: Vector3) -> void:
	var d := at - p.global_position; p.rotation.y = atan2(d.x, d.z)
func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		if cond.call(): return true
		await w(0.1); t += 0.1
	return cond.call()
func zombies() -> Array:
	return root().get_children().filter(func(n): return n is Zombie)
func sp() -> void:
	await w(4.0)
	var p := P(); var g := graves(); var zs := zspawner(); zs.set_process(false)
	var water := WaterComponent.find_for(self)
	var dry := true
	for i in g.get_grave_count(): if water.get_depth(g.get_grave_transform(i).origin) > -0.3: dry = false
	ok("graveyards and lone graves (%d graves), all on land" % g.get_grave_count(), g.get_grave_count() >= 20 and dry)
	ok("night count: 3 per player, +1 a night, 8 each, 32 in all", zs.get_wanted_count(1, 1) == 3 and zs.get_wanted_count(1, 3) == 5 and zs.get_wanted_count(1, 9) == 8 and zs.get_wanted_count(4, 1) == 12 and zs.get_wanted_count(5, 9) == 32 and zs.get_wanted_count(0, 2) == 0)
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var far := true; var found := 0
	for i in 30:
		var s := g.find_spawn_spot(p.global_position, 10.0, 30.0, 0.75, rng)
		if s.is_finite(): found += 1; far = far and flat(s - p.global_position) > 9.9 and flat(s - p.global_position) < 30.1
	ok("spawn spots 10 to 30 m from the player (%d of 30 found)" % found, far and found > 20)
	clock().set_time(clock().day_length + 20.0)
	# One behind the player's back, facing away, 14 m off.
	var at := ground(p.global_position - p.global_basis.z * 14.0)
	var z := spawner().spawn_zombie(at + Vector3.UP * 0.1, 12345); var b := B(z)
	# Turned before its first look, because it looks around while it climbs out.
	z.rotation.y = atan2(-(p.global_position - z.global_position).x, -(p.global_position - z.global_position).z)
	var v := BodyVariationComponent.find_in(z)
	ok("comes out of the ground", b.state == ZombieBrainComponent.State.EMERGING and z.get_node("AnimationPlayer").current_animation == "burrow_up/burrow_up")
	ok("health %d, damage %d, scale %.2f, %d meat" % [H(z).max_health, v.damage, v.body_scale, v.drop_count], H(z).health == H(z).max_health and H(z).max_health >= 90 and H(z).max_health <= 140 and v.damage >= 14 and v.damage <= 20 and v.drop_count in [1, 2])
	var other := spawner().spawn_zombie(at + Vector3(30, 0, 0), 99); var vo := BodyVariationComponent.find_in(other)
	ok("another seed, another zombie", H(other).max_health != H(z).max_health or vo.damage != v.damage)
	other.queue_free()
	# Stands still, so it doesn't turn towards the player by chance.
	b._pause_left = 1000.0
	await until(func(): return b.state != ZombieBrainComponent.State.EMERGING, 8.0)
	await w(1.0)
	ok("doesn't notice a quiet player behind it (%s)" % ZombieBrainComponent.State.keys()[b.state], b.state == ZombieBrainComponent.State.WANDER)
	SensesComponent.make_noise(p, p.global_position, 30.0)
	await w(0.2)
	ok("hears a swing and shrieks", b.state == ZombieBrainComponent.State.ALERT)
	await until(func(): return b.state == ZombieBrainComponent.State.CHASE, 4.0)
	ok("then runs at the player", b.state == ZombieBrainComponent.State.CHASE)
	await w(0.5); var speed := flat(z.velocity)
	ok("runs at about 6 m/s (%.1f)" % speed, speed > 4.5 and speed < 7.0)
	await until(func(): return H(p).health < 100, 10.0)
	ok("attacks: the player lost %d" % (100 - H(p).health), H(p).health < 100 and H(p).health >= 50)
	H(p).restore(); face(p, z.global_position); hold("block", true); await w(0.6)
	var stamina := StaminaComponent.find_in(p); stamina.restore()
	await until(func(): return stamina.stamina < 99.0, 8.0)
	ok("a blocked hit costs stamina (%.0f), no health (%d)" % [stamina.stamina, H(p).health], stamina.stamina < 99.0 and H(p).health == 100)
	hold("block", false)
	var tree: AnimationTree = p.get_node("AnimationTree")
	AnimationComponent.find_in(p).play_hit(true); await w(0.1)
	ok("the player's flinch plays in the tree (%s)" % tree.get("parameters/HitPick/current_state"), tree.get("parameters/Hit/active") and tree.get("parameters/HitPick/current_state") == &"big_head")
	var attack := EnemyAttackComponent.find_in(z)
	await until(func(): return !attack.is_busy() and b.state in [ZombieBrainComponent.State.CHASE, ZombieBrainComponent.State.WANDER], 6.0)
	H(z).apply_damage(5)
	ok("a hit makes the zombie flinch (%s)" % z.get_node("AnimationPlayer").current_animation, str(z.get_node("AnimationPlayer").current_animation).begins_with("hit_reaction"))
	var meat_before := items_near(z.global_position, "Zombie Meat", INF)
	H(z).apply_damage(1000); await w(0.3)
	ok("dies: no collision, death clip", b.state == ZombieBrainComponent.State.DEAD and z.is_dead and z.collision_layer == 0 and str(z.get_node("AnimationPlayer").current_animation).begins_with("death"))
	await w(1.5)
	ok("drops %d meat" % v.drop_count, items_near(z.global_position, "Zombie Meat", INF) - meat_before == v.drop_count)
	H(p).restore()
	# One that notices the player while it climbs out: climbs on, shrieks, then runs.
	var early := spawner().spawn_zombie(at + Vector3.UP * 0.1, 4321); var early_states := []
	B(early).state_changed.connect(func(s, _e): early_states.append(s))
	await w(0.3); SensesComponent.make_noise(p, p.global_position, 20.0)
	ok("notices the player while it climbs out, and climbs on", SensesComponent.find_in(early).target == p and B(early).state == ZombieBrainComponent.State.EMERGING)
	await until(func():
		if B(early).state == ZombieBrainComponent.State.EMERGING: SensesComponent.make_noise(p, p.global_position, 20.0)
		return early_states.size() >= 2, 14.0)
	ok("then shrieks before it runs %s" % [early_states.map(func(s): return ZombieBrainComponent.State.keys()[s])], early_states.slice(0, 2) == [ZombieBrainComponent.State.ALERT, ZombieBrainComponent.State.CHASE])
	early.queue_free(); await w(0.1); H(p).restore()
	# A tool on the ground, far from the player.
	var spot := ground(p.global_position + p.global_basis.z * 45.0)
	var z2 := spawner().spawn_zombie(spot + Vector3.UP * 0.1, 777); var b2 := B(z2)
	spawner().spawn_dropped_item(AXE, spot + Vector3(4, 1.5, 0), Vector3.ZERO, 1, 31)
	var holder := WeaponHolderComponent.find_in(z2)
	await until(func(): return holder.item != null, 16.0)
	ok("picks up the axe lying near (%s)" % ZombieBrainComponent.State.keys()[b2.state], holder.item != null and holder.item.item_name == "Starter Axe" and items_near(spot, "Starter Axe", 8.0) == 0)
	ok("holds it in the hand", z2.get_node("Root/Skeleton3D/HandAnchor").get_child_count() == 1)
	ok("hits with the axe's 20", maxi(BodyVariationComponent.find_in(z2).damage, holder.get_tool().damage) == 20)
	H(z2).apply_damage(1000); await w(1.5)
	var axe_back := false
	for i in spawner().get_world_items():
		var c := InteractionComponent.find_in(i)
		if c.item_data.item_name == "Starter Axe" and flat(i.global_position - z2.global_position) < 5.0 and c.durability == 31: axe_back = true
	ok("drops the axe with its wear when it dies", axe_back and holder.item == null)
	await w(b2.corpse_time)
	ok("the body goes after a while", !is_instance_valid(z2) and !is_instance_valid(z))
	# Sunrise: a wandering one burrows, a chasing one finishes first.
	var z3 := spawner().spawn_zombie(ground(p.global_position + p.global_basis.z * 40.0) + Vector3.UP * 0.1, 31)
	var z4 := spawner().spawn_zombie(ground(p.global_position - p.global_basis.z * 30.0) + Vector3.UP * 0.1, 41)
	B(z3).burrow_delay = 1.0; B(z4).burrow_delay = 1.0; B(z3)._pause_left = 1000.0
	await until(func(): return B(z4).state != ZombieBrainComponent.State.EMERGING, 8.0)
	SensesComponent.make_noise(p, p.global_position, 35.0); await w(0.3)
	clock().set_time((clock().day_length + clock().night_length) * 2 + 5.0)
	await w(2.5)
	ok("after sunrise the idle one burrows", is_instance_valid(z3) and B(z3).state == ZombieBrainComponent.State.BURROW)
	ok("the one chasing keeps chasing (%s)" % ZombieBrainComponent.State.keys()[B(z4).state], B(z4).state in [ZombieBrainComponent.State.ALERT, ZombieBrainComponent.State.CHASE, ZombieBrainComponent.State.ATTACK])
	SensesComponent.find_in(z4).set_physics_process(false); SensesComponent.find_in(z4).forget(); await w(1.5)
	ok("once it lost the player it burrows too", B(z4).state == ZombieBrainComponent.State.BURROW)
	await w(5.0)
	ok("both are gone", !is_instance_valid(z3) and !is_instance_valid(z4))
	# The spawner itself at night.
	clock().set_time((clock().day_length + clock().night_length) * 2 + clock().day_length + 1.0)
	# Measured where they come out: they may run at the player right after.
	var distances := []
	var measure := func(n): if n is Zombie: distances.append(flat(n.global_position - p.global_position))
	root().child_entered_tree.connect(measure)
	zs.set_process(true); await w(14.0); root().child_entered_tree.disconnect(measure)
	var out := zombies().filter(func(n): return !n.is_dead)
	var spaced := !distances.is_empty() and distances.all(func(d): return d > 9.9)
	ok("night 3 brings zombies out, 10 m or more away (%d)" % out.size(), out.size() >= 1 and out.size() <= zs.get_wanted_count(1, 3) and spaced)
	zs.set_process(false)
	for n in zombies(): n.queue_free()
	# Deep water: a zombie swims after the player, slower than a player, and drowns after a while.
	water = WaterComponent.find_for(self)
	var edge := Vector3.INF; var deep := Vector3.INF
	for r in range(300, 560, 2):
		var sea_at := water.get_center() + Vector3(r, 0, 0)
		var sea_depth := water.get_depth(ground(sea_at))
		if sea_depth < 0.3: edge = sea_at
		elif sea_depth > 4.0 and edge.is_finite(): deep = sea_at; break
	ok("found shore and deep water to test in", edge.is_finite() and deep.is_finite())
	if deep.is_finite():
		H(p).restore(); p.global_position = ground(edge) + Vector3.UP * 0.5; await w(1.0)
		var sz := spawner().spawn_zombie(ground(deep) + Vector3.UP * 0.1, 51); var sb := B(sz); var sdata: EnemyData = sz.data
		await until(func(): return sb.state != ZombieBrainComponent.State.EMERGING, 8.0)
		ok("a zombie in deep water floats (%.1f m under the surface)" % water.get_depth(sz.global_position), sz.is_swimming and absf(water.get_depth(sz.global_position) - 2.1) < 0.6)
		SensesComponent.make_noise(p, p.global_position, 80.0)
		var seen := {"swam": false, "fastest": 0.0}
		await until(func():
			if sz.is_swimming:
				seen["swam"] = true; seen["fastest"] = maxf(seen["fastest"], flat(sz.velocity))
			return flat(sz.global_position - p.global_position) < 4.0, 40.0)
		ok("swims after the player, no faster than %.1f m/s (%.1f)" % [sdata.swim_speed, seen["fastest"]], seen["swam"] and seen["fastest"] <= sdata.swim_speed + 0.8 and flat(sz.global_position - p.global_position) < 4.0)
		# Both in deep water. In the shallows it stands, and hits as hard as on land.
		var hit := {"factor": 0.0, "lost": 0, "swims": false}
		EnemyAttackComponent.find_in(sz).move_started.connect(func(m, _s): hit["factor"] = m.damage_factor)
		var on_hurt := func(amount, _kind):
			if hit["lost"] == 0: hit["lost"] = amount; hit["swims"] = sz.is_swimming
		await until(func(): return !EnemyAttackComponent.find_in(sz).is_busy(), 5.0)
		p.global_position = Vector3(deep.x, water.get_surface() - 2.1, deep.z); H(p).restore()
		sz.global_position = p.global_position - Vector3(6, 0, 0); await w(0.3)
		SensesComponent.make_noise(p, p.global_position, 80.0); H(p).damaged.connect(on_hurt)
		await until(func(): return hit["lost"] > 0, 15.0)
		H(p).damaged.disconnect(on_hurt)
		var land := BodyVariationComponent.find_in(sz).damage * float(hit["factor"])
		ok("its attack in the water does part of the damage (%d, on land %d)" % [hit["lost"], roundi(land)], hit["swims"] and hit["lost"] == maxi(roundi(land * sdata.swim_damage_factor), 1))
		sz.queue_free(); H(p).restore(); p.global_position = ground(edge) + Vector3.UP * 0.5; await w(0.5)
		var dz := spawner().spawn_zombie(ground(deep) + Vector3.UP * 0.1, 52); var old_time := sdata.drown_time; sdata.drown_time = 3.0
		await until(func(): return B(dz).state != ZombieBrainComponent.State.EMERGING, 8.0)
		SensesComponent.find_in(dz).forget()
		await until(func(): return dz.is_dead, 12.0)
		sdata.drown_time = old_time
		ok("a zombie left in deep water drowns", dz.is_dead and H(dz).health == 0)
		await w(1.0)
		ok("the body floats at the surface (%.1f)" % water.get_depth(dz.global_position), absf(water.get_depth(dz.global_position) - 0.3) < 0.8)
		dz.queue_free(); p.global_position = ground(p.global_position) + Vector3.UP * 0.5; await w(0.5)
	# Walking into an item pushes it.
	await w(0.5); H(p).restore()
	var drop_at := p.global_position + p.global_basis.z * 1.5 + Vector3.UP * 0.5
	var stone := spawner().spawn_dropped_item(STONE, drop_at, Vector3.ZERO, 1) as RigidBody3D
	await until(func(): return stone.freeze, 6.0)
	var rest := stone.global_position
	hold("move_forward", true); await w(1.2); hold("move_forward", false); await w(1.5)
	ok("walking into an item pushes it (%.1f m)" % flat(stone.global_position - rest), flat(stone.global_position - rest) > 0.5)
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit(); zspawner().set_process(false)
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	await w(6.0)
	var me := P(1)
	var z := spawner().spawn_zombie(ground(me.global_position + Vector3(0, 0, 40)) + Vector3.UP * 0.1, 2024)
	var z_name := str(z.name); var corpse_time := B(z).corpse_time
	B(z).burrow_delay = 600.0
	await w(1.0)
	var theirs = await ask(c, "zombie", [str(z.name)])
	ok("client has the same zombie %s" % [theirs], theirs is Array and theirs[0] == H(z).max_health and absf(theirs[1] - BodyVariationComponent.find_in(z).body_scale) < 0.001 and theirs[2] == 0)
	await until(func(): return B(z).state != ZombieBrainComponent.State.EMERGING, 8.0)
	await w(0.5)
	theirs = await ask(c, "zombie", [str(z.name)])
	ok("client follows its state and place %s" % [theirs], theirs[2] == B(z).state and theirs[3].distance_to(z.global_position) < 1.0)
	spawner().spawn_dropped_item(AXE, z.global_position + Vector3(3, 1.5, 0), Vector3.ZERO, 1, -1)
	await until(func(): return WeaponHolderComponent.find_in(z).item != null, 15.0)
	await w(0.5)
	theirs = await ask(c, "zombie", [str(z.name)])
	ok("client sees the axe in its hand", theirs[4] == "Starter Axe")
	H(z).apply_damage(30); await w(0.5)
	theirs = await ask(c, "zombie", [str(z.name)])
	ok("client sees its health", theirs[5] == H(z).health)
	say("late joiner window")
	while multiplayer.get_peers().size() < 2: await w(0.2)
	await w(8.0)
	for other in multiplayer.get_peers():
		if other == c: continue
		var late = await ask(other, "zombie", [str(z.name)])
		ok("late joiner: same zombie, state, axe and health %s" % [late], late is Array and late[0] == H(z).max_health and late[2] == B(z).state and late[4] == "Starter Axe" and late[5] == H(z).health)
	# The late joiner leaves during an attack on it. An error in the hit shows as an error line.
	for other in multiplayer.get_peers():
		if other == c: continue
		var attack := EnemyAttackComponent.find_in(z); var leaver := P(other)
		await until(func(): return attack.can_attack(), 5.0)
		attack.start(leaver)
		multiplayer.multiplayer_peer.disconnect_peer(other)
		await until(func(): return P(other) == null, 2.0)
		var hits_left := attack._hits_left.size()
		await until(func(): return !attack.is_busy(), 6.0)
		ok("a player leaves during an attack (%d hits left): it ends" % hits_left, !is_instance_valid(leaver) and hits_left > 0 and !attack.is_busy())
	H(z).apply_damage(1000); await w(0.5)
	theirs = await ask(c, "zombie", [str(z.name)])
	ok("client sees it die", theirs[2] == ZombieBrainComponent.State.DEAD)
	await w(corpse_time + 1.0)
	theirs = await ask(c, "zombie", [z_name])
	ok("and go", theirs is Array and theirs.is_empty())
	await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
func ask(id: int, what: String, args := []):
	answer = null; _ask.rpc_id(id, what, args)
	for i in 100:
		if answer != null: return answer
		await get_tree().process_frame
	await w(2.0)
	return answer
@rpc("any_peer") func _ask(what: String, args: Array):
	var reply_value = null
	match what:
		"zombie":
			var z := root().get_node_or_null(args[0]) as Zombie
			if z == null: reply_value = []
			else:
				var item := WeaponHolderComponent.find_in(z).item
				reply_value = [H(z).max_health, BodyVariationComponent.find_in(z).body_scale, B(z).state, z.global_position, item.item_name if item else "", H(z).health]
	_reply.rpc_id(1, reply_value)
@rpc("any_peer") func _reply(value): answer = value
